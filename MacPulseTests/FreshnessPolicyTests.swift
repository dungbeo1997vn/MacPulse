import Testing
@testable import MacPulse

@Suite("FreshnessPolicy")
struct FreshnessPolicyTests {
    @Test("Ngưỡng stale là ba nhịp refresh")
    func thresholdIsThreeIntervals() {
        #expect(FreshnessPolicy.staleThreshold(refreshInterval: .seconds(2)) == .seconds(6))
        #expect(FreshnessPolicy.staleThreshold(refreshInterval: .seconds(10)) == .seconds(30))
    }

    @Test("Mốc freshness tính từ lúc hoàn tất: vừa publish không bị coi là cũ")
    func completedScanIsNotOverdueOnPublish() {
        let now = ContinuousClock().now
        let started = now - .seconds(9)
        let finishedImmediatelyBeforePublish = now

        // Trước khi sửa, mốc bị đặt bằng `started`: 9 giây > 6 giây nên vừa publish đã stale.
        #expect(FreshnessPolicy.isOverdue(capturedAt: started, now: now, threshold: .seconds(6)))
        // Sau khi sửa, mốc là thời điểm hoàn tất nên còn tươi.
        #expect(!FreshnessPolicy.isOverdue(capturedAt: finishedImmediatelyBeforePublish, now: now, threshold: .seconds(6)))
    }

    @Test("Biên overdue: đúng ngưỡng là cũ, thiếu 1ms là còn tươi, nil không overdue")
    func boundary() {
        let now = ContinuousClock().now
        #expect(FreshnessPolicy.isOverdue(capturedAt: now - .seconds(6), now: now, threshold: .seconds(6)))
        #expect(!FreshnessPolicy.isOverdue(capturedAt: now - .milliseconds(5_999), now: now, threshold: .seconds(6)))
        #expect(!FreshnessPolicy.isOverdue(capturedAt: nil, now: now, threshold: .seconds(6)))
    }
}
