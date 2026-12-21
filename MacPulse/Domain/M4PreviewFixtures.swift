#if DEBUG
import Foundation

/// Fixture DEBUG cho Alerts/Settings/chart M4. Dùng AlertEngine thật trên
/// chuỗi mô phỏng để tạo đợt mẫu; không dùng trong đường chạy thật.
enum M4PreviewFixtures {
    static let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

    private static func makeSamples() -> (history: [HistorySample], events: [AlertEvent]) {
        let clock = ContinuousClock()
        let base = clock.now
        var buffer = SystemHistoryBuffer()
        var engine = AlertEngine()
        let settings = AlertSettings()
        let workloads = M3PreviewFixtures.populatedWorkloads

        for step in 0...30 {
            let offset = Double(step * 10)
            let busy: Double = offset >= 120 ? 92 : (offset >= 60 ? 55 : 25)
            let pressure: MemoryPressure = offset >= 180 ? .critical : (offset >= 120 ? .warning : .normal)
            let instant = base + .seconds(offset)
            let sampleDate = baseDate.addingTimeInterval(offset)
            _ = buffer.append(
                instant: instant,
                date: sampleDate,
                cpuBusy: busy,
                pressure: pressure,
                memoryUsedBytes: UInt64((18 + offset / 30) * 1_073_741_824),
                swapUsedBytes: 0,
                workloads: workloads,
                window: .seconds(600),
                maximumGap: .seconds(15)
            )
            _ = engine.evaluate(
                AlertEngineInput(
                    instant: instant,
                    date: sampleDate,
                    cpuBusy: busy,
                    pressure: pressure,
                    workloads: workloads,
                    previousWorkloads: buffer.workloadPoints(near: sampleDate.addingTimeInterval(-60))
                ),
                settings: settings
            )
        }
        return (buffer.samples, Array(engine.events.reversed()))
    }

    static var historySamples: [HistorySample] { makeSamples().history }
    static var alertEvents: [AlertEvent] { makeSamples().events }

    @MainActor
    static var previewModel: OverviewModel {
        let built = makeSamples()
        return OverviewModel.preview(
            snapshot: M3PreviewFixtures.overviewSnapshot,
            historySamples: built.history,
            alertEvents: built.events,
            monitorSettings: MonitorSettings()
        )
    }
}
#endif
