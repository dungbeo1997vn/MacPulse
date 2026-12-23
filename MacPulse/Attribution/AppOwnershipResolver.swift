import Darwin
import Foundation

/// Kết quả gán tiến trình cho app GUI sở hữu.
struct AppOwnershipResolution: Sendable, Equatable {
    /// Identity tiến trình → PID main process của app GUI sở hữu.
    let ownerPIDByIdentity: [ProcessIdentity: Int32]
    /// Identity main process đã xác minh khớp metadata cho từng PID app.
    let mainIdentityByAppPID: [Int32: ProcessIdentity]
}

/// Gom main process, helper, tiến trình con và runtime về đúng app GUI.
/// Thuần, không I/O; mỗi tiến trình có tối đa một chủ sở hữu. Bằng chứng
/// được ưu tiên từ cụ thể nhất:
/// 1. Main process của app trong catalog AppKit.
/// 2. Executable nằm trong bundle của app đang chạy (bundle lồng nhau chọn path dài nhất).
/// 3. Tiến trình CoreSimulator/runtime khi app Simulator đang chạy.
/// 4. Tổ tiên hợp lệ thuộc app; dừng ở shell để không gom tiến trình người dùng
///    chạy trong Terminal.
enum AppOwnershipResolver {
    static func resolve(
        observations: [ProcessObservation],
        apps: [RunningAppMetadata],
        currentUserID: uid_t
    ) -> AppOwnershipResolution {
        var observationsByPID: [Int32: ProcessObservation] = [:]
        for observation in observations where observation.pid > 0 && !observation.isZombie {
            if observationsByPID[observation.pid] == nil {
                observationsByPID[observation.pid] = observation
            }
        }

        var appsByPID: [Int32: RunningAppMetadata] = [:]
        for app in apps where app.pid > 0 {
            if appsByPID[app.pid] == nil {
                appsByPID[app.pid] = app
            }
        }

        var mainIdentityByAppPID: [Int32: ProcessIdentity] = [:]
        for (pid, app) in appsByPID {
            guard let observation = observationsByPID[pid],
                  matches(app: app, observation: observation) else { continue }
            mainIdentityByAppPID[pid] = observation.identity
        }

        // Path dài hơn thắng để helper của app lồng trong app khác (ví dụ
        // DeviceHub nằm trong Xcode.app) không bị cộng nhầm vào app ngoài.
        let bundleOwners: [(pid: Int32, path: String)] = appsByPID.values.compactMap { app in
            guard mainIdentityByAppPID[app.pid] != nil,
                  let bundlePath = app.bundlePath else { return nil }
            let path = normalizedBundlePath(bundlePath)
            guard !path.isEmpty else { return nil }
            return (app.pid, path)
        }.sorted { left, right in
            if left.path.count != right.path.count { return left.path.count > right.path.count }
            return left.pid < right.pid
        }

        let simulatorPID = appsByPID.values.filter { app in
            guard mainIdentityByAppPID[app.pid] != nil else { return false }
            return app.bundleIdentifier == "com.apple.iphonesimulator"
                || app.executableName == "Simulator"
        }.map(\.pid).min()

        func bundleOwner(for path: String?) -> Int32? {
            guard let path, !path.isEmpty else { return nil }
            for candidate in bundleOwners {
                if path == candidate.path || path.hasPrefix(candidate.path + "/") {
                    return candidate.pid
                }
            }
            return nil
        }

        var resolved: [ProcessIdentity: Int32] = [:]
        var failed = Set<ProcessIdentity>()
        var visiting = Set<ProcessIdentity>()

        func resolve(_ observation: ProcessObservation) -> Int32? {
            let identity = observation.identity
            if let owner = resolved[identity] { return owner }
            if failed.contains(identity) { return nil }
            guard observation.uid == currentUserID, !observation.isZombie else {
                failed.insert(identity)
                return nil
            }

            if let app = appsByPID[observation.pid], matches(app: app, observation: observation) {
                resolved[identity] = app.pid
                return app.pid
            }
            if let owner = bundleOwner(for: observation.executablePath) {
                resolved[identity] = owner
                return owner
            }
            if let simulatorPID,
               isSimulatorRuntime(observation, path: observation.executablePath) {
                resolved[identity] = simulatorPID
                return simulatorPID
            }
            if isShell(observation) {
                failed.insert(identity)
                return nil
            }
            guard visiting.insert(identity).inserted else {
                failed.insert(identity)
                return nil
            }
            defer { visiting.remove(identity) }

            guard let parent = WorkloadAttributor.validParent(
                of: observation,
                byPID: observationsByPID
            ) else {
                failed.insert(identity)
                return nil
            }
            if let owner = resolve(parent) {
                resolved[identity] = owner
                return owner
            }
            failed.insert(identity)
            return nil
        }

        for observation in observations
        where observation.pid > 0 && !observation.isZombie && observation.uid == currentUserID {
            _ = resolve(observation)
        }

        return AppOwnershipResolution(
            ownerPIDByIdentity: resolved,
            mainIdentityByAppPID: mainIdentityByAppPID
        )
    }

    /// Cùng quy tắc với bước enrich của WorkloadEngine: PID phải khớp và tên
    /// executable phải khớp nếu cả hai phía có, tránh gán nhầm sau PID reuse.
    static func matches(app: RunningAppMetadata, observation: ProcessObservation) -> Bool {
        guard observation.pid == app.pid, !observation.isZombie else { return false }
        if let appExecutable = app.executableName,
           let scannedExecutable = observation.executableName,
           appExecutable != scannedExecutable {
            return false
        }
        return true
    }

    private static func normalizedBundlePath(_ path: String) -> String {
        guard path.count > 1, path.hasSuffix("/") else { return path }
        return String(path.dropLast())
    }

    private static func isShell(_ observation: ProcessObservation) -> Bool {
        WorkloadAttributor.shellNames.contains(
            WorkloadAttributor.normalizedExecutable(observation)
        )
    }

    private static func isSimulatorRuntime(
        _ observation: ProcessObservation,
        path: String?
    ) -> Bool {
        let path = path ?? ""
        if path.contains("/Simulator.app/Contents/")
            || path.contains("/CoreSimulator.framework/")
            || path.contains("/CoreSimulator/")
            || path.contains(".simruntime/")
            || path.contains("SimulatorRuntime") {
            return true
        }
        let executable = WorkloadAttributor.normalizedExecutable(observation)
        return WorkloadAttributor.simulatorExecutableNames.contains(executable)
    }
}
