import SwiftUI

/// Hàng thẻ metric theo Penpot: CPU busy và Memory pressure cạnh nhau.
/// Thiếu số liệu vẫn có trạng thái riêng; không điền số giả.
struct MetricCardsRow: View {
    let snapshot: OverviewSnapshot?
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        HStack(alignment: .top, spacing: mode.isWide ? 16 : 12) {
            CPUSummaryCard(snapshot: snapshot, mode: mode, palette: palette)
            MemorySummaryCard(snapshot: snapshot, mode: mode, palette: palette)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct CPUSummaryCard: View {
    let snapshot: OverviewSnapshot?
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    private var reading: MetricReading<Double>? {
        snapshot?.totalCPU
    }

    var body: some View {
        VStack(alignment: .leading, spacing: mode.isWide ? 5 : 4) {
            Text("CPU busy")
                .font(.macPulse(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)

            valueText

            Text(captionText)
                .font(.macPulse(size: 12, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .help(helpText)
        }
        .metricCard(palette: palette, minHeight: mode.isWide ? 105 : 92)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var valueText: some View {
        if let reading {
            switch reading.availability {
            case .available, .estimated:
                if let value = reading.value {
                    primaryValue(OverviewFormat.percent(value), color: palette.accent)
                } else {
                    stateValue("No data", color: palette.textSecondary)
                }
            case .stale(let reason):
                if let value = reading.value {
                    primaryValue(OverviewFormat.percent(value), color: palette.accent)
                    Text(reason.label)
                        .font(.macPulse(size: 11, weight: .medium))
                        .foregroundStyle(palette.warning)
                } else {
                    stateValue("No data", color: palette.textSecondary)
                }
            case .unavailable(let reason):
                stateValue(
                    reason.label,
                    color: reason == .warmingUp ? palette.textSecondary : palette.warning
                )
            }
        } else {
            stateValue("Starting", color: palette.textSecondary)
        }
    }

    private func primaryValue(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.macPulse(size: mode.isWide ? 29 : 30, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func stateValue(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.macPulse(size: mode.isWide ? 22 : 20, weight: .bold))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var helpText: String {
        guard let reading else { return "Waiting for the first sample." }
        return OverviewFormat.sampleDetails(reading)
    }

    private var captionText: String {
        guard let reading else { return "Waiting for first sample" }
        let cores = snapshot?.reference.logicalCoreCount ?? 0
        switch reading.availability {
        case .available, .estimated:
            if let busy = reading.value {
                let idle = max(0, min(100, 100 - busy))
                return "\(OverviewFormat.percent(idle)) idle · \(cores) logical cores"
            }
            return "\(cores) logical cores"
        case .stale(let reason):
            return reason.label
        case .unavailable(let reason):
            switch reason {
            case .warmingUp:
                return "Collecting CPU sample"
            case .readFailed, .invalidResponse:
                return "CPU counters unavailable"
            default:
                return "CPU data unavailable"
            }
        }
    }

    private var accessibilityText: String {
        guard let snapshot, let reading = snapshot.totalCPU else {
            return "CPU busy. Starting."
        }
        let valueText: String
        if let value = reading.value, reading.hasFreshValue {
            valueText = "CPU busy \(OverviewFormat.percent(value)), across \(snapshot.reference.logicalCoreCount) logical cores"
        } else if let reason = reading.unavailableReason {
            valueText = "CPU busy: \(reason.label)"
        } else {
            valueText = "CPU busy: no data"
        }
        return "\(valueText). Source \(reading.source)."
    }
}

struct MemorySummaryCard: View {
    let snapshot: OverviewSnapshot?
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        VStack(alignment: .leading, spacing: mode.isWide ? 5 : 4) {
            Text("Memory pressure")
                .font(.macPulse(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)

            Text(pressureText)
                .font(.macPulse(size: mode.isWide ? 29 : 30, weight: .bold))
                .foregroundStyle(pressureColor)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .help(pressureHelp)

            Text(captionText)
                .font(.macPulse(size: 12, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .help(swapHelp)
        }
        .metricCard(palette: palette, minHeight: mode.isWide ? 105 : 92)
        .accessibilityElement(children: .combine)
    }

    private var pressureText: String {
        guard let reading = snapshot?.system?.pressure else { return "Starting" }
        if let reason = reading.unavailableReason { return reason.label }
        return reading.value?.rawValue ?? "No data"
    }

    private var pressureColor: Color {
        guard let pressure = snapshot?.system?.pressure,
              pressure.hasFreshValue, let level = pressure.value else {
            return palette.textSecondary
        }
        switch level {
        case .normal: return palette.live
        case .warning: return palette.warning
        case .critical: return palette.critical
        }
    }

    private var captionText: String {
        guard let snapshot, let system = snapshot.system else {
            return "Waiting for first sample"
        }
        let memory = OverviewFormat.memoryCapacity(snapshot.reference.physicalMemoryBytes)
        let used: String
        if system.memoryUsed.hasFreshValue, let bytes = system.memoryUsed.value {
            used = "\(OverviewFormat.footprint(bytes)) of \(memory)"
        } else if let reason = system.memoryUsed.unavailableReason {
            used = reason.label
        } else {
            used = "RAM used —"
        }
        let swap: String
        let reading = system.swapUsed
        if reading.hasFreshValue, let bytes = reading.value {
            swap = "\(OverviewFormat.swap(bytes)) swap"
        } else if let reason = reading.unavailableReason {
            swap = reason.label
        } else {
            swap = "Swap —"
        }
        return "\(used) · \(swap)"
    }

    private var pressureHelp: String {
        guard let reading = snapshot?.system?.pressure else { return "Waiting for the first sample" }
        return OverviewFormat.sampleDetails(reading)
    }

    private var swapHelp: String {
        guard let system = snapshot?.system else { return "Waiting for the first sample" }
        return "Memory used · \(OverviewFormat.sampleDetails(system.memoryUsed)) · Swap · \(OverviewFormat.sampleDetails(system.swapUsed))"
    }
}

/// Chuỗi quạt cho dòng gọn (ultra-small) và nhãn truy cập.
enum FanSpeedText {
    static func value(index: Int, reading: MetricReading<Double>) -> String {
        if reading.hasFreshValue, let rpm = reading.value {
            return "Fan \(index) \(OverviewFormat.rpm(rpm))"
        }
        return "Fan \(index) Unavailable"
    }

    static func compactLine(fans: [MetricReading<Double>]) -> String {
        fans.enumerated().map { value(index: $0.offset, reading: $0.element) }
            .joined(separator: " · ")
    }

    static func accessibilityLabel(index: Int, reading: MetricReading<Double>) -> String {
        if reading.hasFreshValue, let rpm = reading.value {
            return "Fan \(index): \(OverviewFormat.rpm(rpm))"
        }
        let reason = reading.unavailableReason?.label ?? "Unavailable"
        return "Fan \(index): \(reason)"
    }
}

/// Chuỗi trạng thái nhiệt cho thẻ và dòng gọn. Đây là bậc trạng thái hệ điều
/// hành (`thermalState`), không phải nhiệt độ °C.
enum ThermalText {
    static func value(_ reading: MetricReading<ThermalLevel>) -> String {
        if reading.hasFreshValue, let level = reading.value {
            return "Thermal \(level.rawValue)"
        }
        return "Thermal Unavailable"
    }

    static func accessibilityLabel(_ reading: MetricReading<ThermalLevel>) -> String {
        if reading.hasFreshValue, let level = reading.value {
            return "Thermal state: \(level.rawValue)"
        }
        let reason = reading.unavailableReason?.label ?? "Unavailable"
        return "Thermal state: \(reason)"
    }

    /// Đoạn nhiệt CPU cho dòng gọn; `nil` khi không có mẫu tươi để UI ẩn phần này.
    static func cpuValue(_ reading: MetricReading<Double>?) -> String? {
        guard let reading, reading.hasFreshValue, let value = reading.value else { return nil }
        return "CPU \(OverviewFormat.celsius(value))"
    }

    static func cpuAccessibilityLabel(_ reading: MetricReading<Double>?) -> String? {
        guard let reading, reading.hasFreshValue, let value = reading.value else { return nil }
        return "CPU temperature: \(OverviewFormat.celsius(value))"
    }

    /// Dòng nhiệt riêng cho layout siêu nhỏ (trạng thái + CPU °C), rỗng khi
    /// không có đoạn nào để hiện.
    static func compactLine(
        thermal: MetricReading<ThermalLevel>?,
        cpuTemperature: MetricReading<Double>?
    ) -> String {
        var parts: [String] = []
        if let thermal {
            parts.append(value(thermal))
        }
        if let cpu = cpuValue(cpuTemperature) {
            parts.append(cpu)
        }
        return parts.joined(separator: " · ")
    }
}

/// Hàng tốc độ quạt dùng chung mọi layout khi máy có quạt đọc được, kèm thẻ
/// trạng thái nhiệt khi có mẫu. Hàng tự ẩn khi không có quạt và nhiệt không
/// đọc được.
/// `compact` là một dòng chữ gọn cho ultra-small; mặc định là thẻ cho từng quạt.
struct FanSpeedRow: View {
    let fans: [MetricReading<Double>]
    var thermal: MetricReading<ThermalLevel>?
    var cpuTemperature: MetricReading<Double>?
    let palette: OverviewPalette
    var compact = false

    private var showsContent: Bool {
        !fans.isEmpty || thermal?.hasFreshValue == true || cpuTemperature?.hasFreshValue == true
    }

    var body: some View {
        if showsContent {
            if compact {
                compactRow
            } else {
                cardsRow
            }
        }
    }

    /// Dòng riêng cho quạt và dòng riêng cho nhiệt/CPU ở layout siêu nhỏ,
    /// tránh cắt mất đoạn CPU °C khi nhồi chung một dòng 280pt.
    private var compactRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !fans.isEmpty {
                compactLineRow(icon: "fan.fill", text: FanSpeedText.compactLine(fans: fans))
            }
            let thermalLine = ThermalText.compactLine(thermal: thermal, cpuTemperature: cpuTemperature)
            if !thermalLine.isEmpty {
                compactLineRow(icon: "thermometer.medium", text: thermalLine)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func compactLineRow(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.macPulse(size: 10, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.macPulse(size: 10.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var accessibilityText: String {
        var parts = fans.enumerated()
            .map { FanSpeedText.accessibilityLabel(index: $0.offset, reading: $0.element) }
        if let thermal {
            parts.append(ThermalText.accessibilityLabel(thermal))
        }
        if let cpu = ThermalText.cpuAccessibilityLabel(cpuTemperature) {
            parts.append(cpu)
        }
        return parts.joined(separator: ". ")
    }

    private var cardsRow: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(fans.enumerated()), id: \.offset) { index, reading in
                fanCard(index: index, reading: reading)
            }
            if let thermal {
                thermalCard(reading: thermal, cpuTemperature: cpuTemperature)
            } else if let cpuTemperature, cpuTemperature.hasFreshValue {
                thermalCard(reading: .unavailable(.notCollected, unit: ThermalStateReader.unit, source: ThermalStateReader.source), cpuTemperature: cpuTemperature)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func thermalCard(
        reading: MetricReading<ThermalLevel>,
        cpuTemperature: MetricReading<Double>?
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Thermal")
                .font(.macPulse(size: 12, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            if reading.hasFreshValue, let level = reading.value {
                Text(level.rawValue)
                    .font(.macPulse(size: 20, weight: .bold))
                    .foregroundStyle(thermalColor(level))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            } else {
                Text("Unavailable")
                    .font(.macPulse(size: 16, weight: .bold))
                    .foregroundStyle(unavailableColor(reading))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(reading.unavailableReason?.shortLabel ?? "Unavailable")
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            if let cpu = ThermalText.cpuValue(cpuTemperature) {
                Text(cpu)
                    .font(.macPulse(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .metricCard(palette: palette, minHeight: 84)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            [ThermalText.accessibilityLabel(reading), ThermalText.cpuAccessibilityLabel(cpuTemperature)]
                .compactMap { $0 }
                .joined(separator: ". ")
        )
    }

    private func thermalColor(_ level: ThermalLevel) -> Color {
        switch level {
        case .nominal:
            return palette.textPrimary
        case .fair:
            return palette.caution
        case .serious:
            return palette.warning
        case .critical:
            return palette.critical
        }
    }

    @ViewBuilder
    private func fanCard(index: Int, reading: MetricReading<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Fan \(index)")
                .font(.macPulse(size: 12, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            if reading.hasFreshValue, let rpm = reading.value {
                Text(OverviewFormat.rpm(rpm))
                    .font(.macPulse(size: 20, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            } else {
                Text("Unavailable")
                    .font(.macPulse(size: 16, weight: .bold))
                    .foregroundStyle(unavailableColor(reading))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                Text(reading.unavailableReason?.shortLabel ?? "Unavailable")
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
        }
        .metricCard(palette: palette, minHeight: 84)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(FanSpeedText.accessibilityLabel(index: index, reading: reading))
    }

    private func unavailableColor<Value>(_ reading: MetricReading<Value>) -> Color {
        switch reading.availability {
        case .stale:
            return palette.warning
        case .unavailable(let reason):
            return reason == .notCollected ? palette.textSecondary : palette.warning
        default:
            return palette.textSecondary
        }
    }
}

private struct MetricCardModifier: ViewModifier {
    let palette: OverviewPalette
    let minHeight: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
    }
}

extension View {
    func metricCard(palette: OverviewPalette, minHeight: CGFloat) -> some View {
        modifier(MetricCardModifier(palette: palette, minHeight: minHeight))
    }
}
