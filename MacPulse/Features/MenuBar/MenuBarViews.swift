import AppKit
import Sparkle
import SwiftUI

/// Chuỗi ngắn cho menu bar, suy từ cùng `OverviewSnapshot` với cửa sổ chính.
enum MenuBarText {
    private static let formatLocale = Locale(identifier: "en_US_POSIX")
    private static let gib: Double = 1_073_741_824

    /// CPU busy toàn máy; chưa có mẫu tươi thì `--%` (không điền 0 khi warming-up).
    static func cpu(_ reading: MetricReading<Double>?) -> String {
        guard let reading, reading.hasFreshValue, let value = reading.value else { return "--%" }
        return OverviewFormat.percent(value)
    }

    /// RAM đã dùng trên tổng RAM vật lý, ví dụ `18.2/32 GiB`.
    static func ram(used: MetricReading<UInt64>?, totalBytes: UInt64) -> String {
        guard let used, used.hasFreshValue, let usedBytes = used.value, totalBytes > 0 else { return "--" }
        if usedBytes >= UInt64(gib) {
            return "\(gibText(usedBytes))/\(gibText(totalBytes)) GiB"
        }
        return "\(OverviewFormat.footprint(usedBytes))/\(OverviewFormat.memoryCapacity(totalBytes))"
    }

    /// Phần trăm RAM đã dùng trên tổng, ví dụ `57%`; thiếu số liệu thì `—`.
    static func usedPercent(used: MetricReading<UInt64>?, totalBytes: UInt64) -> String {
        guard let usedBytes = used?.value, totalBytes > 0 else { return "—" }
        return OverviewFormat.percent(100.0 * Double(usedBytes) / Double(totalBytes))
    }

    /// Mức memory pressure của hệ thống; thiếu số liệu hiện lý do ngắn.
    static func pressure(_ reading: MetricReading<MemoryPressure>?) -> String {
        guard let reading else { return "No data" }
        if let reason = reading.unavailableReason { return reason.shortLabel }
        return reading.value?.rawValue ?? "No data"
    }

    /// Mẫu RAM dài nhất theo tổng RAM của máy, để đo ô cố định cho RAM.
    static func ramSlotSample(totalBytes: UInt64) -> String {
        guard totalBytes >= UInt64(gib) else { return "1023/1024 MiB" }
        let total = gibText(totalBytes)
        let usedWorst = String(repeating: "9", count: total.count) + ".9"
        return "\(usedWorst)/\(total) GiB"
    }

    /// Rộng đủ cho một mẫu chữ ở đúng cỡ chữ hiển thị (13pt hệ thống):
    /// đo bằng font hệ thống như `Text` dùng, không đo bằng font số đơn
    /// cách rồi áp sang font khác khiến ô bị thiếu rộng và cắt chữ.
    static func slotWidth(_ sample: String) -> CGFloat {
        textWidth(sample) + 6
    }

    /// Độ rộng thật của một mẫu chữ ở 13pt hệ thống, không cộng dư địa.
    static func textWidth(_ sample: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 13, weight: .regular)
        return ceil((sample as NSString).size(withAttributes: [.font: font]).width)
    }

    /// Bề rộng toàn bộ nhãn border chỉ phụ thuộc tổng RAM của máy, không
    /// phụ thuộc độ dài số hiện tại — đây là khung cố định trên menu bar.
    static func labelWidth(totalBytes: UInt64) -> CGFloat {
        // padding hai bên (6+6) + các khoảng cách (4×3) + biểu tượng (16).
        textWidth("100%") + textWidth("·") + textWidth(ramSlotSample(totalBytes: totalBytes))
            + 12 + 12 + 16 + 2
    }

    private static func gibText(_ bytes: UInt64) -> String {
        let text = (Double(bytes) / gib)
            .formatted(.number.precision(.fractionLength(1)).locale(formatLocale))
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }
}

/// Nhãn hệ thống với một biểu tượng pressure và hai số đọc nhanh.
struct MenuBarLabel: View {
    let model: OverviewModel

    var body: some View {
        let snapshot = model.snapshot
        let system = snapshot?.system
        let cpu = MenuBarText.cpu(system?.totalCPU)
        let ram = MenuBarText.ram(
            used: system?.memoryUsed,
            totalBytes: snapshot?.reference.physicalMemoryBytes ?? 0
        )
        let pressure = MenuBarText.pressure(system?.pressure)

        let totalBytes = snapshot?.reference.physicalMemoryBytes ?? 0

        // Vẽ toàn bộ nhãn vào một NSImage kích thước cố định rồi đưa vào
        // menu bar dưới dạng một Image duy nhất: nhãn MenuBarExtra chỉ
        // render tin cậy ảnh/chuỗi đơn giản — nhiều Text con bị gộp mất
        // phần, biểu tượng inline trong Text bị bỏ trống.
        Image(nsImage: Self.labelImage(
            cpu: cpu,
            ram: ram,
            totalBytes: totalBytes,
            symbolName: pressureSymbol
        ))
        .accessibilityLabel("MacPulse. CPU \(cpu). RAM \(ram). Memory pressure: \(pressure).")
        .help("CPU \(cpu) · RAM \(ram) · Memory pressure: \(pressure)")
    }

    /// Ảnh nhãn cố định bề rộng theo `MenuBarText.labelWidth`: CPU căn
    /// phải trong ô mẫu `100%`, rồi `·`, biểu tượng pressure, RAM căn
    /// phải trong ô mẫu dài nhất, tất cả trong border bo góc.
    static func labelImage(
        cpu: String,
        ram: String,
        totalBytes: UInt64,
        symbolName: String
    ) -> NSImage {
        let width = MenuBarText.labelWidth(totalBytes: totalBytes)
        let height: CGFloat = 22
        let font = NSFont.systemFont(ofSize: 13, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black
        ]
        // Baseline hạ 2.5pt so với công thức capHeight: đo bitmap thật cho
        // thấy tâm hàng chữ cao hơn tâm khung 2.5pt, biểu tượng thấp hơn
        // 0.5pt — hiệu chỉnh cả hai về cùng trục giữa khung.
        let baselineY = (height - font.capHeight) / 2 - 2.5
        let cpuSlotWidth = MenuBarText.textWidth("100%")
        let ramSlotWidth = MenuBarText.textWidth(MenuBarText.ramSlotSample(totalBytes: totalBytes))
        let dotWidth = MenuBarText.textWidth("·")

        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        // Border bo góc quanh toàn bộ nhãn.
        let border = NSBezierPath(
            roundedRect: NSRect(x: 0.5, y: 0.5, width: width - 1, height: height - 1),
            xRadius: 6,
            yRadius: 6
        )
        NSColor.black.withAlphaComponent(0.45).setStroke()
        border.lineWidth = 1
        border.stroke()

        var x: CGFloat = 7 // biên trái (border 1 + padding 6)
        drawRightAligned(cpu, slotWidth: cpuSlotWidth, atX: &x, y: baselineY, attributes: attributes)
        x += 4
        drawRightAligned("·", slotWidth: dotWidth, atX: &x, y: baselineY, attributes: attributes)
        x += 4
        let iconWidth: CGFloat
        if let symbol = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) {
            // Giữ tỉ lệ thật theo chiều cao 13 (không ép ô vuông gây méo
            // và lệch tâm), nhích lên 0.5pt theo số đo từng biểu tượng.
            let scale = 13 / symbol.size.height
            iconWidth = symbol.size.width * scale
            symbol.draw(
                in: NSRect(x: x, y: (height - 13) / 2 + 0.5, width: iconWidth, height: 13),
                from: .zero,
                operation: .sourceOver,
                fraction: 1
            )
        } else {
            iconWidth = 16
        }
        x += iconWidth + 4
        drawRightAligned(ram, slotWidth: ramSlotWidth, atX: &x, y: baselineY, attributes: attributes)
        image.unlockFocus()

        image.isTemplate = true
        return image
    }

    private static func drawRightAligned(
        _ string: String,
        slotWidth: CGFloat,
        atX x: inout CGFloat,
        y: CGFloat,
        attributes: [NSAttributedString.Key: Any]
    ) {
        let stringWidth = ceil((string as NSString).size(withAttributes: attributes).width)
        // Slot rộng hơn chữ thật (mẫu dài nhất): chữ neo bên phải ô.
        (string as NSString).draw(
            at: NSPoint(x: x + max(0, slotWidth - stringWidth), y: y),
            withAttributes: attributes
        )
        x += slotWidth
    }

    private var pressureSymbol: String {
        guard let reading = model.snapshot?.system?.pressure,
              reading.hasFreshValue, let level = reading.value else {
            return "questionmark.circle"
        }
        switch level {
        case .normal: return "checkmark.circle"
        case .warning: return "exclamationmark.triangle"
        case .critical: return "exclamationmark.octagon"
        }
    }
}

/// Popover khi bấm vào mục menu bar: chi tiết hệ thống + mở cửa sổ chính/thoát.
struct MenuBarContent: View {
    let model: OverviewModel
    let updaterController: SPUStandardUpdaterController
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            Divider()
            rows
            Divider()
            checkForUpdatesButton
            actions
        }
        .padding(14)
        .frame(width: 300)
        .background(palette.canvas)
        .accessibilityElement(children: .contain)
    }

    private var palette: OverviewPalette { OverviewPalette(scheme: colorScheme) }
    private var system: SystemReadings? { model.snapshot?.system }

    private var header: some View {
        Text("MacPulse")
            .font(.macPulse(size: 15, weight: .semibold))
            .foregroundStyle(palette.textPrimary)
    }

    @ViewBuilder
    private var rows: some View {
        row(title: "CPU busy", value: cpuValue, caption: cpuCaption)
        row(title: "RAM used", value: ramValue, caption: ramCaption)
        row(
            title: "Memory pressure", value: MenuBarText.pressure(system?.pressure),
            caption: nil, valueColor: pressureColor
        )
        row(title: "Swap used", value: swapValue, caption: nil)
        if let sampledAt = system?.sampledAt {
            row(
                title: "Last sample",
                value: OverviewFormat.time(sampledAt),
                caption: nil
            )
        }
    }

    private func row(title: String, value: String, caption: String?, valueColor: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.macPulse(size: 12, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                Spacer(minLength: 12)
                Text(value)
                    .font(.macPulse(size: 12, weight: .medium))
                    .foregroundStyle(valueColor ?? palette.textPrimary)
                    .monospacedDigit()
            }
            if let caption {
                Text(caption)
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textTertiary)
                    .lineLimit(1)
            }
        }
    }

    private var checkForUpdatesButton: some View {
        Button("Check for Updates…") {
            updaterController.checkForUpdates(nil)
        }
        .font(.macPulse(size: 12, weight: .medium))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actions: some View {
        HStack {
            Button("Open MacPulse") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            Spacer(minLength: 12)
            Button("Quit MacPulse") {
                NSApp.terminate(nil)
            }
        }
        .font(.macPulse(size: 12, weight: .medium))
    }

    private var cpuValue: String {
        guard let reading = system?.totalCPU else { return "Starting" }
        if let value = reading.value { return OverviewFormat.percent(value) }
        return reading.unavailableReason?.label ?? "No data"
    }

    private var cpuCaption: String? {
        guard let reading = system?.totalCPU else { return "Waiting for first sample" }
        let cores = model.snapshot?.reference.logicalCoreCount ?? 0
        switch reading.availability {
        case .available, .estimated:
            guard let value = reading.value else { return nil }
            let idle = max(0, min(100, 100 - value))
            return "\(OverviewFormat.percent(idle)) idle · \(cores) logical cores"
        case .stale(let reason):
            return reason.label
        case .unavailable(let reason):
            return reason == .warmingUp ? "Collecting CPU sample" : reason.label
        }
    }

    private var ramValue: String {
        guard let snapshot = model.snapshot, let system else { return "Starting" }
        let total = OverviewFormat.memoryCapacity(snapshot.reference.physicalMemoryBytes)
        if let used = system.memoryUsed.value {
            let percent = MenuBarText.usedPercent(
                used: system.memoryUsed,
                totalBytes: snapshot.reference.physicalMemoryBytes
            )
            return "\(OverviewFormat.footprint(used)) of \(total) (\(percent))"
        }
        return system.memoryUsed.unavailableReason?.label ?? "No data"
    }

    private var ramCaption: String? {
        guard let reading = system?.memoryUsed else { return nil }
        switch reading.availability {
        case .stale(let reason): return reason.label
        default: return nil
        }
    }

    private var swapValue: String {
        guard let reading = system?.swapUsed else { return "Starting" }
        if reading.hasFreshValue, let value = reading.value { return OverviewFormat.swap(value) }
        return reading.unavailableReason?.label ?? "No data"
    }

    private var pressureColor: Color {
        guard let reading = system?.pressure,
              reading.hasFreshValue, let level = reading.value else {
            return palette.textTertiary
        }
        switch level {
        case .normal: return palette.live
        case .warning: return palette.warning
        case .critical: return palette.critical
        }
    }
}
