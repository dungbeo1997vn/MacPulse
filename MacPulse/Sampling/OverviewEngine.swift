import Darwin
import Foundation

/// System queries have their own actor so a process scan cannot delay them.
actor SystemSampler {
    private var generation: UUID?
    private var cpu = HostCPUSampler()
    private let memory = SystemMemoryReader()
    private let fanReader = FanSpeedReader()
    private let thermalReader = ThermalStateReader()

    func sample(generation: UUID) throws -> SystemReadings {
        try Task.checkCancellation()
        if self.generation != generation {
            self.generation = generation
            cpu = HostCPUSampler()
        }
        let capturedAt = Date()
        return SystemReadings(
            sampledAt: capturedAt,
            totalCPU: cpu.next(at: capturedAt),
            pressure: memory.pressure(),
            memoryUsed: memory.usedBytes(),
            swapUsed: memory.swapUsed(),
            fans: fanReader.readings(at: capturedAt),
            thermal: thermalReader.reading(at: capturedAt),
            cpuTemperature: fanReader.cpuTemperature(at: capturedAt)
        )
    }
}

/// Đơn vị CPU dùng chung trong app: % theo một logical core.
enum OverviewEngine {
    static let cpuUnit = "% (100% = 1 logical core)"
}
