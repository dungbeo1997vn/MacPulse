import Foundation
import Testing
@testable import MacPulse

@Suite("AppUsageAggregator")
struct AppUsageAggregatorTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    private func freshCPU(_ value: Double) -> MetricReading<Double> {
        .available(value, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at)
    }

    private func freshFootprint(_ value: UInt64) -> MetricReading<UInt64> {
        .available(value, unit: "bytes", source: "fixture", capturedAt: at)
    }

    private func unavailableCPU(_ reason: MetricUnavailableReason) -> MetricReading<Double> {
        .unavailable(reason, unit: OverviewEngine.cpuUnit, source: "fixture")
    }

    private func unavailableFootprint(_ reason: MetricUnavailableReason) -> MetricReading<UInt64> {
        .unavailable(reason, unit: "bytes", source: "fixture")
    }

    @Test("Cộng CPU/footprint nhiều tiến trình; CPU đủ coverage available, footprint tổng estimated")
    func sumsMultipleMembers() {
        let members = [
            ProcessProcessReadings(cpu: freshCPU(10), footprint: freshFootprint(1_000)),
            ProcessProcessReadings(cpu: freshCPU(25), footprint: freshFootprint(2_500)),
        ]
        let total = AppUsageAggregator.aggregate(members: members, capturedAt: at)
        #expect(total.processCount == 2)
        #expect(total.cpu.availability == .available)
        #expect(total.cpu.value == 35)
        #expect(total.cpu.source.contains("Total 2/2 processes"))
        #expect(total.footprint.availability == .estimated)
        #expect(total.footprint.value == 3_500)
        #expect(total.footprint.source.contains("Estimated total 2/2 processes"))
    }

    @Test("Metric thiếu được bỏ khỏi tổng và hạ xuống estimated; thiếu hết giữ reason")
    func partialAndMissingReadings() {
        let partial = [
            ProcessProcessReadings(cpu: freshCPU(40), footprint: freshFootprint(4_000)),
            ProcessProcessReadings(
                cpu: unavailableCPU(.permissionDenied),
                footprint: unavailableFootprint(.permissionDenied)
            ),
        ]
        let estimated = AppUsageAggregator.aggregate(members: partial, capturedAt: at)
        #expect(estimated.cpu.availability == .estimated)
        #expect(estimated.cpu.value == 40)
        #expect(estimated.footprint.availability == .estimated)
        #expect(estimated.footprint.value == 4_000)

        let missing = [
            ProcessProcessReadings(
                cpu: unavailableCPU(.warmingUp),
                footprint: unavailableFootprint(.permissionDenied)
            ),
            ProcessProcessReadings(
                cpu: unavailableCPU(.readFailed),
                footprint: unavailableFootprint(.readFailed)
            ),
        ]
        let unavailable = AppUsageAggregator.aggregate(members: missing, capturedAt: at)
        #expect(unavailable.cpu.unavailableReason == .warmingUp)
        #expect(unavailable.footprint.unavailableReason == .permissionDenied)
        #expect(unavailable.processCount == 2)
    }

    @Test("Không có thành viên trả notCollected; một thành viên giữ footprint available")
    func emptyAndSingleMember() {
        let empty = AppUsageAggregator.aggregate(members: [], capturedAt: at)
        #expect(empty.processCount == 0)
        #expect(empty.cpu.unavailableReason == .notCollected)
        #expect(empty.footprint.unavailableReason == .notCollected)

        let single = AppUsageAggregator.aggregate(
            members: [ProcessProcessReadings(cpu: freshCPU(12), footprint: freshFootprint(900))],
            capturedAt: at
        )
        #expect(single.cpu.availability == .available)
        #expect(single.footprint.availability == .available)
        #expect(single.footprint.value == 900)
    }

    @Test("makeAppUsage dựng đúng identity từ main process và metadata app")
    func buildsAppUsageRow() {
        let metadata = RunningAppMetadata(
            pid: 123,
            bundleIdentifier: "com.example.app",
            bundlePath: "/Applications/Example.app",
            displayName: "Example",
            executableName: "Example",
            iconPNGData: nil
        )
        let row = AppUsageAggregator.makeAppUsage(
            app: metadata,
            mainStartTicks: 9_999,
            members: [
                ProcessProcessReadings(cpu: freshCPU(3), footprint: freshFootprint(100)),
                ProcessProcessReadings(cpu: freshCPU(7), footprint: freshFootprint(200)),
            ],
            capturedAt: at
        )
        #expect(row.id == AppInstanceID(
            pid: 123, startTimeTicks: 9_999, bundleIdentifier: "com.example.app"
        ))
        #expect(row.pid == 123)
        #expect(row.name == "Example")
        #expect(row.cpu.value == 10)
        #expect(row.footprint.value == 300)
    }
}

@Suite("AppSort")
struct AppSortTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    private func app(
        pid: Int32,
        name: String,
        cpu: Double,
        footprint: UInt64
    ) -> AppUsage {
        AppUsage(
            id: AppInstanceID(pid: pid, startTimeTicks: UInt64(pid), bundleIdentifier: nil),
            pid: pid,
            name: name,
            bundleIdentifier: nil,
            executableName: name,
            iconPNGData: nil,
            cpu: .available(cpu, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at),
            footprint: .available(footprint, unit: "bytes", source: "fixture", capturedAt: at)
        )
    }

    @Test("CPU bằng nhau thì footprint lớn hơn đứng trước")
    func cpuTieBreaksByFootprint() {
        let heavy = app(pid: 1, name: "Xcode", cpu: 20, footprint: 3_000)
        let light = app(pid: 2, name: "Helper", cpu: 20, footprint: 50)
        let sorted = [light, heavy].sorted(by: AppSort.cpu.ranksBefore)
        #expect(sorted.map(\.name) == ["Xcode", "Helper"])
    }

    @Test("Footprint bằng nhau thì CPU lớn hơn đứng trước")
    func footprintTieBreaksByCPU() {
        let busy = app(pid: 1, name: "Busy", cpu: 30, footprint: 500)
        let idle = app(pid: 2, name: "Idle", cpu: 5, footprint: 500)
        let sorted = [idle, busy].sorted(by: AppSort.footprint.ranksBefore)
        #expect(sorted.map(\.name) == ["Busy", "Idle"])
    }

    @Test("CPU hiện cùng mức đã làm tròn thì footprint quyết định thứ tự")
    func roundedCPUTieBreaksByFootprint() {
        let light = app(pid: 1, name: "Light", cpu: 3.4, footprint: 50)
        let heavy = app(pid: 2, name: "Heavy", cpu: 2.6, footprint: 1_500)
        let sorted = [light, heavy].sorted(by: AppSort.cpu.ranksBefore)
        #expect(sorted.map(\.name) == ["Heavy", "Light"])
    }

    @Test("CPU giảm dần rồi mới tới footprint")
    func cpuPrimarySort() {
        let xcode = app(pid: 1, name: "Xcode", cpu: 40, footprint: 1_000)
        let lowRAM = app(pid: 2, name: "MacPulse", cpu: 7, footprint: 50)
        let sorted = [lowRAM, xcode].sorted(by: AppSort.cpu.ranksBefore)
        #expect(sorted.map(\.name) == ["Xcode", "MacPulse"])
    }
}
