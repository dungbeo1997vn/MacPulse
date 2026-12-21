import Foundation

/// Lý do một metric chưa có giá trị hoặc giá trị hiện tại không dùng được.
/// Mỗi lý do có trạng thái riêng để UI không điền số thay thế.
enum MetricUnavailableReason: String, Sendable, Equatable, Hashable, Error {
    /// Collector cần thêm một mẫu (ví dụ delta Mach CPU) trước khi có giá trị.
    case warmingUp
    /// Hệ điều hành từ chối đọc metric của tiến trình.
    case permissionDenied
    /// Tiến trình đã thoát giữa lúc quét danh sách và lúc đọc chỉ số.
    case processExited
    /// Nguồn của metric chưa được hỗ trợ hoặc không có trên máy.
    case notCollected
    /// Lời gọi hệ thống thất bại vì lý do khác.
    case readFailed
    /// Dữ liệu trả về không đúng kích thước hoặc không đọc được.
    case invalidResponse
    /// Không nhận được mẫu mới trong khoảng thời gian dự kiến.
    case sampleExpired

    /// Nhãn đầy đủ cho thẻ metric hoặc accessibility.
    var label: String {
        switch self {
        case .warmingUp:
            return "Đang làm nóng"
        case .permissionDenied:
            return "Không đủ quyền"
        case .processExited:
            return "Đã thoát"
        case .notCollected:
            return "Chưa có dữ liệu"
        case .readFailed:
            return "Không đọc được"
        case .invalidResponse:
            return "Dữ liệu không hợp lệ"
        case .sampleExpired:
            return "Số liệu cũ"
        }
    }

    /// Nhãn ngắn cho ô bảng có bề ngang hẹp.
    var shortLabel: String {
        switch self {
        case .warmingUp:
            return "Đang làm nóng"
        case .permissionDenied:
            return "Không đủ quyền"
        case .processExited:
            return "Đã thoát"
        case .notCollected:
            return "Chưa có"
        case .readFailed:
            return "Không đọc được"
        case .invalidResponse:
            return "Lỗi dữ liệu"
        case .sampleExpired:
            return "Số liệu cũ"
        }
    }
}

/// Một giá trị metric kèm đơn vị, nguồn, thời điểm đọc và trạng thái.
/// Số 0 chỉ xuất hiện ở trạng thái `available` khi lời gọi đọc thành công.
struct MetricReading<Value: Sendable & Equatable>: Sendable, Equatable {
    enum Availability: Sendable, Equatable {
        case available
        case estimated
        case stale(reason: MetricUnavailableReason)
        case unavailable(reason: MetricUnavailableReason)
    }

    let value: Value?
    let unit: String
    let source: String
    let capturedAt: Date?
    let availability: Availability

    static func available(
        _ value: Value,
        unit: String,
        source: String,
        capturedAt: Date
    ) -> MetricReading<Value> {
        MetricReading(
            value: value,
            unit: unit,
            source: source,
            capturedAt: capturedAt,
            availability: .available
        )
    }

    static func estimated(
        _ value: Value,
        unit: String,
        source: String,
        capturedAt: Date
    ) -> MetricReading<Value> {
        MetricReading(
            value: value,
            unit: unit,
            source: source,
            capturedAt: capturedAt,
            availability: .estimated
        )
    }

    static func unavailable(
        _ reason: MetricUnavailableReason,
        unit: String,
        source: String
    ) -> MetricReading<Value> {
        MetricReading(
            value: nil,
            unit: unit,
            source: source,
            capturedAt: nil,
            availability: .unavailable(reason: reason)
        )
    }

    static func stale(
        _ value: Value,
        unit: String,
        source: String,
        lastSuccessfulAt: Date,
        reason: MetricUnavailableReason
    ) -> MetricReading<Value> {
        MetricReading(
            value: value,
            unit: unit,
            source: source,
            capturedAt: lastSuccessfulAt,
            availability: .stale(reason: reason)
        )
    }

    func markingStale() -> Self {
        guard hasFreshValue, let value, let capturedAt else { return self }
        return .stale(value, unit: unit, source: source, lastSuccessfulAt: capturedAt, reason: .sampleExpired)
    }

    var unavailableReason: MetricUnavailableReason? {
        switch availability {
        case .unavailable(let reason):
            return reason
        case .stale(let reason):
            return reason
        case .available, .estimated:
            return nil
        }
    }

    var hasFreshValue: Bool {
        switch availability {
        case .available, .estimated:
            return value != nil
        case .stale, .unavailable:
            return false
        }
    }
}
