import Darwin
import Foundation

/// Một tiến trình tại thời điểm quét. `executablePath` chỉ tồn tại transient
/// trong lúc phân nhóm và bị loại khỏi mọi snapshot/log.
struct ProcessObservation: Sendable, Equatable {
    let pid: Int32
    let ppid: Int32
    let startTimeMicros: UInt64
    let name: String
    let executablePath: String?
    let executableName: String?
    var bundleIdentifier: String? = nil
    var bundlePath: String? = nil
    var uid: uid_t = 0
    var isZombie: Bool = false
    var flags: UInt32 = 0

    var identity: ProcessIdentity {
        ProcessIdentity(pid: pid, startTimeMicros: startTimeMicros)
    }

    var isSystemProcess: Bool {
        flags & UInt32(PROC_FLAG_SYSTEM) != 0
    }
}

/// Metadata BSD tối thiểu cho kiểm tra quyền của Force Quit.
struct ProcessBSDMetadata: Sendable, Equatable {
    let uid: uid_t
    let flags: UInt32
    let isZombie: Bool

    var isSystemProcess: Bool {
        flags & UInt32(PROC_FLAG_SYSTEM) != 0
    }
}

/// Liệt kê tiến trình bằng libproc để lấy vài trường metadata tối thiểu:
/// PID, PPID, thời điểm khởi chạy, tên tiến trình, đường dẫn executable
/// (chỉ dùng transient để phân loại), uid và trạng thái zombie.
/// Không đọc argv, environment, cwd, file của tiến trình hay dữ liệu mạng.
struct ProcessTreeReader: Sendable {
    func scan() -> [ProcessObservation] {
        let currentUID = getuid()
        // Tái sử dụng một buffer 4 KB cho toàn bộ lượt quét thay vì cấp phát mỗi PID.
        var pathBuffer = [CChar](repeating: 0, count: 4 * 1024)
        return allPIDs().compactMap {
            readObservation(pid: $0, currentUID: currentUID, pathBuffer: &pathBuffer)
        }
    }

    /// Đọc lại metadata BSD của một PID để xác minh uid/cờ hệ thống/quyền.
    static func metadata(pid: Int32) -> ProcessBSDMetadata? {
        guard let info = readBSDInfo(pid: pid) else { return nil }
        return ProcessBSDMetadata(
            uid: info.pbi_uid,
            flags: info.pbi_flags,
            isZombie: info.pbi_status == UInt32(SZOMB)
        )
    }

    /// Danh tính hiện tại của PID, dùng để phát hiện PID bị tái sử dụng
    /// giữa lúc quét và lúc đọc rusage.
    static func identity(pid: Int32) -> ProcessIdentity? {
        guard pid > 0, let info = readBSDInfo(pid: pid),
              info.pbi_status != UInt32(SZOMB) else { return nil }
        return ProcessIdentity(
            pid: pid,
            startTimeMicros: startTimeMicros(from: info)
        )
    }

    private func readObservation(
        pid: Int32,
        currentUID: uid_t,
        pathBuffer: inout [CChar]
    ) -> ProcessObservation? {
        guard pid > 0, let info = Self.readBSDInfo(pid: pid) else { return nil }

        let name = Self.processName(from: info)
        // Attribution chỉ xét tiến trình của user hiện tại và không zombie;
        // bỏ qua proc_pidpath (syscall) cho các tiến trình còn lại.
        let isZombie = info.pbi_status == UInt32(SZOMB)
        let path = (info.pbi_uid == currentUID && !isZombie)
            ? Self.executablePath(pid: pid, buffer: &pathBuffer)
            : nil
        let executableName = path.flatMap(Self.lastPathComponent)

        return ProcessObservation(
            pid: pid,
            ppid: Int32(truncatingIfNeeded: info.pbi_ppid),
            startTimeMicros: Self.startTimeMicros(from: info),
            name: name,
            executablePath: path,
            executableName: executableName,
            uid: info.pbi_uid,
            isZombie: isZombie,
            flags: info.pbi_flags
        )
    }

    private func allPIDs() -> [Int32] {
        let estimate = Int(proc_listallpids(nil, 0))
        guard estimate > 0 else { return [] }
        var capacity = estimate + 128

        for _ in 0..<3 {
            var pids = [pid_t](repeating: 0, count: capacity)
            let bufferSize = Int32(capacity * MemoryLayout<pid_t>.stride)
            let count = Int(proc_listallpids(&pids, bufferSize))
            guard count > 0 else { return [] }
            if count < capacity {
                return pids.prefix(count).map { Int32($0) }
            }
            capacity = count + 128
        }
        return []
    }

    private static func readBSDInfo(pid: Int32) -> proc_bsdinfo? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        let result = proc_pidinfo(pid, Int32(PROC_PIDTBSDINFO), 0, &info, size)
        guard result == size else { return nil }
        return info
    }

    private static func executablePath(pid: Int32, buffer: inout [CChar]) -> String? {
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        let bytes = buffer.prefix(Int(length))
            .prefix { $0 != 0 }
            .map { UInt8(bitPattern: $0) }
        guard !bytes.isEmpty else { return nil }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func processName(from info: proc_bsdinfo) -> String {
        var nameField = info.pbi_name
        let longName = fixedCString(&nameField)
        if !longName.isEmpty { return longName }
        var commField = info.pbi_comm
        return fixedCString(&commField)
    }

    private static func fixedCString<T>(_ value: inout T) -> String {
        withUnsafeBytes(of: &value) { raw in
            let bytes = raw.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
        }
    }

    private static func lastPathComponent(_ path: String) -> String? {
        guard !path.isEmpty else { return nil }
        let component = path.split(separator: "/").last.map(String.init)
        guard let component, !component.isEmpty else { return nil }
        return component
    }

    private static func startTimeMicros(from info: proc_bsdinfo) -> UInt64 {
        let (seconds, overflowMultiply) = info.pbi_start_tvsec.multipliedReportingOverflow(by: 1_000_000)
        let (micros, overflowAdd) = seconds.addingReportingOverflow(info.pbi_start_tvusec)
        if overflowMultiply || overflowAdd { return UInt64.max }
        return micros
    }
}
