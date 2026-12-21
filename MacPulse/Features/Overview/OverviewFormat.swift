import Foundation

/// Định dạng số liệu hiển thị trên Overview. Đơn vị luôn đi kèm giá trị.
enum OverviewFormat {
    /// Tỷ lệ phần trăm, một chữ số thập phân, theo locale người dùng.
    static func percent(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + "%"
    }

    /// Footprint theo bytes, hiển thị dạng nhị phân (GiB/MiB/KiB).
    static func footprint(_ bytes: UInt64) -> String {
        let gib = Double(bytes) / 1_073_741_824.0
        if bytes >= 1_073_741_824 {
            return gib.formatted(.number.precision(.fractionLength(2))) + " GiB"
        }
        let mib = Double(bytes) / 1_048_576.0
        if bytes >= 1_048_576 {
            return mib.formatted(.number.precision(.fractionLength(1))) + " MiB"
        }
        let kib = Double(bytes) / 1024.0
        if bytes >= 1024 {
            return kib.formatted(.number.precision(.fractionLength(0))) + " KiB"
        }
        return "\(bytes) B"
    }

    /// Dung lượng RAM vật lý tham chiếu, ví dụ "32 GiB".
    static func memoryCapacity(_ bytes: UInt64) -> String {
        if bytes >= 1_073_741_824 {
            return (Double(bytes) / 1_073_741_824.0)
                .formatted(.number.precision(.fractionLength(0))) + " GiB"
        }
        if bytes >= 1_048_576 {
            return (Double(bytes) / 1_048_576.0)
                .formatted(.number.precision(.fractionLength(0))) + " MiB"
        }
        return footprint(bytes)
    }

    static func sampleDetails<Value>(_ reading: MetricReading<Value>) -> String {
        var details = [reading.source, reading.unit]
        if let capturedAt = reading.capturedAt {
            details.append("lúc \(time(capturedAt))")
        }
        return details.joined(separator: " · ")
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .standard)
    }
}
