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
            makeApp(pid: 4101, name: "Xcode", bundleID: "com.example.preview.xcode", footprintBytes: 9_040_000_000, cpuPercent: 135.2, at: now),
            makeApp(pid: 4202, name: "Simulator", bundleID: "com.example.preview.simulator", footprintBytes: 4_400_000_000, cpuPercent: 12.3, at: now),
            makeApp(pid: 4303, name: "Safari", bundleID: "com.example.preview.safari", footprintBytes: 1_450_000_000, at: now),
            makeApp(pid: 4404, name: "Figma", bundleID: "com.example.preview.figma", footprintBytes: 851_443_712, at: now),
            makeApp(pid: 4505, name: "Terminal", bundleID: "com.example.preview.terminal", footprintBytes: 100_663_296, at: now),
            makeApp(pid: 4606, name: "Tiện ích không quyền", bundleID: nil, footprintBytes: nil, failure: .permissionDenied, at: now)
        ]
        return OverviewSnapshot(
            system: SystemReadings(
                sampledAt: now,
                totalCPU: .available(34.6, unit: "%", source: HostCPUSampler.source, capturedAt: now),
                pressure: .available(.warning, unit: "mức", source: SystemMemoryReader.pressureSource, capturedAt: now),
                swapUsed: .available(128 * 1_048_576, unit: "bytes", source: SystemMemoryReader.swapSource, capturedAt: now)
            ),
            reference: reference,
            apps: apps,
            appsSampledAt: now
        )
    }

    static var warmingUpSnapshot: OverviewSnapshot {
        let now = Date(timeIntervalSince1970: 1_800_000_100)
        let apps: [AppUsage] = [
            makeApp(pid: 5101, name: "Xcode", bundleID: "com.example.preview.xcode", footprintBytes: 8_120_000_000, at: now),
            makeApp(pid: 5202, name: "Safari", bundleID: "com.example.preview.safari", footprintBytes: 1_200_000_000, at: now),
            makeApp(pid: 5303, name: "Tiến trình vừa thoát", bundleID: "com.example.preview.exited", footprintBytes: nil, failure: .processExited, at: now)
        ]
        return OverviewSnapshot(
            system: SystemReadings(
                sampledAt: now,
                totalCPU: .unavailable(.warmingUp, unit: "%", source: HostCPUSampler.source),
                pressure: .unavailable(.notCollected, unit: "mức", source: SystemMemoryReader.pressureSource),
                swapUsed: .available(0, unit: "bytes", source: SystemMemoryReader.swapSource, capturedAt: now)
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
