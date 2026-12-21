import Darwin
import Foundation

struct ProcessUsageReader: Sendable {
    static let source = "libproc proc_pid_rusage · RUSAGE_INFO_V0"

    struct Sample: Sendable {
        let startTimeTicks: UInt64?
        let userTicks: UInt64
        let systemTicks: UInt64
        let footprintBytes: UInt64
        let capturedAt: Date
    }

    func read(pid: Int32) -> Result<Sample, MetricUnavailableReason> {
        var usage = rusage_info_v0()
        let result = withUnsafeMutablePointer(to: &usage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                proc_pid_rusage(pid, RUSAGE_INFO_V0, rebound)
            }
        }
        guard result == 0 else {
            switch errno {
            case ESRCH: return .failure(.processExited)
            case EPERM, EACCES: return .failure(.permissionDenied)
            default: return .failure(.readFailed)
            }
        }

        guard usage.ri_proc_exit_abstime == 0 else { return .failure(.processExited) }
        return .success(Sample(
            startTimeTicks: usage.ri_proc_start_abstime > 0 ? usage.ri_proc_start_abstime : nil,
            userTicks: usage.ri_user_time,
            systemTicks: usage.ri_system_time,
            footprintBytes: usage.ri_phys_footprint,
            capturedAt: Date()
        ))
    }

    /// Chỉ đọc thời điểm khởi chạy (Mach absolute ticks) để xác minh instance.
    static func startTimeTicks(pid: Int32) -> UInt64? {
        guard case .success(let sample) = ProcessUsageReader().read(pid: pid),
              let start = sample.startTimeTicks else { return nil }
        return start
    }
}
