import Foundation

/// Tổng CPU/footprint của tất cả tiến trình thuộc một app GUI.
struct AppTotalReadings: Sendable, Equatable {
    let cpu: MetricReading<Double>
    let footprint: MetricReading<UInt64>
    let processCount: Int
}

/// Cộng metric các tiến trình đã được gán cho một app GUI.
/// Thuần, không I/O; metric thiếu được bỏ khỏi tổng và đánh dấu estimated
/// nếu coverage chưa đủ, giữ đúng semantics của `MetricReading`.
enum AppUsageAggregator {
    static let aggregateCPUSource =
        "App process CPU total · \(ProcessUsageReader.source)"

    static func aggregate(
        members: [ProcessProcessReadings],
        capturedAt: Date
    ) -> AppTotalReadings {
        let total = members.count
        guard total > 0 else {
            return AppTotalReadings(
                cpu: .unavailable(.notCollected, unit: OverviewEngine.cpuUnit, source: aggregateCPUSource),
                footprint: .unavailable(.notCollected, unit: "bytes", source: ProcessUsageReader.source),
                processCount: 0
            )
        }

        let measuredCPU = members.filter { $0.cpu.hasFreshValue && $0.cpu.value != nil }
        let measuredFootprint = members.filter {
            $0.footprint.hasFreshValue && $0.footprint.value != nil
        }

        let cpu: MetricReading<Double>
        if measuredCPU.isEmpty {
            let reason = members.compactMap { $0.cpu.unavailableReason }.first ?? .readFailed
            cpu = .unavailable(reason, unit: OverviewEngine.cpuUnit, source: aggregateCPUSource)
        } else {
            let sum = measuredCPU.compactMap { $0.cpu.value }.reduce(0, +)
            let source = "Total \(measuredCPU.count)/\(total) processes · \(ProcessUsageReader.source)"
            if measuredCPU.count == total {
                cpu = .available(
                    sum, unit: OverviewEngine.cpuUnit, source: source, capturedAt: capturedAt
                )
            } else {
                cpu = .estimated(
                    sum, unit: OverviewEngine.cpuUnit, source: source, capturedAt: capturedAt
                )
            }
        }

        let footprint: MetricReading<UInt64>
        if measuredFootprint.isEmpty {
            let reason = members.compactMap { $0.footprint.unavailableReason }.first ?? .readFailed
            footprint = .unavailable(
                reason, unit: "bytes", source: ProcessUsageReader.source
            )
        } else {
            let sum = measuredFootprint.compactMap { $0.footprint.value }.reduce(0, +)
            let source = "Estimated total \(measuredFootprint.count)/\(total) processes · \(ProcessUsageReader.source)"
            if measuredFootprint.count == total && total == 1 {
                footprint = .available(
                    sum, unit: "bytes", source: source, capturedAt: capturedAt
                )
            } else {
                footprint = .estimated(
                    sum, unit: "bytes", source: source, capturedAt: capturedAt
                )
            }
        }

        return AppTotalReadings(
            cpu: cpu,
            footprint: footprint,
            processCount: total
        )
    }

    static func makeAppUsage(
        app: RunningAppMetadata,
        mainStartTicks: UInt64?,
        members: [ProcessProcessReadings],
        capturedAt: Date
    ) -> AppUsage {
        let totals = aggregate(members: members, capturedAt: capturedAt)
        return AppUsage(
            id: AppInstanceID(
                pid: app.pid,
                startTimeTicks: mainStartTicks,
                bundleIdentifier: app.bundleIdentifier
            ),
            pid: app.pid,
            name: app.displayName,
            bundleIdentifier: app.bundleIdentifier,
            executableName: app.executableName,
            iconPNGData: app.iconPNGData,
            cpu: totals.cpu,
            footprint: totals.footprint
        )
    }
}
