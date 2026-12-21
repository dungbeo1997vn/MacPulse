import SwiftUI

/// Top workloads theo CPU tươi, trình bày dạng bảng như Penpot
/// (`Top workloads · Sorted by CPU`).
struct TopWorkloadsSection: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    let showAll: () -> Void

    private var snapshot: WorkloadSnapshot? {
        model.snapshot?.workloads
    }

    private var topWorkloads: [WorkloadUsage] {
        WorkloadRanking.top(snapshot, limit: 4)
    }

    private var placeholderText: String {
        if snapshot == nil {
            return "Building workloads…"
        }
        return "No matching developer workloads in this scan."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Top workloads")
                    .font(.macPulse(size: mode.isWide ? 16 : 15, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text("Sorted by CPU")
                    .font(.macPulse(size: 12, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            if topWorkloads.isEmpty {
                placeholderRow
            } else {
                columnHeader
                VStack(spacing: 2) {
                    ForEach(topWorkloads) { usage in
                        Button(action: showAll) {
                            workloadRow(usage)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(accessibilityText(for: usage))
                        .accessibilityHint("Open Workloads")
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
        .fixedSize(horizontal: false, vertical: true)
    }

    private var columnHeader: some View {
        HStack(spacing: 8) {
            Text(mode.isWide ? "App / workload" : "Workload")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("CPU · one core")
                .frame(width: mode.isWide ? 96 : 92, alignment: .leading)
            Text("Footprint")
                .frame(width: mode.isWide ? 96 : 88, alignment: .trailing)
            if mode.isWide {
                Text("Status")
                    .frame(width: 102, alignment: .trailing)
            }
        }
        .font(.macPulse(size: 11, weight: .semibold))
        .foregroundStyle(palette.textSecondary)
        .lineLimit(1)
        .padding(.horizontal, 22)
        .padding(.bottom, 6)
    }

    private func workloadRow(_ usage: WorkloadUsage) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                WorkloadGroupIcon(group: usage.id, palette: palette, size: 20)
                Text(usage.title)
                    .font(.macPulse(size: 13, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(WorkloadMetricText.cpu(usage.cpu))
                .font(.macPulse(size: 13, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(palette.textSecondary)
                .frame(width: mode.isWide ? 96 : 92, alignment: .leading)
                .lineLimit(1)

            Text(WorkloadMetricText.footprint(usage.footprint))
                .font(.macPulse(size: 13, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(palette.textSecondary)
                .frame(width: mode.isWide ? 96 : 88, alignment: .trailing)
                .lineLimit(1)

            if mode.isWide {
                Text(usage.members.count == 1 ? "1 process" : "\(usage.members.count) processes")
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 102, alignment: .trailing)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(palette.cardMuted)
        )
        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var placeholderRow: some View {
        HStack(spacing: 8) {
            if snapshot == nil {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "square.stack.3d.up.slash")
                    .font(.macPulse(size: 13, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
            }
            Text(placeholderText)
                .font(.macPulse(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
    }

    private func accessibilityText(for usage: WorkloadUsage) -> String {
        let cpu = WorkloadMetricText.cpu(usage.cpu)
        let footprint = WorkloadMetricText.footprint(usage.footprint)
        let confidence = usage.aggregateConfidence?.rawValue ?? "none"
        let count = usage.members.count == 1 ? "1 process" : "\(usage.members.count) processes"
        return "\(usage.title), \(count), evidence \(confidence). CPU \(cpu), coverage \(usage.coverage.measuredCPU)/\(usage.coverage.total). Footprint \(footprint), coverage \(usage.coverage.measuredFootprint)/\(usage.coverage.total)."
    }
}

struct WorkloadGroupIcon: View {
    let group: WorkloadGroupID
    let palette: OverviewPalette
    var size: CGFloat = 26

    private var color: Color {
        switch group {
        case .tool: return palette.accent
        case .shared: return palette.warning
        case .unattributed: return palette.textSecondary
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
                .fill(color.opacity(0.18))
            Image(systemName: group.symbolName)
                .font(.macPulse(size: size * 0.48, weight: .semibold))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
