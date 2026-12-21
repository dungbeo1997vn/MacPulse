import AppKit
import Foundation

/// Lấy danh sách ứng dụng GUI đang chạy và metadata hiển thị từ AppKit.
///
/// Chỉ dùng API công khai của `NSWorkspace`/`NSRunningApplication`:
/// tên hiển thị, bundle identifier, tên executable (chỉ lastPathComponent),
/// icon. Không đọc argv, environment, file trong bundle hay dữ liệu mạng.
/// Icon được render một lần thành PNG (value type) và cache theo bundle ID;
/// cache của app đã thoát được xóa ở lượt quét kế tiếp.
@MainActor
final class RunningApplicationCatalog {
    // Hàng hiển thị 26–32px; render 48px là đủ nét ở retina và giảm một nửa cache/decode.
    private static let iconPixelSize = 48

    private var iconCache: [String: Data] = [:]

    func currentApps() -> [(application: NSRunningApplication, metadata: RunningAppMetadata)] {
        let running = NSWorkspace.shared.runningApplications.filter { app in
            app.activationPolicy == .regular && !app.isTerminated
        }

        var liveBundleKeys = Set<String>()
        defer {
            // Vô hiệu hóa icon của app không còn chạy.
            iconCache = iconCache.filter { liveBundleKeys.contains($0.key) }
        }

        var entries: [(application: NSRunningApplication, metadata: RunningAppMetadata)] = []
        entries.reserveCapacity(running.count)

        for app in running {
            let pid = app.processIdentifier
            guard pid > 0 else { continue }

            let bundleIdentifier = Self.nonEmpty(app.bundleIdentifier)
            let rawBundlePath = app.bundleURL?.path
            let bundlePath: String?
            if let rawBundlePath {
                bundlePath = rawBundlePath.count > 1 && rawBundlePath.hasSuffix("/")
                    ? String(rawBundlePath.dropLast())
                    : rawBundlePath
            } else {
                bundlePath = nil
            }
            let localizedName = Self.nonEmpty(
                app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            let executableName = Self.nonEmpty(app.executableURL?.lastPathComponent)

            // Tên: localizedName → tên executable → bundle ID → nhãn chung.
            let displayName = localizedName
                ?? executableName
                ?? bundleIdentifier
                ?? "Untitled app"

            let iconData: Data?
            if let bundleIdentifier {
                let key = "bundle:\(bundleIdentifier)"
                liveBundleKeys.insert(key)
                if let cached = iconCache[key] {
                    iconData = cached
                } else if let rendered = app.icon.flatMap({ Self.renderPNG(from: $0, pixelSize: Self.iconPixelSize) }) {
                    iconCache[key] = rendered
                    iconData = rendered
                } else {
                    iconData = nil
                }
            } else if let icon = app.icon {
                // App không có bundle ID: không cache theo PID để tránh gắn nhầm icon
                // nếu PID được tái sử dụng giữa hai lượt.
                iconData = Self.renderPNG(from: icon, pixelSize: Self.iconPixelSize)
            } else {
                iconData = nil
            }

            entries.append((
                application: app,
                metadata: RunningAppMetadata(
                    pid: pid,
                    bundleIdentifier: bundleIdentifier,
                    bundlePath: bundlePath,
                    displayName: displayName,
                    executableName: executableName,
                    iconPNGData: iconData
                )
            ))
        }

        return entries
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }

    /// Render `NSImage` của app thành PNG nhỏ để domain/engine chỉ giữ value type.
    private static func renderPNG(from image: NSImage, pixelSize: Int) -> Data? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSize,
            pixelsHigh: pixelSize,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }
        rep.size = NSSize(width: pixelSize, height: pixelSize)

        guard let context = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        let rect = NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize)
        image.draw(
            in: rect,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: false,
            hints: nil
        )
        context.flushGraphics()

        return rep.representation(using: .png, properties: [:])
    }
}
