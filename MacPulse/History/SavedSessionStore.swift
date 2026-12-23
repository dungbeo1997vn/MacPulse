import Foundation

/// Điểm workload đã lưu: giữ khóa nhóm dạng chuỗi để JSON ổn định giữa các
/// phiên bản; khóa lạ khi đọc lại rơi về `unattributed`.
struct SavedWorkloadPoint: Codable, Sendable, Equatable {
    let groupKey: String
    let title: String
    let cpuPercent: Double?
    let footprintBytes: UInt64?

    init(point: WorkloadHistoryPoint) {
        switch point.groupID {
        case .tool(let family):
            groupKey = "tool:\(family.rawValue)"
        case .shared:
            groupKey = "shared"
        case .unattributed:
            groupKey = "unattributed"
        }
        title = point.title
        cpuPercent = point.cpuPercent
        footprintBytes = point.footprintBytes
    }

    var workloadPoint: WorkloadHistoryPoint {
        let groupID: WorkloadGroupID
        if groupKey.hasPrefix("tool:"), let family = WorkloadFamily(rawValue: String(groupKey.dropFirst(5))) {
            groupID = .tool(family)
        } else if groupKey == "shared" {
            groupID = .shared
        } else {
            groupID = .unattributed
        }
        return WorkloadHistoryPoint(
            groupID: groupID, title: title,
            cpuPercent: cpuPercent, footprintBytes: footprintBytes
        )
    }
}

/// Mẫu lịch sử đã lưu xuống đĩa. `instant` monotonic không lưu; khi mở lại
/// dựng từ mốc thời gian thật để chart/đoạn gap hiển thị đúng.
struct SavedSample: Codable, Sendable, Equatable {
    let sequence: Int64
    let date: Date
    let segment: Int
    let cpuBusy: Double?
    let pressureRaw: String?
    let memoryUsedBytes: UInt64?
    let swapUsedBytes: UInt64?
    let workloads: [SavedWorkloadPoint]
    let fanRPMs: [Double?]
    let thermalRaw: String?
    let cpuTemperature: Double?

    init(sample: HistorySample) {
        sequence = sample.sequence
        date = sample.date
        segment = sample.segment
        cpuBusy = sample.cpuBusy
        pressureRaw = sample.pressure?.rawValue
        memoryUsedBytes = sample.memoryUsedBytes
        swapUsedBytes = sample.swapUsedBytes
        workloads = sample.workloads.map(SavedWorkloadPoint.init(point:))
        fanRPMs = sample.fanRPMs
        thermalRaw = sample.thermalLevel?.rawValue
        cpuTemperature = sample.cpuTemperature
    }

    func historySample(instant: ContinuousClock.Instant) -> HistorySample {
        HistorySample(
            sequence: sequence,
            instant: instant,
            date: date,
            segment: segment,
            cpuBusy: cpuBusy,
            pressure: pressureRaw.flatMap(MemoryPressure.init(rawValue:)),
            memoryUsedBytes: memoryUsedBytes,
            swapUsedBytes: swapUsedBytes,
            workloads: workloads.map(\.workloadPoint),
            fanRPMs: fanRPMs,
            thermalLevel: thermalRaw.flatMap(ThermalLevel.init(rawValue:)),
            cpuTemperature: cpuTemperature
        )
    }
}

struct SavedMark: Codable, Sendable, Equatable {
    let id: UUID
    let date: Date
    let label: String

    init(mark: SessionMark) {
        id = mark.id
        date = mark.date
        label = mark.label
    }

    var sessionMark: SessionMark {
        SessionMark(id: id, date: date, label: label)
    }
}

/// Snapshot một phiên: toàn bộ cửa sổ lịch sử hiện tại + mốc phiên, lưu một
/// file JSON. Đây là lát cắt đầu của M4b (không ghi liên tục theo thời gian).
struct SavedSession: Codable, Sendable, Equatable, Identifiable {
    static let currentSchemaVersion = 1

    let id: UUID
    var name: String
    let createdAt: Date
    let schemaVersion: Int
    let samples: [SavedSample]
    let marks: [SavedMark]

    static func snapshot(
        name: String,
        samples: [HistorySample],
        marks: [SessionMark],
        createdAt: Date = Date(),
        id: UUID = UUID()
    ) -> SavedSession {
        SavedSession(
            id: id,
            name: name,
            createdAt: createdAt,
            schemaVersion: currentSchemaVersion,
            samples: samples.map(SavedSample.init(sample:)),
            marks: marks.map(SavedMark.init(mark:))
        )
    }

    var historySamples: [HistorySample] {
        guard let first = samples.first else { return [] }
        let base = ContinuousClock().now
        return samples.map { saved in
            saved.historySample(instant: base + .seconds(saved.date.timeIntervalSince(first.date)))
        }
    }

    var sessionMarks: [SessionMark] {
        marks.map(\.sessionMark)
    }
}

/// Lưu/đọc/xoá snapshot phiên dạng một file JSON mỗi phiên trong
/// `SavedSessions` của Application Support. Giữ tối đa `maximumSessions`
/// phiên mới nhất (prune khi lưu).
struct SavedSessionStore: Sendable {
    static let maximumSessions = 50

    let directory: URL

    static var live: SavedSessionStore {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return SavedSessionStore(directory: support.appendingPathComponent("MacPulse/SavedSessions", isDirectory: true))
    }

    init(directory: URL) {
        self.directory = directory
    }

    func save(_ session: SavedSession) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(session)
        try data.write(to: url(for: session.id), options: [.atomic])
        prune(maximumSessions: Self.maximumSessions)
    }

    /// Phiên mới nhất trước; file hỏng/schema lạ bị bỏ qua thay vì chặn danh sách.
    func list() -> [SavedSession] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return []
        }
        let decoder = JSONDecoder()
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(SavedSession.self, from: Data(contentsOf: $0)) }
            .filter { $0.schemaVersion <= SavedSession.currentSchemaVersion }
            .sorted { $0.createdAt > $1.createdAt }
    }

    func delete(id: UUID) throws {
        let url = url(for: id)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    private func prune(maximumSessions: Int) {
        let sessions = list()
        guard sessions.count > maximumSessions else { return }
        for stale in sessions.dropFirst(maximumSessions) {
            try? delete(id: stale.id)
        }
    }

    private func url(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString).json")
    }
}
