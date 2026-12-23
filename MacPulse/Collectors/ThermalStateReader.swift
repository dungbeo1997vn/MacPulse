import Foundation

/// Đọc trạng thái nhiệt hệ thống qua `ProcessInfo.thermalState` (API công khai).
/// Giá trị là bậc trạng thái của hệ điều hành, không phải nhiệt độ theo °C;
/// mốc Nhiệt độ tầng 2 (cảm biến °C qua SMC) vẫn cần POC riêng.
struct ThermalStateReader: Sendable {
    static let source = "ProcessInfo.thermalState"
    static let unit = "level"

    func reading(
        at timestamp: Date,
        state: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState
    ) -> MetricReading<ThermalLevel> {
        guard let level = Self.level(state) else {
            return .unavailable(.notCollected, unit: Self.unit, source: Self.source)
        }
        return .available(level, unit: Self.unit, source: Self.source, capturedAt: timestamp)
    }

    /// Ánh xạ trạng thái của hệ điều hành sang bậc hiển thị; trạng thái lạ của
    /// phiên bản macOS tương lai trả `nil` để UI báo unavailable thay vì đoán.
    static func level(_ state: ProcessInfo.ThermalState) -> ThermalLevel? {
        switch state {
        case .nominal:
            return .nominal
        case .fair:
            return .fair
        case .serious:
            return .serious
        case .critical:
            return .critical
        @unknown default:
            return nil
        }
    }
}
