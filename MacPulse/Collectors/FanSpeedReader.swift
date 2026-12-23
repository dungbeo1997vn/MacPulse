import Foundation
import IOKit

/// Đọc RPM từng quạt qua AppleSMC, chỉ đọc (đã xác minh trên M1 Pro,
/// xem POC trong `PROGRESS.md`). Giao diện AppleSMC chưa được Apple tài
/// liệu hoá cho mục đích này; kênh không đọc được có trạng thái riêng,
/// máy không có quạt trả mảng rỗng để UI ẩn mục quạt.
struct FanSpeedReader: Sendable {
    static let source = "AppleSMC"
    static let unit = "RPM"
    static let temperatureUnit = "°C"

    /// Key cảm biến nhiệt CPU trên M1 Pro từ POC 2026-12-23 (`PROGRESS.md`):
    /// nhóm phản ứng mạnh nhất với tải CPU (+14–15°C sau 45 giây tải).
    /// Key theo model máy; máy khác không có thì metric unavailable và UI ẩn.
    static let cpuTemperatureKeys = ["TC10", "TC11", "TC12", "TC13"]
    static let maximumCPUTemperature: Double = 120

    private static let maximumFanCount = 8
    private static let maximumRPM: Double = 20_000
    private static let structSize = 80

    // Offset trong khối 80 byte gửi cho AppleSMC user client.
    private static let keyOffset = 0
    private static let infoSizeOffset = 28
    private static let infoTypeOffset = 32
    private static let resultOffset = 40
    private static let commandOffset = 42
    private static let dataOffset = 48

    private static let commandReadBytes: UInt8 = 5
    private static let commandGetKeyInfo: UInt8 = 9
    private static let typeFloat: UInt32 = 0x666C_7420 // "flt "
    private static let typeFixedPoint: UInt32 = 0x6670_6532 // "fpe2"

    private enum ReadFailure: Error {
        case notCollected
        case readFailed
        case invalidResponse
    }

    private struct KeyData {
        let type: UInt32
        let bytes: [UInt8]
    }

    /// Nhiệt độ CPU theo °C: giá trị lớn nhất trong các key `TC10`–`TC13` đọc
    /// tươi được và nằm trong khoảng hợp lý. Không đọc được key nào (máy khác
    /// model) thì `unavailable(.notCollected)` để UI ẩn.
    func cpuTemperature(at timestamp: Date) -> MetricReading<Double> {
        let values: [Double] = (try? withConnection { connection in
            Self.cpuTemperatureKeys.compactMap { key -> Double? in
                guard let data = try? readKey(connection, key) else { return nil }
                let value: Double?
                switch (data.type, data.bytes.count) {
                case (Self.typeFloat, 4):
                    value = Self.decodeFloat32LE(data.bytes[...])
                case (Self.typeFixedPoint, 4):
                    value = Self.decodeFPE2(data.bytes[...])
                default:
                    value = nil
                }
                return value
            }
        }) ?? []
        guard let hottest = Self.hottestCPUValue(values) else {
            return .unavailable(.notCollected, unit: Self.temperatureUnit, source: Self.source)
        }
        return .available(hottest, unit: Self.temperatureUnit, source: Self.source, capturedAt: timestamp)
    }

    /// Lọc giá trị cảm biến hợp lý (hữu hạn, 0…120°C) và lấy lớn nhất.
    static func hottestCPUValue(_ values: [Double]) -> Double? {
        values.filter { $0.isFinite && (0...Self.maximumCPUTemperature).contains($0) }.max()
    }

    /// RPM từng quạt, thứ tự `F0Ac`, `F1Ac`, …; rỗng khi máy không có quạt.
    func readings(at timestamp: Date) -> [MetricReading<Double>] {
        do {
            return try withConnection { connection in
                let count = try fanCount(connection)
                guard count > 0 else { return [] }
                return (0..<count).map { index in
                    fanReading(connection, index: index, at: timestamp)
                }
            }
        } catch {
            return []
        }
    }

    // MARK: - Đọc qua AppleSMC

    private func withConnection<T>(
        _ body: (io_connect_t) throws -> T
    ) throws -> T {
        let matching = IOServiceMatching("AppleSMC")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else { throw ReadFailure.notCollected }
        defer { IOObjectRelease(service) }

        var connection = io_connect_t()
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else {
            throw ReadFailure.readFailed
        }
        defer { IOServiceClose(connection) }
        return try body(connection)
    }

    private func fanCount(_ connection: io_connect_t) throws -> Int {
        if let data = try? readKey(connection, "FNum"), let byte = data.bytes.first {
            let count = Int(byte)
            if count > 0 { return min(count, Self.maximumFanCount) }
            if data.bytes.count == 1 { return 0 }
        }
        // Thiếu FNum: dò lần lượt F0Ac, F1Ac… như pattern đã đo trên M1 Pro.
        var count = 0
        while count < 4, (try? keyInfo(connection, "F\(count)Ac")) != nil {
            count += 1
        }
        return count
    }

    private func fanReading(
        _ connection: io_connect_t,
        index: Int,
        at timestamp: Date
    ) -> MetricReading<Double> {
        do {
            let data = try readKey(connection, "F\(index)Ac")
            let value: Double?
            switch (data.type, data.bytes.count) {
            case (Self.typeFloat, 4):
                value = Self.decodeFloat32LE(data.bytes[...])
            case (Self.typeFixedPoint, 4):
                value = Self.decodeFPE2(data.bytes[...])
            default:
                value = nil
            }
            guard let value, value.isFinite,
                  (0...Self.maximumRPM).contains(value) else {
                throw ReadFailure.invalidResponse
            }
            return .available(value, unit: Self.unit, source: Self.source, capturedAt: timestamp)
        } catch ReadFailure.notCollected {
            return .unavailable(.notCollected, unit: Self.unit, source: Self.source)
        } catch ReadFailure.invalidResponse {
            return .unavailable(.invalidResponse, unit: Self.unit, source: Self.source)
        } catch {
            return .unavailable(.readFailed, unit: Self.unit, source: Self.source)
        }
    }

    private func readKey(_ connection: io_connect_t, _ key: String) throws -> KeyData {
        let info = try keyInfo(connection, key)
        let reply = try call(connection, key: key, command: Self.commandReadBytes, info: info)
        let size = Int(min(info.size, 32))
        guard reply.data.count >= size else { throw ReadFailure.invalidResponse }
        return KeyData(type: info.type, bytes: Array(reply.data.prefix(size)))
    }

    private func keyInfo(
        _ connection: io_connect_t,
        _ key: String
    ) throws -> (size: UInt32, type: UInt32) {
        let reply = try call(connection, key: key, command: Self.commandGetKeyInfo, info: nil)
        return reply.info
    }

    private func call(
        _ connection: io_connect_t,
        key: String,
        command: UInt8,
        info: (size: UInt32, type: UInt32)?
    ) throws -> (info: (size: UInt32, type: UInt32), data: [UInt8]) {
        var input = [UInt8](repeating: 0, count: Self.structSize)
        let keyBytes = Array(key.utf8)
        guard keyBytes.count == 4 else { throw ReadFailure.invalidResponse }
        // Khóa SMC được so khớp dạng số nguyên nên ghi thứ tự đảo ngược.
        input.replaceSubrange(Self.keyOffset..<(Self.keyOffset + 4), with: keyBytes.reversed())
        if let info {
            writeUInt32LE(info.size, to: &input, at: Self.infoSizeOffset)
            writeUInt32LE(info.type, to: &input, at: Self.infoTypeOffset)
        }
        input[Self.commandOffset] = command

        var output = [UInt8](repeating: 0, count: Self.structSize)
        var outputSize = Self.structSize
        let result: kern_return_t = input.withUnsafeBufferPointer { inputPtr in
            output.withUnsafeMutableBufferPointer { outputPtr in
                IOConnectCallStructMethod(
                    connection,
                    2,
                    inputPtr.baseAddress,
                    Self.structSize,
                    outputPtr.baseAddress,
                    &outputSize
                )
            }
        }
        guard result == KERN_SUCCESS, outputSize == Self.structSize,
              output[Self.resultOffset] == 0 else {
            throw ReadFailure.readFailed
        }
        let replyInfo = (
            size: readUInt32LE(output, at: Self.infoSizeOffset),
            type: readUInt32LE(output, at: Self.infoTypeOffset)
        )
        return (replyInfo, Array(output[Self.dataOffset...]))
    }

    // MARK: - Giải mã giá trị (thuần, có test)

    /// `flt `: float 32 little-endian.
    static func decodeFloat32LE(_ bytes: ArraySlice<UInt8>) -> Double? {
        guard bytes.count == 4 else { return nil }
        let base = bytes.startIndex
        let bits = UInt32(bytes[base])
            | UInt32(bytes[base + 1]) << 8
            | UInt32(bytes[base + 2]) << 16
            | UInt32(bytes[base + 3]) << 24
        return Double(Float(bitPattern: bits))
    }

    /// `fpe2`: số nguyên big-endian (2 byte) + phân số (2 byte trên 65536).
    static func decodeFPE2(_ bytes: ArraySlice<UInt8>) -> Double? {
        guard bytes.count == 4 else { return nil }
        let integer = UInt32(bytes[bytes.startIndex]) << 8 | UInt32(bytes[bytes.startIndex + 1])
        let fraction = UInt32(bytes[bytes.startIndex + 2]) << 8 | UInt32(bytes[bytes.startIndex + 3])
        return Double(integer) + Double(fraction) / 65_536.0
    }

    private func readUInt32LE(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | UInt32(bytes[offset + 1]) << 8
            | UInt32(bytes[offset + 2]) << 16
            | UInt32(bytes[offset + 3]) << 24
    }

    private func writeUInt32LE(_ value: UInt32, to bytes: inout [UInt8], at offset: Int) {
        bytes[offset] = UInt8(value & 0xFF)
        bytes[offset + 1] = UInt8((value >> 8) & 0xFF)
        bytes[offset + 2] = UInt8((value >> 16) & 0xFF)
        bytes[offset + 3] = UInt8((value >> 24) & 0xFF)
    }
}
