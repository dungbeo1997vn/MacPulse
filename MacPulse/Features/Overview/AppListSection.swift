import AppKit
import SwiftUI

private enum AppSort: String, CaseIterable, Identifiable {
    case footprint = "Footprint"
    case cpu = "CPU"

    var id: Self { self }

    func ranksBefore(_ left: AppUsage, _ right: AppUsage) -> Bool {
        let byMetric: ComparisonResult
        switch self {
        case .footprint:
            byMetric = descending(freshValue(left.footprint), freshValue(right.footprint))
        case .cpu:
            byMetric = descending(freshValue(left.cpu), freshValue(right.cpu))
        }
        if byMetric != .orderedSame { return byMetric == .orderedAscending }
        let byName = left.name.localizedStandardCompare(right.name)
        if byName != .orderedSame { return byName == .orderedAscending }
        return left.pid < right.pid
    }

    private func freshValue<Value>(_ reading: MetricReading<Value>) -> Value? {
        reading.hasFreshValue ? reading.value : nil
    }

    private func descending<Value: Comparable>(_ left: Value?, _ right: Value?) -> ComparisonResult {
        switch (left, right) {
        case (let left?, let right?):
            if left == right { return .orderedSame }
            return left > right ? .orderedAscending : .orderedDescending
        case (_?, nil): return .orderedAscending
        case (nil, _?): return .orderedDescending
        case (nil, nil): return .orderedSame
        }
    }
}

/// Khu vực bảng ứng dụng: tiêu đề, số lượng và thẻ danh sách.
struct AppListSection: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    @State private var query = ""
    @State private var sort: AppSort = .footprint

    private var visibleApps: [AppUsage]? {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let apps = model.snapshot?.apps else { return nil }
        let matchingApps = apps.filter { app in
            search.isEmpty || app.name.localizedStandardContains(search) ||
                app.secondaryLabel.localizedStandardContains(search) ||
                String(app.pid).contains(search)
        }
        return matchingApps.sorted(by: sort.ranksBefore)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Ứng dụng đang chạy")
                    .font(.system(size: mode == .wide ? 16 : 14, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                if let count = model.snapshot?.apps?.count {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(palette.cardMuted))
                        .accessibilityLabel("\(count) ứng dụng")
                }
                Spacer(minLength: 8)
                if let timestamp = model.snapshot?.appsSampledAt {
                    Text(OverviewFormat.time(timestamp))
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textTertiary)
                        .accessibilityLabel("Quét ứng dụng lúc \(OverviewFormat.time(timestamp))")
                }
            }
            HStack {
                TextField("Tìm ứng dụng hoặc PID", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Tìm ứng dụng hoặc PID")
                Picker("Sắp xếp", selection: $sort) {
                    ForEach(AppSort.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .fixedSize()
            }
            AppListCard(
                model: model, mode: mode, palette: palette, apps: visibleApps,
                isFiltering: !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct AppListCard: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    let apps: [AppUsage]?
    let isFiltering: Bool

    var body: some View {
        VStack(spacing: 0) {
            AppListColumnHeader(mode: mode, palette: palette)
            Rectangle()
                .fill(palette.border)
                .frame(height: 1)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Rectangle()
                .fill(palette.border)
                .frame(height: 1)
            AppListFootnote(mode: mode, palette: palette)
        }
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.card)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var content: some View {
        if let apps, !apps.isEmpty {
            appScrollView(apps: apps)
        } else {
            AppListEmptyView(isScanning: apps == nil, isFiltering: isFiltering, palette: palette)
        }
    }

    private func appScrollView(apps: [AppUsage]) -> some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 2) {
                ForEach(apps) { app in
                    AppListRow(
                        app: app,
                        isSelected: model.selectedAppID == app.id,
                        mode: mode,
                        palette: palette,
                        onSelect: { model.select(app.id) }
                    )
                }
            }
            .padding(.horizontal, mode.listOuterPadding)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.automatic)
    }
}

struct AppListColumnHeader: View {
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        HStack(spacing: mode.tableColumnSpacing) {
            Text("ỨNG DỤNG")
                .tracking(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("CPU")
                .tracking(0.8)
                .frame(width: mode.cpuColumnWidth, alignment: .trailing)
            Text("FOOTPRINT")
                .tracking(0.8)
                .frame(width: mode.footprintColumnWidth, alignment: .trailing)
        }
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(palette.textTertiary)
        .padding(.horizontal, mode.listHeaderHorizontalPadding)
        .frame(height: mode == .wide ? 38 : 34)
        .accessibilityHidden(true)
    }
}

struct AppListRow: View {
    let app: AppUsage
    let isSelected: Bool
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    let onSelect: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: mode.tableColumnSpacing) {
                HStack(spacing: mode == .wide ? 11 : 9) {
                    AppIconView(
                        iconData: app.iconPNGData,
                        size: mode.iconSize,
                        palette: palette
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name)
                            .font(.system(size: mode == .wide ? 13.5 : 13, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        if mode == .wide {
                            Text("\(app.secondaryLabel) · PID \(app.pid)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(palette.textTertiary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        } else {
                            Text("PID \(app.pid)")
                                .font(.system(size: 10.5, weight: .medium))
                                .monospacedDigit()
                                .foregroundStyle(palette.textTertiary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                AppCPUColumnCell(reading: app.cpu, palette: palette)
                    .frame(width: mode.cpuColumnWidth, alignment: .trailing)

                AppFootprintColumnCell(reading: app.footprint, palette: palette)
                    .frame(width: mode.footprintColumnWidth, alignment: .trailing)
            }
            .padding(.horizontal, mode.listRowHorizontalPadding)
            .frame(height: mode.rowHeight)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(rowBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(rowBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var rowBackground: Color {
        if isSelected { return palette.selectionFill }
        if isHovering { return palette.hoverFill }
        return Color.clear
    }

    private var rowBorder: Color {
        isSelected ? palette.accent.opacity(0.35) : Color.clear
    }

    private var accessibilityText: String {
        let cpuText = app.cpu.unavailableReason?.label ?? "chưa có dữ liệu"
        let footprintText: String
        if let reason = app.footprint.unavailableReason {
            footprintText = reason.label
        } else if let bytes = app.footprint.value {
            footprintText = OverviewFormat.footprint(bytes)
        } else {
            footprintText = "chưa có dữ liệu"
        }
        return "\(app.name), PID \(app.pid). CPU: \(cpuText). Footprint: \(footprintText)."
    }
}

/// Icon thật của app nếu AppKit trả được và decode thành công;
/// thiếu icon thì dùng biểu tượng chung.
struct AppIconView: View {
    let iconData: Data?
    let size: CGFloat
    let palette: OverviewPalette

    var body: some View {
        Group {
            if let iconData, let image = NSImage(data: iconData) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .fill(palette.iconTile)
                    Image(systemName: "app.dashed")
                        .font(.system(size: size * 0.5, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct AppCPUColumnCell: View {
    let reading: MetricReading<Double>
    let palette: OverviewPalette

    var body: some View {
        Group {
            if let reason = reading.unavailableReason {
                Text(reason.shortLabel)
                    .foregroundStyle(palette.textTertiary)
            } else if let value = reading.value {
                Text(OverviewFormat.percent(value))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
            } else {
                Text(MetricUnavailableReason.notCollected.shortLabel)
                    .foregroundStyle(palette.textTertiary)
            }
        }
        .font(.system(size: 12.5, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .help(helpText)
    }

    private var helpText: String {
        return "CPU tiến trình chính · \(OverviewFormat.sampleDetails(reading))"
    }
}

struct AppFootprintColumnCell: View {
    let reading: MetricReading<UInt64>
    let palette: OverviewPalette

    var body: some View {
        Group {
            if let reason = reading.unavailableReason {
                Text(reason.shortLabel)
                    .foregroundStyle(palette.textTertiary)
            } else if let bytes = reading.value {
                Text(OverviewFormat.footprint(bytes))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
            } else {
                Text(MetricUnavailableReason.notCollected.shortLabel)
                    .foregroundStyle(palette.textTertiary)
            }
        }
        .font(.system(size: 12.5, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .help(helpText)
    }

    private var helpText: String {
        return "Footprint tiến trình chính · \(OverviewFormat.sampleDetails(reading))"
    }
}

struct AppListEmptyView: View {
    let isScanning: Bool
    let isFiltering: Bool
    let palette: OverviewPalette

    private var message: String {
        if isScanning { return "Đang quét ứng dụng GUI…" }
        if isFiltering { return "Không tìm thấy ứng dụng phù hợp" }
        return "Không có ứng dụng GUI nào đang chạy"
    }

    var body: some View {
        VStack(spacing: 10) {
            if isScanning {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "app.dashed")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(palette.textTertiary)
            }
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 16)
    }
}

struct AppListFootnote: View {
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "info.circle")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.textTertiary)
                .accessibilityHidden(true)
            Text("100% CPU = 1 logical core · CPU và footprint của tiến trình chính")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(palette.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, mode == .wide ? 20 : 14)
        .padding(.vertical, 10)
    }
}
