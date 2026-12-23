import AppKit
import SwiftUI

/// Màn chính: chọn layout theo bề rộng thực của cửa sổ theo các board Penpot
/// (wide 1240, compact 680, small 380, ultra-small 280) và chuyển giữa
/// Overview / Workloads bằng sidebar hoặc điều hướng ngang.
struct OverviewView: View {
    let model: OverviewModel
    @Environment(\.colorScheme) private var colorScheme

    private var palette: OverviewPalette {
        OverviewPalette(scheme: colorScheme)
    }

    var body: some View {
        GeometryReader { proxy in
            let mode = OverviewLayoutMode(width: proxy.size.width)
            let palette = self.palette

            HStack(spacing: 0) {
                if mode.isWide {
                    SidebarView(model: model, palette: palette)
                        .frame(width: mode.sidebarWidth)
                    Rectangle()
                        .fill(palette.border)
                        .frame(width: 1)
                }
                VStack(spacing: 0) {
                    if mode.isCompact {
                        CompactHeaderView(model: model, palette: palette)
                        Rectangle()
                            .fill(palette.border)
                            .frame(height: 1)
                    }
                    switch mode {
                    case .wide, .compact:
                        switch model.section {
                        case .overview:
                            OverviewContentView(model: model, mode: mode, palette: palette)
                        case .workloads:
                            WorkloadsContentView(model: model, mode: mode, palette: palette)
                        case .alerts:
                            AlertsContentView(model: model, mode: mode, palette: palette)
                        case .settings:
                            SettingsContentView(model: model, mode: mode, palette: palette)
                        }
                    case .small:
                        SmallOverviewView(model: model, palette: palette, openFullView: openFullView)
                    case .ultraSmall:
                        UltraSmallOverviewView(model: model, palette: palette, openFullView: openFullView)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .background(palette.canvas)
        }
        .background(palette.canvas)
    }

    /// Nút `Open full view →` ở small/ultra-small mở rộng về compact 680 × 704.
    private func openFullView() {
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow else { return }
        window.setContentSize(
            NSSize(
                width: OverviewLayoutMode.defaultWindowWidth,
                height: OverviewLayoutMode.defaultWindowHeight
            )
        )
        window.center()
    }
}

/// Trạng thái của lần lấy mẫu gần nhất, dùng cho pill ở header và sidebar.
enum OverviewStatus {
    case starting
    case warmingUp
    case live
    case partial

    init(snapshot: OverviewSnapshot?) {
        guard let system = snapshot?.system else {
            self = .starting
            return
        }
        switch system.totalCPU.availability {
        case .available, .estimated:
            self = system.pressure.hasFreshValue && system.memoryUsed.hasFreshValue && system.swapUsed.hasFreshValue ? .live : .partial
        case .unavailable(let reason):
            self = reason == .warmingUp ? .warmingUp : .partial
        case .stale:
            self = .partial
        }
    }

    var label: String {
        switch self {
        case .starting:
            return "Starting"
        case .warmingUp:
            return "Warming up"
        case .live:
            return "Live"
        case .partial:
            return "Partial data"
        }
    }
}

struct StatusPill: View {
    let snapshot: OverviewSnapshot?
    let palette: OverviewPalette

    @ViewBuilder
    var body: some View {
        let status = OverviewStatus(snapshot: snapshot)
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor(for: status))
                .frame(width: 6, height: 6)
            Text(status.label)
                .font(.macPulse(size: 11, weight: .medium))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
            if let sampledAt = snapshot?.system?.sampledAt {
                Text("·")
                    .font(.macPulse(size: 11, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
                Text(OverviewFormat.time(sampledAt))
                    .font(.macPulse(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(palette.card))
        .overlay(Capsule(style: .continuous).strokeBorder(palette.border, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText(status: status))
    }

    private func dotColor(for status: OverviewStatus) -> Color {
        switch status {
        case .live:
            return palette.live
        case .warmingUp, .partial:
            return palette.warning
        case .starting:
            return palette.textTertiary
        }
    }

    private func accessibilityText(status: OverviewStatus) -> String {
        if let sampledAt = snapshot?.system?.sampledAt {
            return "\(status.label), updated at \(OverviewFormat.time(sampledAt))"
        }
        return status.label
    }
}

/// Dấu hiệu ứng dụng ở sidebar.
struct AppMark: View {
    let palette: OverviewPalette
    var size: CGFloat = 30

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.accent, palette.accent.opacity(0.62)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: "waveform.path.ecg")
                .font(.macPulse(size: size * 0.48, weight: .bold))
                .foregroundStyle(palette.markForeground)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Sidebar dọc của bản rộng (210 px, nền #151A25). Chỉ có các mục đã dựng.
struct SidebarView: View {
    let model: OverviewModel
    let palette: OverviewPalette

    private var snapshot: OverviewSnapshot? { model.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                AppMark(palette: palette, size: 28)
                Text("MacPulse")
                    .font(.macPulse(size: 15, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(.horizontal, 18)
            .padding(.top, 22)

            VStack(spacing: 4) {
                ForEach(AppSection.allCases) { section in
                    SidebarNavButton(
                        section: section,
                        isSelected: model.section == section,
                        palette: palette,
                        action: { model.section = section }
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 38)

            Spacer(minLength: 16)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text("Updates every \(model.monitorSettings.samplingIntervalText)")
                        .font(.macPulse(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield")
                        .font(.macPulse(size: 10.5, weight: .semibold))
                    Text("Local, read-only data")
                        .font(.macPulse(size: 11))
                }
                .foregroundStyle(palette.textTertiary)

                Text(appCountText)
                    .font(.macPulse(size: 11, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.sidebar)
    }

    private var statusColor: Color {
        switch OverviewStatus(snapshot: snapshot) {
        case .live: return palette.live
        case .warmingUp, .partial: return palette.warning
        case .starting: return palette.textTertiary
        }
    }

    private var appCountText: String {
        if let count = snapshot?.apps?.count {
            return "\(count) GUI apps"
        }
        return "Scanning applications"
    }
}

struct SidebarNavButton: View {
    let section: AppSection
    let isSelected: Bool
    let palette: OverviewPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: section.symbolName)
                    .font(.macPulse(size: 13, weight: .semibold))
                    .frame(width: 18)
                    .foregroundStyle(isSelected ? palette.accent : palette.textSecondary)
                Text(section.title)
                    .font(.macPulse(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? palette.accent : palette.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? palette.accentSoft : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSelected ? "\(section.accessibilityLabel), current section" : section.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Bản compact 680: thanh điều hướng ngang gọn (chỉ các mục đã dựng).
struct CompactHeaderView: View {
    let model: OverviewModel
    let palette: OverviewPalette

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(AppSection.allCases) { section in
                    CompactNavButton(
                        section: section,
                        isSelected: model.section == section,
                        palette: palette,
                        action: { model.section = section }
                    )
                }
            }
            Spacer(minLength: 6)
            StatusPill(snapshot: model.snapshot, palette: palette)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
        .background(palette.sidebar)
    }
}

struct CompactNavButton: View {
    let section: AppSection
    let isSelected: Bool
    let palette: OverviewPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: section.symbolName)
                    .font(.macPulse(size: 11, weight: .semibold))
                Text(section.title)
                    .font(.macPulse(size: 12.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? palette.accent : palette.textSecondary)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? palette.accentSoft : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isSelected ? "\(section.accessibilityLabel), current section" : section.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Nội dung chính của Overview ở wide/compact: tiêu đề, hai thẻ metric,
/// top workloads và bảng ứng dụng.
struct OverviewContentView: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    private var latestOpenAlert: AlertEvent? {
        model.alertEvents.first(where: \.isOpen)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: mode.isWide ? 16 : 12) {
            OverviewTitleRow(snapshot: model.snapshot, mode: mode, palette: palette)
            MetricCardsRow(snapshot: model.snapshot, mode: mode, palette: palette)
            if let system = model.snapshot?.system,
               !system.fans.isEmpty || system.thermal.hasFreshValue || system.cpuTemperature.hasFreshValue {
                FanSpeedRow(fans: system.fans, thermal: system.thermal, cpuTemperature: system.cpuTemperature, palette: palette)
            }
            if let event = latestOpenAlert {
                ActiveAlertBanner(event: event, palette: palette, openAlerts: { model.section = .alerts })
            }
            SystemActivityChart(
                samples: model.historySamples,
                palette: palette,
                title: "System activity",
                subtitle: "Last \(model.monitorSettings.historyWindowText.lowercased())",
                marks: model.sessionMarks,
                selectedMarkID: model.selectedMarkID,
                height: mode.isWide ? 120 : 100
            )
            SessionMarksBar(
                marks: model.sessionMarks,
                selectedMark: model.selectedMark,
                detail: model.selectedMarkDetail,
                palette: palette,
                onAdd: { model.addMark(label: $0) },
                onSelect: { model.selectMark(id: $0) },
                onDelete: { model.removeMark(id: $0) }
            )
            // Running applications chiếm trọn chiều cao còn lại để theo dõi
            // trạng thái từng app; chi tiết workload xem ở tab Workloads.
            AppListSection(model: model, mode: mode, palette: palette)
        }
        .padding(.horizontal, mode.isWide ? 28 : 20)
        .padding(.top, mode.isWide ? 24 : 14)
        .padding(.bottom, mode.isWide ? 20 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.canvas)
    }
}

struct OverviewTitleRow: View {
    let snapshot: OverviewSnapshot?
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    private var referenceText: String {
        let reference = snapshot?.reference ?? SystemReference.current
        return "\(reference.logicalCoreCount) logical cores · \(OverviewFormat.memoryCapacity(reference.physicalMemoryBytes))"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Overview")
                    .font(.macPulse(size: mode.isWide ? 25 : 24, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                if mode.isWide {
                    Text("Monitor CPU, memory and active development workloads.")
                        .font(.macPulse(size: 13, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(referenceText)
                .font(.macPulse(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            // Compact đã có StatusPill trên thanh điều hướng ngang; không lặp lại ở dưới.
            if mode.isWide {
                StatusPill(snapshot: snapshot, palette: palette)
            }
        }
    }
}
