import Foundation

/// Định dạng số liệu hiển thị trên Overview theo Penpot (en_US_POSIX, số thập phân dấu chấm).
enum OverviewFormat {
    private static let formatLocale = Locale(identifier: "en_US_POSIX")

    /// Tỷ lệ phần trăm, làm tròn số nguyên như design ("46%", "142%").
    static func percent(_ value: Double) -> String {
        value.formatted(
            .number.precision(.fractionLength(0)).locale(formatLocale)
        ) + "%"
    }

    /// Footprint theo bytes, hiển thị dạng nhị phân (GiB/MiB/KiB).
    static func footprint(_ bytes: UInt64) -> String {
        if bytes >= 1_073_741_824 {
            return (Double(bytes) / 1_073_741_824.0)
                .formatted(.number.precision(.fractionLength(1)).locale(formatLocale)) + " GiB"
        }
        if bytes >= 1_048_576 {
            return (Double(bytes) / 1_048_576.0)
                .formatted(.number.precision(.fractionLength(0...1)).locale(formatLocale)) + " MiB"
        }
        if bytes >= 1024 {
            return (Double(bytes) / 1024.0)
                .formatted(.number.precision(.fractionLength(0)).locale(formatLocale)) + " KiB"
        }
        return "\(bytes) B"
    }

    /// Dung lượng RAM vật lý tham chiếu, ví dụ "32 GiB".
    static func memoryCapacity(_ bytes: UInt64) -> String {
        if bytes >= 1_073_741_824 {
            return (Double(bytes) / 1_073_741_824.0)
                .formatted(.number.precision(.fractionLength(0)).locale(formatLocale)) + " GiB"
        }
        if bytes >= 1_048_576 {
            return (Double(bytes) / 1_048_576.0)
                .formatted(.number.precision(.fractionLength(0)).locale(formatLocale)) + " MiB"
        }
        return footprint(bytes)
    }

    /// Tốc độ quạt, ví dụ "2,321 RPM"; 0 RPM đọc thành công vẫn hiển thị số.
    static func rpm(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        var digits = String(abs(rounded))
        var grouped = ""
        while digits.count > 3 {
            let split = digits.index(digits.endIndex, offsetBy: -3)
            grouped = "," + digits[split...] + grouped
            digits = String(digits[..<split])
        }
        return (rounded < 0 ? "-" : "") + digits + grouped + " RPM"
    }

    /// Nhiệt độ CPU, ví dụ "56°C" (làm tròn nguyên như design).
    static func celsius(_ value: Double) -> String {
        value.formatted(
            .number.precision(.fractionLength(0)).locale(formatLocale)
        ) + "°C"
    }

    /// Swap: giá trị 0 đọc thành công hiển thị "0 MiB" theo design.
    static func swap(_ bytes: UInt64) -> String {
        bytes == 0 ? "0 MiB" : footprint(bytes)
    }

    /// Thời gian tương đối kiểu "Updated 2s ago" cho footer small/ultra-small.
    static func updatedText(_ date: Date, now: Date = Date()) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date).rounded()))
        if seconds < 1 { return "Updated just now" }
        if seconds < 60 { return "Updated \(seconds)s ago" }
        let minutes = seconds / 60
        if minutes < 60 { return "Updated \(minutes)m ago" }
        return "Updated at \(time(date))"
    }

    static func sampleDetails<Value>(_ reading: MetricReading<Value>) -> String {
        var details = [reading.source, reading.unit]
        if let capturedAt = reading.capturedAt {
            details.append("at \(time(capturedAt))")
        }
        return details.joined(separator: " · ")
    }

    static func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .standard)
    }
}
