import Foundation

/// Danh tính một instance ứng dụng đang chạy.
/// PID + thời điểm khởi chạy process (Mach ticks) giữ selection và scroll
/// không nhảy sang process khác nếu PID được tái sử dụng giữa hai lần quét.
struct AppInstanceID: Hashable, Sendable {
    let pid: Int32
    let startTimeTicks: UInt64?
    let bundleIdentifier: String?
}

/// Metadata AppKit của một ứng dụng GUI, đã chuyển thành value type
/// để chuyển từ MainActor sang engine actor.
struct RunningAppMetadata: Sendable, Equatable {
    let pid: Int32
    let bundleIdentifier: String?
    /// Đường dẫn bundle của app GUI, chỉ dùng transient khi resolve workload.
    /// Không được đưa vào snapshot, log hay lịch sử.
    let bundlePath: String?
    let displayName: String
    let executableName: String?
    let iconPNGData: Data?
}

/// Một dòng ứng dụng GUI trong Overview.
///
/// CPU và footprint là tổng của main process cùng helper/tiến trình con/runtime
/// đã được gán cho app; `id` vẫn giữ danh tính main process.
struct AppUsage: Sendable, Equatable, Identifiable {
    let id: AppInstanceID
    let pid: Int32
    let name: String
    let bundleIdentifier: String?
    let executableName: String?
    let iconPNGData: Data?
    let cpu: MetricReading<Double>
    let footprint: MetricReading<UInt64>

    func markingStale() -> AppUsage {
        AppUsage(
            id: id, pid: pid, name: name, bundleIdentifier: bundleIdentifier,
            executableName: executableName, iconPNGData: iconPNGData,
            cpu: cpu.markingStale(), footprint: footprint.markingStale()
        )
    }

    /// Dòng phụ dưới tên app. Không chứa đường dẫn đầy đủ.
    var secondaryLabel: String {
        if let bundleIdentifier, !bundleIdentifier.isEmpty {
            return bundleIdentifier
        }
        if let executableName, !executableName.isEmpty {
            return executableName
        }
        return "PID \(pid)"
    }
}
