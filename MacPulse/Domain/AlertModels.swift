import Foundation

/// Loại đợt tải có thể tạo cảnh báo (M4). Không có loại theo từng app trong M4.
enum AlertKind: String, Sendable, Equatable, Hashable, CaseIterable {
    case cpuHigh = "CPU"
    case memoryPressure = "Memory pressure"

    var title: String { rawValue }
}

/// Mức hiển thị của một đợt: chỉ dashboard, hoặc nghiêm trọng (tạo cảnh báo trong app).
enum AlertLevel: String, Sendable, Equatable, Hashable, Comparable {
    case dashboard = "Dashboard"
    case critical = "Critical"

    private var rank: Int {
        switch self {
        case .dashboard: return 0
        case .critical: return 1
        }
    }

    static func < (lhs: AlertLevel, rhs: AlertLevel) -> Bool {
        lhs.rank < rhs.rank
    }
}

/// Một nhóm đóng góp được ghi lại tại thời điểm kích hoạt đợt.
struct AlertContributor: Sendable, Equatable, Identifiable {
    let groupID: WorkloadGroupID
    let title: String
    let cpuPercent: Double?
    let footprintBytes: UInt64?
    /// Thay đổi footprint so với mẫu khoảng 60 giây trước khi kích hoạt, nếu có.
    let footprintChangeBytes: Int64?

    var id: WorkloadGroupID { groupID }
}

/// Một đợt tải đã kích hoạt. `startedAt` là đầu cửa sổ điều kiện,
/// `triggeredAt` là thời điểm đủ ngưỡng, `endedAt` nil khi đợt còn mở.
struct AlertEvent: Sendable, Equatable, Identifiable {
    let id: UUID
    let kind: AlertKind
    let level: AlertLevel
    let startedAt: Date
    let triggeredAt: Date
    var endedAt: Date?
    let summary: String
    let thresholdText: String
    let contributors: [AlertContributor]
    let cpuBusyAtTrigger: Double?
    let pressureAtTrigger: MemoryPressure?

    var isOpen: Bool { endedAt == nil }

    init(
        id: UUID = UUID(),
        kind: AlertKind,
        level: AlertLevel,
        startedAt: Date,
        triggeredAt: Date,
        endedAt: Date? = nil,
        summary: String,
        thresholdText: String,
        contributors: [AlertContributor],
        cpuBusyAtTrigger: Double? = nil,
        pressureAtTrigger: MemoryPressure? = nil
    ) {
        self.id = id
        self.kind = kind
        self.level = level
        self.startedAt = startedAt
        self.triggeredAt = triggeredAt
        self.endedAt = endedAt
        self.summary = summary
        self.thresholdText = thresholdText
        self.contributors = contributors
        self.cpuBusyAtTrigger = cpuBusyAtTrigger
        self.pressureAtTrigger = pressureAtTrigger
    }
}

/// Ngưỡng và chính sách đợt tải. Thời lượng lưu bằng giây để mã hoá UserDefaults.
struct AlertSettings: Sendable, Equatable, Codable {
    var cpuIdleDashboardThreshold: Double = 20
    var cpuDashboardDurationSeconds: Double = 90
    var cpuIdleCriticalThreshold: Double = 10
    var cpuCriticalDurationSeconds: Double = 120

    var memoryDashboardDurationSeconds: Double = 60
    var memoryCriticalDurationSeconds: Double = 60

    var cpuDashboardEnabled: Bool = true
    var cpuCriticalEnabled: Bool = true
    var memoryDashboardEnabled: Bool = true
    var memoryCriticalEnabled: Bool = true

    /// Mở lại đợt sau khi hồi phục liên tục khoảng thời gian này.
    var rearmDurationSeconds: Double = 30
    /// CPU hồi phục khi idle cao hơn giá trị này.
    var cpuRearmIdleAbovePercent: Double = 25
    /// Không tạo đợt mới cùng loại/mức trước thời điểm này tính từ lần kích hoạt trước.
    var cooldownSeconds: Double = 300
    /// Khoảng trống lớn hơn mức này làm hỏng cửa sổ trung bình/pauses điều kiện.
    var maximumSampleGapSeconds: Double = 15

    var cpuDashboardDuration: Duration { .seconds(cpuDashboardDurationSeconds) }
    var cpuCriticalDuration: Duration { .seconds(cpuCriticalDurationSeconds) }
    var memoryDashboardDuration: Duration { .seconds(memoryDashboardDurationSeconds) }
    var memoryCriticalDuration: Duration { .seconds(memoryCriticalDurationSeconds) }
    var rearmDuration: Duration { .seconds(rearmDurationSeconds) }
    var cooldownDuration: Duration { .seconds(cooldownSeconds) }
    var maximumSampleGap: Duration { .seconds(maximumSampleGapSeconds) }

    var cpuDashboardThresholdText: String {
        "CPU idle ≤\(Self.trim(cpuIdleDashboardThreshold))% over \(Self.trim(cpuDashboardDurationSeconds)) seconds"
    }

    var cpuCriticalThresholdText: String {
        "CPU idle ≤\(Self.trim(cpuIdleCriticalThreshold))% over \(Self.trim(cpuCriticalDurationSeconds)) seconds"
    }

    var memoryDashboardThresholdText: String {
        "Memory pressure warning or higher for \(Self.trim(memoryDashboardDurationSeconds)) seconds"
    }

    var memoryCriticalThresholdText: String {
        "Memory pressure critical for \(Self.trim(memoryCriticalDurationSeconds)) seconds"
    }

    static func trim(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0
            ? String(Int(value))
            : value.formatted(.number.precision(.fractionLength(0...1)))
    }
}

/// Cài đặt giám sát lưu cục bộ (UserDefaults). Không chứa dữ liệu tiến trình.
struct MonitorSettings: Sendable, Equatable, Codable {
    var samplingIntervalSeconds: Double = 2
    var historyWindowSeconds: Double = 300
    var alertSettings = AlertSettings()
    /// Thông báo macOS khi chạy nền: mặc định tắt, chỉ bật theo lựa chọn của người dùng.
    var macOSNotificationsEnabled: Bool = false

    static let samplingIntervalOptions: [Double] = [1, 2, 5, 10]
    static let historyWindowOptions: [Double] = [60, 300]

    var samplingInterval: Duration { .seconds(samplingIntervalSeconds) }
    var historyWindow: Duration { .seconds(historyWindowSeconds) }

    var samplingIntervalText: String {
        "\(AlertSettings.trim(samplingIntervalSeconds)) seconds"
    }

    var historyWindowText: String {
        historyWindowSeconds >= 60 && historyWindowSeconds.truncatingRemainder(dividingBy: 60) == 0
            ? "\(Int(historyWindowSeconds / 60)) minutes"
            : "\(AlertSettings.trim(historyWindowSeconds)) seconds"
    }
}
