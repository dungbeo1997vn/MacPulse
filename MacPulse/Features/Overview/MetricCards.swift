import SwiftUI

/// Hàng thẻ metric: bản rộng và compact đều đặt CPU và Bộ nhớ cạnh nhau.
/// Bản compact đưa các metric phụ (logical cores, RAM, nguồn, giờ) xuống
/// một dòng riêng bên dưới hai thẻ.
struct MetricCardsRow: View {
    let snapshot: OverviewSnapshot?
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        VStack(alignment: .leading, spacing: mode == .compact ? 8 : 0) {
            HStack(alignment: .top, spacing: mode == .wide ? 16 : 12) {
                CPUSummaryCard(snapshot: snapshot, mode: mode, palette: palette)
                MemorySummaryCard(snapshot: snapshot, mode: mode, palette: palette)
            }
            if mode == .compact {
                CompactSecondaryMetrics(snapshot: snapshot, palette: palette)
            }
        }
        // Giữ thẻ ở chiều cao tối thiểu thay vì để Spacer kéo giãn theo chiều cao cửa sổ;
        // phần dọc còn lại dành cho bảng ứng dụng.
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
        VStack(alignment: .leading, spacing: mode == .wide ? 6 : 4) {
            CardHeader(icon: "cpu", title: "CPU toàn máy", palette: palette)
            valueText
            Text(captionText)
                .font(.system(size: mode == .wide ? 12.5 : 11.5, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
            if mode == .wide {
                Spacer(minLength: 6)
                CardFooter(source: sourceText, capturedAt: reading?.capturedAt, palette: palette)
            }
        }
        .metricCard(palette: palette, minHeight: mode == .wide ? 164 : 122)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var valueText: some View {
        if let reading {
            switch reading.availability {
            case .available, .estimated:
                if let value = reading.value {
                    primaryValue(OverviewFormat.percent(value))
                } else {
                    stateValue("Chưa có dữ liệu", color: palette.textSecondary)
                }
            case .stale(let reason):
                if let value = reading.value {
                    VStack(alignment: .leading, spacing: 2) {
                        primaryValue(OverviewFormat.percent(value))
                        Text(reason.label)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.warning)
                    }
                } else {
                    stateValue("Chưa có dữ liệu", color: palette.textSecondary)
                }
            case .unavailable(let reason):
                stateValue(
                    reason.label,
                    color: reason == .warmingUp ? palette.textSecondary : palette.warning
                )
            }
        } else {
            stateValue("Đang khởi động", color: palette.textSecondary)
        }
    }

    private func primaryValue(_ text: String) -> some View {
        Text(text)
            .font(.system(size: mode == .wide ? 38 : 29, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(palette.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func stateValue(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: mode == .wide ? 26 : 19, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var sourceText: String {
        reading?.source ?? HostCPUSampler.source
    }

    private var captionText: String {
        guard let reading else { return "Đang chờ mẫu đầu tiên." }
        let cores = snapshot?.reference.logicalCoreCount ?? 0
        switch reading.availability {
        case .available, .estimated:
            return "Toàn máy · \(cores) logical cores"
        case .stale(let reason):
            return reason.label
        case .unavailable(let reason):
            switch reason {
            case .warmingUp:
                return mode == .wide ? "Cần thêm một mẫu Mach để tính %." : "Cần thêm một mẫu"
            case .readFailed, .invalidResponse:
                return mode == .wide ? "Không đọc được bộ đếm CPU." : "Không đọc được"
            default:
                return "Chưa có số liệu CPU."
            }
        }
    }

    private var accessibilityText: String {
        guard let snapshot, let reading = snapshot.totalCPU else {
            return "CPU toàn máy. Đang khởi động."
        }
        let valueText: String
        if let value = reading.value, reading.hasFreshValue {
            valueText = "CPU toàn máy \(OverviewFormat.percent(value)), trên toàn bộ \(snapshot.reference.logicalCoreCount) logical cores"
        } else if let reason = reading.unavailableReason {
            valueText = "CPU toàn máy: \(reason.label)"
        } else {
            valueText = "CPU toàn máy: chưa có dữ liệu"
        }
        return "\(valueText). Nguồn \(reading.source)."
    }
}

struct MemorySummaryCard: View {
    let snapshot: OverviewSnapshot?
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        VStack(alignment: .leading, spacing: mode == .wide ? 6 : 4) {
            CardHeader(icon: "memorychip", title: "Bộ nhớ", trailingText: memoryReference, palette: palette)
            Text("Áp lực: \(pressureText)")
                .font(.system(size: mode == .wide ? 22 : 16, weight: .semibold, design: .rounded))
                .foregroundStyle(pressureColor)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
                .help(metricHelp(snapshot?.system?.pressure))
            Text("Swap đã dùng: \(swapText)")
                .font(.system(size: mode == .wide ? 12.5 : 11.5, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .help(metricHelp(snapshot?.system?.swapUsed))
            if mode == .wide {
                Spacer(minLength: 6)
                if let pressure = snapshot?.system?.pressure {
                    CardFooter(source: "Áp lực · sysctl", capturedAt: pressure.capturedAt, palette: palette)
                }
            }
        }
        .metricCard(palette: palette, minHeight: mode == .wide ? 164 : 122)
        .accessibilityElement(children: .combine)
    }

    private var pressureText: String {
        guard let reading = snapshot?.system?.pressure else { return "Đang chờ" }
        if let reason = reading.unavailableReason { return reason.label }
        return reading.value?.rawValue ?? "Chưa có dữ liệu"
    }

    private var pressureColor: Color {
        guard let pressure = snapshot?.system?.pressure,
              pressure.hasFreshValue, let level = pressure.value else { return palette.textSecondary }
        return level == .normal ? palette.textPrimary : palette.warning
    }

    private var swapText: String {
        guard let reading = snapshot?.system?.swapUsed else { return "Đang chờ" }
        if let reason = reading.unavailableReason { return reason.label }
        return reading.value.map(OverviewFormat.footprint) ?? "Chưa có dữ liệu"
    }

    private func metricHelp<Value>(_ reading: MetricReading<Value>?) -> String {
        guard let reading else { return "Đang chờ mẫu đầu tiên" }
        return OverviewFormat.sampleDetails(reading)
    }

    private var memoryReference: String {
        guard let snapshot else { return "" }
        return "RAM vật lý \(OverviewFormat.memoryCapacity(snapshot.reference.physicalMemoryBytes))"
    }
}

/// Metric phụ của bản compact, nằm trên một dòng riêng dưới hai thẻ.
struct CompactSecondaryMetrics: View {
    let snapshot: OverviewSnapshot?
    let palette: OverviewPalette

    var body: some View {
        Text(secondaryText)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(palette.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(secondaryText)
    }

    private var secondaryText: String {
        guard let snapshot, let system = snapshot.system else {
            return "Đang chờ mẫu đầu tiên"
        }
        let cores = "\(snapshot.reference.logicalCoreCount) logical cores"
        let memory = "\(OverviewFormat.memoryCapacity(snapshot.reference.physicalMemoryBytes)) RAM"
        let updatedAt = "cập nhật \(OverviewFormat.time(system.sampledAt))"
        return [cores, memory, system.totalCPU.source, updatedAt].joined(separator: " · ")
    }
}

struct CardHeader: View {
    let icon: String
    let title: String
    var trailingText: String? = nil
    let palette: OverviewPalette

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(palette.accentSoft)
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.accent)
            }
            .frame(width: 24, height: 24)
            .accessibilityHidden(true)

            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 6)

            if let trailingText, !trailingText.isEmpty {
                Text(trailingText)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
    }
}

struct CardFooter: View {
    let source: String
    let capturedAt: Date?
    let palette: OverviewPalette

    var body: some View {
        HStack(spacing: 6) {
            Text(source)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if let capturedAt {
                Text("lúc \(OverviewFormat.time(capturedAt))")
                    .lineLimit(1)
            }
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(palette.textTertiary)
    }
}

private struct MetricCardModifier: ViewModifier {
    let palette: OverviewPalette
    let minHeight: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: 1)
            )
    }
}

extension View {
    func metricCard(palette: OverviewPalette, minHeight: CGFloat) -> some View {
        modifier(MetricCardModifier(palette: palette, minHeight: minHeight))
    }
}
