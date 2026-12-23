#if DEBUG
import Foundation

/// Fixture chỉ dành cho SwiftUI preview. Không được dùng trong đường chạy thật.
enum M1PreviewFixtures {
    static let reference = SystemReference(
        logicalCoreCount: 10,
        physicalMemoryBytes: 32 * 1_073_741_824
    )

    static var populatedSnapshot: OverviewSnapshot {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let apps: [AppUsage] = [
            makeApp(pid: 4101, name: "Xcode", bundleID: "com.example.preview.xcode", footprintBytes: 6_650_000_000, cpuPercent: 142, at: now),
            makeApp(pid: 4202, name: "iOS Simulator", bundleID: "com.example.preview.simulator", footprintBytes: 5_260_000_000, cpuPercent: 121, at: now),
            makeApp(pid: 4303, name: "Chrome", bundleID: "com.example.preview.chrome", footprintBytes: 6_010_000_000, cpuPercent: 38, at: now),
            makeApp(pid: 4404, name: "MacPulse", bundleID: "local.macpulse.app", footprintBytes: 67_108_864, cpuPercent: 2, at: now),
            makeApp(pid: 4505, name: "Terminal", bundleID: "com.example.preview.terminal", footprintBytes: 100_663_296, at: now),
            makeApp(pid: 4606, name: "No-access helper", bundleID: nil, footprintBytes: nil, failure: .permissionDenied, at: now)
        ]
        return OverviewSnapshot(
            system: SystemReadings(
                sampledAt: now,
                totalCPU: .available(46, unit: "%", source: HostCPUSampler.source, capturedAt: now),
                pressure: .available(.warning, unit: "level", source: SystemMemoryReader.pressureSource, capturedAt: now),
                memoryUsed: .available(UInt64(28.4 * 1_073_741_824), unit: "bytes", source: SystemMemoryReader.memoryUsedSource, capturedAt: now),
                swapUsed: .available(0, unit: "bytes", source: SystemMemoryReader.swapSource, capturedAt: now),
                fans: [
                    .available(2_321, unit: FanSpeedReader.unit, source: FanSpeedReader.source, capturedAt: now),
                    .available(2_521, unit: FanSpeedReader.unit, source: FanSpeedReader.source, capturedAt: now)
                ],
                thermal: .available(.fair, unit: ThermalStateReader.unit, source: ThermalStateReader.source, capturedAt: now),
                cpuTemperature: .available(56.4, unit: FanSpeedReader.temperatureUnit, source: FanSpeedReader.source, capturedAt: now)
            ),
            reference: reference,
            apps: apps,
            appsSampledAt: now
        )
    }

    static var warmingUpSnapshot: OverviewSnapshot {
        let now = Date(timeIntervalSince1970: 1_800_000_100)
        let apps: [AppUsage] = [
            makeApp(pid: 5101, name: "Xcode", bundleID: "com.example.preview.xcode", footprintBytes: 6_650_000_000, at: now),
            makeApp(pid: 5202, name: "Chrome", bundleID: "com.example.preview.chrome", footprintBytes: 1_200_000_000, at: now),
            makeApp(pid: 5303, name: "Recently exited", bundleID: "com.example.preview.exited", footprintBytes: nil, failure: .processExited, at: now)
        ]
        return OverviewSnapshot(
            system: SystemReadings(
                sampledAt: now,
                totalCPU: .unavailable(.warmingUp, unit: "%", source: HostCPUSampler.source),
                pressure: .unavailable(.notCollected, unit: "level", source: SystemMemoryReader.pressureSource),
                memoryUsed: .unavailable(.warmingUp, unit: "bytes", source: SystemMemoryReader.memoryUsedSource),
                swapUsed: .available(0, unit: "bytes", source: SystemMemoryReader.swapSource, capturedAt: now),
                fans: [
                    .unavailable(.notCollected, unit: FanSpeedReader.unit, source: FanSpeedReader.source),
                    .unavailable(.notCollected, unit: FanSpeedReader.unit, source: FanSpeedReader.source)
                ],
                thermal: .unavailable(.notCollected, unit: ThermalStateReader.unit, source: ThermalStateReader.source),
                cpuTemperature: .unavailable(.notCollected, unit: FanSpeedReader.temperatureUnit, source: FanSpeedReader.source)
            ),
            reference: reference,
            apps: apps,
            appsSampledAt: now
        )
    }

    private static func makeApp(
        pid: Int32,
        name: String,
        bundleID: String?,
        footprintBytes: UInt64?,
        cpuPercent: Double? = nil,
        failure: MetricUnavailableReason? = nil,
        at timestamp: Date
    ) -> AppUsage {
        let footprint: MetricReading<UInt64>
        if let footprintBytes {
            footprint = .available(
                footprintBytes,
                unit: "bytes",
                source: ProcessUsageReader.source,
                capturedAt: timestamp
            )
        } else {
            footprint = .unavailable(
                failure ?? .readFailed,
                unit: "bytes",
                source: ProcessUsageReader.source
            )
        }

        let cpu = cpuPercent.map {
            MetricReading.available($0, unit: OverviewEngine.cpuUnit, source: ProcessUsageReader.source, capturedAt: timestamp)
        } ?? .unavailable(failure ?? .warmingUp, unit: OverviewEngine.cpuUnit, source: ProcessUsageReader.source)

        return AppUsage(
            id: AppInstanceID(
                pid: pid,
                startTimeTicks: 1_700_000_000_000_000 + UInt64(pid),
                bundleIdentifier: bundleID
            ),
            pid: pid,
            name: name,
            bundleIdentifier: bundleID,
            executableName: name,
            iconPNGData: nil,
            cpu: cpu,
            footprint: footprint
        )
    }
}
#endif
