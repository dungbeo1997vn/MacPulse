import SwiftUI

/// Màn Developer Workloads: bằng chứng phân nhóm, coverage theo metric và
/// cây tiến trình có thể mở rộng cho từng nhóm.
struct WorkloadsContentView: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    @State private var expandedGroups: Set<WorkloadGroupID>

    init(
        model: OverviewModel,
        mode: OverviewLayoutMode,
        palette: OverviewPalette,
        initiallyExpanded: Set<WorkloadGroupID> = []
    ) {
        self.model = model
        self.mode = mode
        self.palette = palette
        _expandedGroups = State(initialValue: initiallyExpanded)
    }

    private var workloadSnapshot: WorkloadSnapshot? {
        model.snapshot?.workloads
    }

    private var visibleGroups: [WorkloadUsage] {
        guard let workloadSnapshot else { return [] }
        return workloadSnapshot.workloads.filter { $0.id.isTool || $0.hasMembers }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: mode.isWide ? 14 : 10) {
            titleRow
            WorkloadsLegend(palette: palette)
            groupsCard
        }
        .padding(.horizontal, mode.isWide ? 28 : 20)
        .padding(.top, mode.isWide ? 24 : 16)
        .padding(.bottom, mode.isWide ? 20 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.canvas)
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Workloads")
                    .font(.macPulse(size: mode.isWide ? 26 : 21, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("Inspect how much each application and its processes contribute.")
                    .font(.macPulse(size: 12.5))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if mode.isWide {
                StatusPill(snapshot: model.snapshot, palette: palette)
            }
        }
    }

    private var groupsCard: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Workload groups")
                    .font(.macPulse(size: mode.isWide ? 14 : 13, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                if workloadSnapshot != nil {
                    Text("\(visibleGroups.count)")
                        .font(.macPulse(size: 11, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(palette.cardMuted))
                }
                Spacer(minLength: 8)
                if let sampledAt = model.snapshot?.workloadsSampledAt {
                    Text("Scanned at \(OverviewFormat.time(sampledAt))")
                        .font(.macPulse(size: 11))
                        .foregroundStyle(palette.textTertiary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, mode.isWide ? 16 : 12)
            .padding(.vertical, 11)

            Rectangle().fill(palette.border).frame(height: 1)

            if workloadSnapshot != nil {
                if visibleGroups.isEmpty {
                    WorkloadsEmptyView(
                        isScanning: false,
                        message: "No workload groups in this snapshot.",
                        palette: palette
                    )
                } else {
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 8) {
                            ForEach(visibleGroups) { usage in
                                WorkloadGroupCard(
                                    usage: usage,
                                    isExpanded: expandedGroups.contains(usage.id),
                                    mode: mode,
                                    palette: palette,
                                    onToggle: { toggle(usage.id) }
                                )
                            }
                        }
                        .padding(.horizontal, mode.isWide ? 10 : 8)
                        .padding(.vertical, 8)
                    }
                    .scrollIndicators(.automatic)
                }
            } else {
                WorkloadsEmptyView(
                    isScanning: true,
                    message: "Scanning processes and grouping…",
                    palette: palette
                )
            }

            Rectangle().fill(palette.border).frame(height: 1)
            WorkloadsFootnote(mode: mode, palette: palette)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(palette.card))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private func toggle(_ id: WorkloadGroupID) {
        if expandedGroups.contains(id) {
            expandedGroups.remove(id)
        } else {
            expandedGroups.insert(id)
        }
    }
}

struct WorkloadsLegend: View {
    let palette: OverviewPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Each process belongs to one primary group and is counted once. Coverage = fresh readings / total group members.")
                .font(.macPulse(size: 11.5, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(AttributionConfidence.allCases, id: \.self) { confidence in
                    AttributionConfidenceBadge(confidence: confidence, palette: palette)
                }
                Text("direct · ancestry/helper · shared · insufficient evidence")
                    .font(.macPulse(size: 11))
                    .foregroundStyle(palette.textTertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cardMuted))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }
}

struct WorkloadGroupCard: View {
    let usage: WorkloadUsage
    let isExpanded: Bool
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if usage.hasMembers {
                Button(action: onToggle) {
                    header(showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(headerAccessibilityText)
                .accessibilityHint(isExpanded ? "Collapse process list" : "Expand process list")
            } else {
                header(showsChevron: false)
                    .accessibilityElement(children: .combine)
            }

            if isExpanded, usage.hasMembers {
                Rectangle()
                    .fill(palette.border)
                    .frame(height: 1)
                    .padding(.top, 9)
                VStack(spacing: 4) {
                    ForEach(usage.members) { member in
                        WorkloadProcessRow(member: member, mode: mode, palette: palette)
                    }
                }
                .padding(.top, 8)
            }
        }
        .padding(mode.isWide ? 12 : 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(usage.hasMembers ? palette.card : palette.card.opacity(0.5))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private func header(showsChevron: Bool) -> some View {
        HStack(alignment: .top, spacing: mode.isWide ? 10 : 8) {
            Group {
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.macPulse(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.textTertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                } else {
                    Color.clear
                }
            }
            .frame(width: 11, height: 18)
            .accessibilityHidden(true)

            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(iconColor.opacity(0.14))
                Image(systemName: usage.id.symbolName)
                    .font(.macPulse(size: 12, weight: .semibold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(usage.title)
                        .font(.macPulse(size: mode.isWide ? 15 : 14, weight: .semibold))
                        .foregroundStyle(usage.hasMembers ? palette.textPrimary : palette.textSecondary)
                        .lineLimit(1)
                    if let confidence = usage.aggregateConfidence {
                        AttributionConfidenceBadge(confidence: confidence, palette: palette)
                    }
                    Spacer(minLength: 0)
                }
                Text(countText)
                    .font(.macPulse(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                Text(detailText)
                    .font(.macPulse(size: 11))
                    .foregroundStyle(palette.textTertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            WorkloadMetricColumns(
                cpu: usage.cpu,
                footprint: usage.footprint,
                coverage: usage.coverage,
                context: "Total \(usage.title)",
                mode: mode,
                palette: palette
            )
        }
        .contentShape(Rectangle())
    }

    private var iconColor: Color {
        switch usage.id {
        case .tool:
            return palette.accent
        case .shared:
            return palette.warning
        case .unattributed:
            return palette.textSecondary
        }
    }

    private var countText: String {
        guard usage.hasMembers else { return "No processes matched evidence" }
        return "\(usage.members.count == 1 ? "1 process" : "\(usage.members.count) processes") · \(usage.rootCount) \(usage.rootCount == 1 ? "root" : "roots")"
    }

    private var detailText: String {
        guard usage.hasMembers else {
            switch usage.id {
            case .tool:
                return "No processes matched evidence in this scan."
            case .shared:
                return "Shared or independent processes not assigned to a single tool instance."
            case .unattributed:
                return "Developer/runtime processes without ownership evidence."
            }
        }
        let breakdown = AttributionConfidence.allCases.compactMap { confidence -> String? in
            let count = usage.members.lazy.filter { $0.confidence == confidence }.count
            return count > 0 ? "\(confidence.rawValue) \(count)" : nil
        }
        return "Evidence: " + breakdown.joined(separator: " · ")
    }

    private var headerAccessibilityText: String {
        let confidence = usage.aggregateConfidence?.rawValue ?? "none"
        let cpu = WorkloadMetricText.cpu(usage.cpu)
        let footprint = WorkloadMetricText.footprint(usage.footprint)
        return "\(usage.title), \(countText), evidence \(confidence). \(detailText). CPU \(cpu), coverage \(usage.coverage.measuredCPU)/\(usage.coverage.total). Footprint \(footprint), coverage \(usage.coverage.measuredFootprint)/\(usage.coverage.total)."
    }
}

struct WorkloadProcessRow: View {
    let member: WorkloadProcess
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    private var indent: CGFloat {
        CGFloat(min(member.depth, 4)) * (mode.isWide ? 16 : 12)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: member.isRoot ? "app" : "arrow.turn.down.right")
                .font(.macPulse(size: 10.5, weight: .semibold))
                .foregroundStyle(member.isRoot ? palette.accent : palette.textTertiary)
                .frame(width: 14, height: 18)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(member.name)
                        .font(.macPulse(size: mode.isWide ? 13 : 12.5, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    AttributionConfidenceBadge(confidence: member.confidence, palette: palette)
                    if member.isRoot {
                        Text("root")
                            .font(.macPulse(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.textTertiary)
                    }
                    Spacer(minLength: 0)
                }
                Text("\(member.role) · \(member.secondaryLabel)")
                    .font(.macPulse(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(member.reason)
                    .font(.macPulse(size: 11))
                    .foregroundStyle(palette.textTertiary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 2) {
                WorkloadCPUValue(
                    reading: member.cpu,
                    context: "\(member.role) · PID \(member.pid)",
                    palette: palette
                )
                WorkloadFootprintValue(
                    reading: member.footprint,
                    context: "\(member.role) · PID \(member.pid)",
                    palette: palette
                )
            }
            .frame(width: mode.isWide ? 104 : 92, alignment: .trailing)
        }
        .padding(.leading, indent)
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(palette.cardMuted))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let position = member.isRoot ? "group root" : "child process, depth \(member.depth)"
        let cpu = WorkloadMetricText.cpu(member.cpu)
        let footprint = WorkloadMetricText.footprint(member.footprint)
        return "\(member.name), \(member.role), PID \(member.pid), \(position). Evidence \(member.confidence.detail): \(member.reason). CPU \(cpu). Footprint \(footprint)."
    }
}

enum WorkloadMetricText {
    static func cpu(_ reading: MetricReading<Double>) -> String {
        if let reason = reading.unavailableReason { return reason.label }
        if let value = reading.value { return OverviewFormat.percent(value) }
        return MetricUnavailableReason.notCollected.label
    }

    static func footprint(_ reading: MetricReading<UInt64>) -> String {
        if let reason = reading.unavailableReason { return reason.label }
        if let value = reading.value { return OverviewFormat.footprint(value) }
        return MetricUnavailableReason.notCollected.label
    }
}

struct WorkloadsEmptyView: View {
    let isScanning: Bool
    let message: String
    let palette: OverviewPalette

    var body: some View {
        VStack(spacing: 10) {
            if isScanning {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "square.stack.3d.up.slash")
                    .font(.macPulse(size: 22))
                    .foregroundStyle(palette.textTertiary)
            }
            Text(message)
                .font(.macPulse(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 36)
        .padding(.horizontal, 16)
    }
}

struct WorkloadsFootnote: View {
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "info.circle")
                .font(.macPulse(size: 11, weight: .medium))
                .foregroundStyle(palette.textTertiary)
                .accessibilityHidden(true)
            Text("Sources: libproc process tree (listallpids, BSD info, pidpath) · CPU/footprint proc_pid_rusage · 100% CPU = 1 logical core. Group footprint is an estimate, not unique physical RAM.")
                .font(.macPulse(size: 11, weight: .medium))
                .foregroundStyle(palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, mode.isWide ? 18 : 12)
        .padding(.vertical, 9)
    }
}
