import Foundation
import Testing
@testable import MacPulse

struct SavedSessionStoreTests {
    private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

    private func tempDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("macpulse-saved-tests-\(UUID().uuidString)", isDirectory: true)
    }

    private func makeSession(createdAt: Date) -> SavedSession {
        let instant = ContinuousClock().now
        let samples = [
            HistorySample(
                sequence: 0, instant: instant, date: baseDate, segment: 0,
                cpuBusy: 42, pressure: .warning, memoryUsedBytes: 100, swapUsedBytes: 0,
                workloads: [
                    WorkloadHistoryPoint(groupID: .tool(.xcode), title: "Xcode", cpuPercent: 80, footprintBytes: 900),
                    WorkloadHistoryPoint(groupID: .shared, title: "Shared", cpuPercent: nil, footprintBytes: nil)
                ],
                fanRPMs: [2_321, nil], thermalLevel: .fair, cpuTemperature: 56.4
            ),
            HistorySample(
                sequence: 1, instant: instant + .seconds(2), date: baseDate.addingTimeInterval(2), segment: 0,
                cpuBusy: nil, pressure: nil, memoryUsedBytes: nil, swapUsedBytes: nil,
                workloads: [], fanRPMs: [], thermalLevel: nil, cpuTemperature: nil
            )
        ]
        let marks = [SessionMark(id: UUID(), date: baseDate, label: "Build started")]
        return SavedSession.snapshot(name: "Test session", samples: samples, marks: marks, createdAt: createdAt)
    }

    @Test func saveListAndReloadRoundTrip() throws {
        let store = SavedSessionStore(directory: tempDirectory())
        let original = makeSession(createdAt: baseDate)
        try store.save(original)

        let listed = store.list()
        #expect(listed == [original])

        let reloaded = try #require(listed.first)
        #expect(reloaded.samples.first?.cpuBusy == 42)
        #expect(reloaded.samples.first?.pressureRaw == "Warning")
        #expect(reloaded.samples.first?.fanRPMs == [2_321, nil])
        #expect(reloaded.samples.first?.thermalRaw == "Fair")
        #expect(reloaded.samples.first?.cpuTemperature == 56.4)
        #expect(reloaded.samples.first?.workloads.map(\.groupKey) == ["tool:Xcode", "shared"])
        #expect(reloaded.samples.last?.cpuBusy == nil)
        #expect(reloaded.sessionMarks.first?.label == "Build started")

        let history = reloaded.historySamples
        #expect(history.count == 2)
        #expect(history.first?.date == baseDate)
        #expect(history.last?.date == baseDate.addingTimeInterval(2))
        #expect(history.first?.workloads.first?.groupID == .tool(.xcode))
    }

    @Test func deleteRemovesOnlyThatSession() throws {
        let store = SavedSessionStore(directory: tempDirectory())
        let first = makeSession(createdAt: baseDate)
        let second = makeSession(createdAt: baseDate.addingTimeInterval(60))
        try store.save(first)
        try store.save(second)
        #expect(store.list().map(\.id) == [second.id, first.id])

        try store.delete(id: first.id)
        #expect(store.list().map(\.id) == [second.id])
    }

    @Test func savePrunesToNewestMaximum() throws {
        let store = SavedSessionStore(directory: tempDirectory())
        let total = SavedSessionStore.maximumSessions + 5
        for index in 0..<total {
            try store.save(makeSession(createdAt: baseDate.addingTimeInterval(Double(index))))
        }
        let listed = store.list()
        #expect(listed.count == SavedSessionStore.maximumSessions)
        #expect(listed.first?.createdAt == baseDate.addingTimeInterval(Double(total - 1)))
        #expect(listed.last?.createdAt == baseDate.addingTimeInterval(5))
    }

    @Test func emptyDirectoryListsNothing() {
        let store = SavedSessionStore(directory: tempDirectory())
        #expect(store.list().isEmpty)
    }
}
