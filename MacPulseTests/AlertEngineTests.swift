import Foundation
import Testing
@testable import MacPulse

@Suite("AlertEngine")
struct AlertEngineTests {
    private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)
    private let baseInstant = ContinuousClock().now

    private func instant(_ seconds: Double) -> ContinuousClock.Instant {
        baseInstant + .seconds(seconds)
    }

    private func date(_ seconds: Double) -> Date {
        baseDate.addingTimeInterval(seconds)
    }

    private func input(
        at seconds: Double,
        cpuBusy: Double?,
        pressure: MemoryPressure? = .normal,
        workloads: WorkloadSnapshot? = nil,
        previousWorkloads: [WorkloadHistoryPoint] = []
    ) -> AlertEngineInput {
        AlertEngineInput(
            instant: instant(seconds),
            date: date(seconds),
            cpuBusy: cpuBusy,
            pressure: pressure,
            workloads: workloads,
            previousWorkloads: previousWorkloads
        )
    }

    private func replay(
        _ engine: inout AlertEngine,
        settings: AlertSettings,
        samples: [(Double, Double?)],
        pressure: MemoryPressure? = .normal,
        workloads: WorkloadSnapshot? = nil
    ) -> [AlertEngineOutput] {
        samples.map { offset, busy in
            engine.evaluate(
                input(at: offset, cpuBusy: busy, pressure: pressure, workloads: workloads),
                settings: settings
            )
        }
    }

    private func workload(
        _ group: WorkloadGroupID,
        cpu: Double?,
        footprint: UInt64?
    ) -> WorkloadUsage {
        let process = WorkloadProcess(
            id: ProcessIdentity(pid: 100, startTimeMicros: 100),
            pid: 100,
            name: "proc",
            executableName: "proc",
            role: "proc",
            confidence: .exact,
            reason: "fixture",
            isRoot: true,
            parentID: nil,
            depth: 0,
            cpu: cpu.map { .available($0, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: baseDate) }
                ?? .unavailable(.warmingUp, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: footprint.map { .available($0, unit: "bytes", source: "fixture", capturedAt: baseDate) }
                ?? .unavailable(.warmingUp, unit: "bytes", source: "fixture")
        )
        return WorkloadUsage(
            id: group,
            title: group.title,
            members: [process],
            cpu: process.cpu,
            footprint: process.footprint,
            coverage: WorkloadCoverage(measuredCPU: cpu == nil ? 0 : 1, measuredFootprint: footprint == nil ? 0 : 1, total: 1),
            capturedAt: baseDate
        )
    }

    private func snapshot(_ usages: [WorkloadUsage]) -> WorkloadSnapshot {
        WorkloadSnapshot(capturedAt: baseDate, workloads: usages)
    }

    @Test("CPU tải kéo dài kích hoạt dashboard ở 90 giây và critical ở 120 giây")
    func cpuSustainedLoadTriggers() {
        var engine = AlertEngine()
        let settings = AlertSettings()
        let offsets = stride(from: 0.0, through: 120.0, by: 10.0).map { ($0, Optional(95.0)) }
        let outputs = replay(&engine, settings: settings, samples: offsets)

        #expect(outputs[8].newlyTriggered.isEmpty) // t=80, chưa đủ 90 giây
        #expect(outputs[9].newlyTriggered.map(\.level) == [.dashboard]) // t=90
        #expect(outputs[11].newlyTriggered.isEmpty) // t=110
        #expect(outputs[12].newlyTriggered.map(\.level) == [.critical]) // t=120
        #expect(engine.events.count == 2)
        #expect(engine.events.allSatisfy { $0.isOpen })
        #expect(engine.activeKinds == [.cpuHigh])
    }

    @Test("Spike ngắn không kích hoạt đợt")
    func cpuShortSpikeDoesNotTrigger() {
        var engine = AlertEngine()
        let samples: [(Double, Double?)] = (0..<10).map { Double($0 * 10) }.map { offset in
            (offset, offset == 80 ? 95.0 : 10.0)
        }
        let outputs = replay(&engine, settings: AlertSettings(), samples: samples)

        #expect(outputs.allSatisfy { $0.newlyTriggered.isEmpty })
        #expect(engine.events.isEmpty)
        #expect(outputs.last?.activeKinds.isEmpty == true)
    }

    @Test("Gap và mẫu thiếu làm hỏng cửa sổ, phải tích lũy lại từ đầu")
    func cpuGapAndInvalidResetWindow() {
        var engine = AlertEngine()
        let settings = AlertSettings()

        _ = replay(&engine, settings: settings, samples: [(0, 95), (10, 95)])
        // Gap 30 giây (> 15) khi tới t=40: cửa sổ mới chỉ bắt đầu ở t=40.
        let afterGap = replay(
            &engine, settings: settings,
            samples: stride(from: 40.0, through: 120.0, by: 10.0).map { ($0, Optional(95.0)) }
        )
        #expect(afterGap.allSatisfy { $0.newlyTriggered.isEmpty })

        // Mẫu nil ở t=130 phá vỡ chuỗi; chuỗi mới từ t=140 cần đủ 90 giây.
        _ = engine.evaluate(input(at: 130, cpuBusy: nil), settings: settings)
        let rebuilt = replay(
            &engine, settings: settings,
            samples: stride(from: 140.0, through: 230.0, by: 10.0).map { ($0, Optional(95.0)) }
        )
        #expect(rebuilt.dropLast().allSatisfy { $0.newlyTriggered.isEmpty })
        #expect(rebuilt.last?.newlyTriggered.map(\.level) == [.dashboard])
    }

    @Test("Hồi phục đóng đợt; cooldown chặn đợt mới cùng loại/mức")
    func cpuRecoveryClosesAndCooldownSuppresses() {
        var engine = AlertEngine()
        let settings = AlertSettings()

        _ = replay(
            &engine, settings: settings,
            samples: stride(from: 0.0, through: 120.0, by: 10.0).map { ($0, Optional(95.0)) }
        )
        #expect(engine.events.count == 2)

        // Idle 50% (>25) liên tục 30 giây từ t=130: đóng đợt ở t=160.
        let recovery = replay(
            &engine, settings: settings,
            samples: stride(from: 130.0, through: 160.0, by: 10.0).map { ($0, Optional(50.0)) }
        )
        #expect(recovery.last?.events.allSatisfy { !$0.isOpen } == true)
        #expect(engine.events.compactMap(\.endedAt).count == 2)

        // Tải cao trở lại từ t=170: điều kiện đạt lại ở t=260 (dashboard)
        // nhưng cooldown 5 phút tính từ lần kích hoạt (t=90) vẫn chặn.
        let retrigger = replay(
            &engine, settings: settings,
            samples: stride(from: 170.0, through: 260.0, by: 10.0).map { ($0, Optional(95.0)) }
        )
        #expect(retrigger.allSatisfy { $0.newlyTriggered.isEmpty })
        // Dashboard vẫn active ở mức điều kiện dù chưa tạo đợt mới.
        #expect(retrigger.last?.activeKinds.contains(.cpuHigh) == true)

        // Tới t=390 (đúng 300 giây sau t=90) mới được tạo đợt dashboard mới;
        // critical chỉ được tạo ở t=420 (300 giây sau t=120).
        let later = replay(
            &engine, settings: settings,
            samples: stride(from: 270.0, through: 420.0, by: 10.0).map { ($0, Optional(95.0)) }
        )
        let triggeredLevels = later.flatMap(\.newlyTriggered).map(\.level)
        #expect(triggeredLevels.contains(.dashboard))
        #expect(triggeredLevels.contains(.critical))
    }

    @Test("RAM: warning 60 giây kích hoạt dashboard, critical 60 giây kích hoạt đợt nghiêm trọng")
    func memoryPressureTriggers() {
        var engine = AlertEngine()
        let settings = AlertSettings()

        var outputs: [AlertEngineOutput] = []
        for second in stride(from: 0.0, through: 50.0, by: 10.0) {
            outputs.append(engine.evaluate(input(at: second, cpuBusy: 10, pressure: .warning), settings: settings))
        }
        #expect(outputs.allSatisfy { $0.newlyTriggered.isEmpty })

        let at60 = engine.evaluate(input(at: 60, cpuBusy: 10, pressure: .warning), settings: settings)
        #expect(at60.newlyTriggered.map(\.level) == [.dashboard])
        #expect(at60.events.first?.kind == .memoryPressure)

        _ = engine.evaluate(input(at: 70, cpuBusy: 10, pressure: .critical), settings: settings)
        let at130 = engine.evaluate(input(at: 130, cpuBusy: 10, pressure: .critical), settings: settings)
        #expect(at130.newlyTriggered.map(\.level) == [.critical])

        // Trở về normal liên tục 30 giây (t=140..170) đóng cả hai đợt.
        var last: AlertEngineOutput?
        for second in stride(from: 140.0, through: 170.0, by: 10.0) {
            last = engine.evaluate(input(at: second, cpuBusy: 10, pressure: .normal), settings: settings)
        }
        #expect(last?.events.allSatisfy { !$0.isOpen } == true)
        #expect(engine.events.count == 2)
    }

    @Test("Tắt rule thì không tạo đợt nhưng cửa sổ vẫn tích lũy khi bật lại")
    func disabledRuleDoesNotTrigger() {
        var engine = AlertEngine()
        var settings = AlertSettings()
        settings.memoryDashboardEnabled = false

        for second in stride(from: 0.0, through: 60.0, by: 10.0) {
            _ = engine.evaluate(input(at: second, cpuBusy: 10, pressure: .warning), settings: settings)
        }
        #expect(engine.events.isEmpty)

        settings.memoryDashboardEnabled = true
        let output = engine.evaluate(input(at: 70, cpuBusy: 10, pressure: .warning), settings: settings)
        #expect(output.newlyTriggered.map(\.level) == [.dashboard])
    }

    @Test("Giới hạn 100 đợt gần nhất, không tăng vô hạn khi chạy lâu")
    func eventsAreCapped() {
        var engine = AlertEngine()
        var settings = AlertSettings()
        settings.cpuDashboardDurationSeconds = 10
        settings.cpuCriticalDurationSeconds = 100_000
        settings.cooldownSeconds = 0
        settings.rearmDurationSeconds = 0

        for cycle in 0..<105 {
            let base = Double(cycle * 25)
            _ = replay(
                &engine, settings: settings,
                samples: [(base, 95), (base + 5, 95), (base + 10, 95), (base + 15, 0)]
            )
        }

        #expect(engine.events.count == 100)
        #expect(engine.events.allSatisfy { !$0.isOpen })
        #expect(engine.events.last?.triggeredAt == date(104 * 25 + 10))
    }

    @Test("Contributor: CPU sắp xếp theo CPU, RAM kèm thay đổi footprint so với mẫu trước")
    func contributorsAreRecorded() {
        let workloads = snapshot([
            workload(.tool(.xcode), cpu: 80, footprint: 300),
            workload(.tool(.simulator), cpu: 40, footprint: 900),
            workload(.tool(.vsCode), cpu: 120, footprint: 100),
            workload(.tool(.codex), cpu: 10, footprint: 50),
        ])
        let previous = [
            WorkloadHistoryPoint(groupID: .tool(.xcode), title: "Xcode", cpuPercent: 70, footprintBytes: 100),
            WorkloadHistoryPoint(groupID: .tool(.simulator), title: "Simulator", cpuPercent: 30, footprintBytes: 950),
        ]

        var cpuEngine = AlertEngine()
        var cpuEvent: AlertEvent?
        for second in stride(from: 0.0, through: 90.0, by: 10.0) {
            let output = cpuEngine.evaluate(
                input(at: second, cpuBusy: 95, workloads: workloads, previousWorkloads: previous),
                settings: AlertSettings()
            )
            if let event = output.newlyTriggered.first { cpuEvent = event }
        }
        #expect(cpuEvent?.contributors.map(\.title) == ["VS Code", "Xcode", "Simulator"])
        #expect(cpuEvent?.contributors.first(where: { $0.title == "Xcode" })?.footprintChangeBytes == 200)

        var memoryEngine = AlertEngine()
        var memoryEvent: AlertEvent?
        for second in stride(from: 0.0, through: 60.0, by: 10.0) {
            let output = memoryEngine.evaluate(
                input(at: second, cpuBusy: 10, pressure: .warning, workloads: workloads, previousWorkloads: previous),
                settings: AlertSettings()
            )
            if let event = output.newlyTriggered.first { memoryEvent = event }
        }
        #expect(memoryEvent?.contributors.map(\.title) == ["Simulator", "Xcode", "VS Code"])
        #expect(memoryEvent?.contributors.first(where: { $0.title == "Simulator" })?.footprintChangeBytes == -50)
    }
}
