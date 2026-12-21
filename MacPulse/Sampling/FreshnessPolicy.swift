import Foundation

/// Quy tắc freshness dùng chung cho các nhóm metric trong `OverviewModel`.
///
/// `capturedAt` phải là thời điểm **hoàn tất** lượt đọc (monotonic), không phải
/// lúc bắt đầu, để một lượt quét chậm không bị coi là cũ ngay khi vừa publish.
enum FreshnessPolicy {
    static func staleThreshold(refreshInterval: Duration) -> Duration {
        refreshInterval + refreshInterval + refreshInterval
    }

    static func isOverdue(
        capturedAt: ContinuousClock.Instant?,
        now: ContinuousClock.Instant,
        threshold: Duration
    ) -> Bool {
        guard let capturedAt else { return false }
        return now - capturedAt >= threshold
    }
}
