import SwiftUI

/// Màn Alerts theo board Penpot: đợt mới nhất, chart quanh đợt,
/// contributor ghi tại thời điểm kích hoạt và danh sách đợt gần đây.
struct AlertsContentView: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    @State private var selectedID: AlertEvent.ID?

    private var selectedEvent: AlertEvent? {
        model.alertEvents.first { $0.id == selectedID } ?? model.alertEvents.first
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: mode.isWide ? 14 : 10) {
                titleRow
                if let event = selectedEvent {
                    eventCard(event)
                    SystemActivityChart(
                        samples: samplesAround(event),
                        palette: palette,
                        title: "Around this event",
                        subtitle: "Last 5 min",
                        eventDate: event.triggeredAt,
                        height: mode.isWide ? 150 : 120
                    )
                    contributorsCard(event)
                    thresholdCard(event)
                    recentCard
                } else {
                    emptyCard
                    thresholdCard(nil)
                }
            }
            .padding(.horizontal, mode.isWide ? 28 : 20)
            .padding(.top, mode.isWide ? 24 : 16)
            .padding(.bottom, mode.isWide ? 20 : 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.automatic)
        .background(palette.canvas)
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Alerts")
                    .font(.macPulse(size: mode.isWide ? 25 : 21, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Text("Review sustained resource pressure and the workloads present at the time.")
                    .font(.macPulse(size: 12.5, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            if mode.isWide {
                StatusPill(snapshot: model.snapshot, palette: palette)
            }
        }
    }

    private func eventCard(_ event: AlertEvent) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Circle()
                    .fill(event.level == .critical ? palette.critical : palette.warning)
                    .frame(width: 7, height: 7)
                Text(eventTitle(event))
                    .font(.macPulse(size: 15, weight: .semibold))
                    .foregroundStyle(event.level == .critical ? palette.critical : palette.warning)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text(event.level.rawValue)
                    .font(.macPulse(size: 10.5, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule(style: .continuous).fill(palette.cardMuted))
            }
            Text(event.summary)
                .font(.macPulse(size: 12.5, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(eventDetailText(event))
                .font(.macPulse(size: 11, weight: .regular))
                .foregroundStyle(palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private func contributorsCard(_ event: AlertEvent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Memory contributors · During event")
                .font(.macPulse(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 6)

            if event.contributors.isEmpty {
                Text("No workload contributors were recorded at trigger time.")
                    .font(.macPulse(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
            } else {
                HStack(spacing: 8) {
                    Text("Workload").frame(maxWidth: .infinity, alignment: .leading)
                    Text("CPU").frame(width: 76, alignment: .trailing)
                    Text("Footprint").frame(width: 96, alignment: .trailing)
                    Text("Change").frame(width: 96, alignment: .trailing)
                }
                .font(.macPulse(size: 11, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 22)
                .padding(.bottom, 4)

                VStack(spacing: 2) {
                    ForEach(event.contributors) { contributor in
                        HStack(spacing: 8) {
                            Text(contributor.title)
                                .font(.macPulse(size: 13, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(contributor.cpuPercent.map(OverviewFormat.percent) ?? "—")
                                .font(.macPulse(size: 13, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 76, alignment: .trailing)
                            Text(contributor.footprintBytes.map(OverviewFormat.footprint) ?? "—")
                                .font(.macPulse(size: 13, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 96, alignment: .trailing)
                            Text(changeText(contributor.footprintChangeBytes))
                                .font(.macPulse(size: 13, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 96, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(palette.cardMuted))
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
    }

    private func thresholdCard(_ event: AlertEvent?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Notification threshold")
                .font(.macPulse(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
            Text(model.monitorSettings.alertSettings.memoryCriticalThresholdText + " · " +
                 model.monitorSettings.alertSettings.cpuCriticalThresholdText)
                .font(.macPulse(size: 12.5, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let event, event.level == .dashboard {
                Text("This episode is shown on the dashboard only; macOS notifications are reserved for critical episodes.")
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textTertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var recentCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent episodes")
                .font(.macPulse(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
            VStack(spacing: 2) {
                ForEach(model.alertEvents.prefix(10)) { event in
                    Button {
                        selectedID = event.id
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(event.level == .critical ? palette.critical : palette.warning)
                                .frame(width: 6, height: 6)
                            Text(eventTitle(event))
                                .font(.macPulse(size: 12.5, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text(OverviewFormat.time(event.triggeredAt))
                                .font(.macPulse(size: 11.5, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(palette.textSecondary)
                            Text(event.isOpen ? "Open" : "Ended")
                                .font(.macPulse(size: 11, weight: .semibold))
                                .foregroundStyle(event.isOpen ? palette.warning : palette.textTertiary)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(event.id == selectedEvent?.id ? palette.accentSoft : palette.cardMuted)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(eventTitle(event)), triggered at \(OverviewFormat.time(event.triggeredAt))")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "bell.slash")
                    .font(.macPulse(size: 16, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
                Text("No alerts yet")
                    .font(.macPulse(size: 15, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
            }
            Text("Alerts appear here after CPU or memory pressure stays high for the configured duration. History covers the current run only and the last \(model.monitorSettings.historyWindowText.lowercased()).")
                .font(.macPulse(size: 12.5, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private func eventTitle(_ event: AlertEvent) -> String {
        switch event.kind {
        case .cpuHigh:
            return event.level == .critical ? "CPU load · Critical" : "CPU load elevated"
        case .memoryPressure:
            return event.level == .critical
                ? "Memory pressure · Critical"
                : "Memory pressure · Warning"
        }
    }

    private func eventDetailText(_ event: AlertEvent) -> String {
        var parts = [
            "Started \(OverviewFormat.time(event.startedAt))",
            "Triggered \(OverviewFormat.time(event.triggeredAt))",
        ]
        if let endedAt = event.endedAt {
            parts.append("Ended \(OverviewFormat.time(endedAt))")
        } else {
            parts.append("Still open")
        }
        parts.append(event.level == .critical ? "Critical alert shown in app" : "Shown on dashboard")
        return parts.joined(separator: " · ")
    }

    private func samplesAround(_ event: AlertEvent) -> [HistorySample] {
        let start = event.triggeredAt.addingTimeInterval(-60)
        let end = event.endedAt ?? Date()
        let samples = model.historySamples.filter { $0.date >= start && $0.date <= max(end, event.triggeredAt) }
        return samples.isEmpty ? model.historySamples.filter { $0.date >= start } : samples
    }

    private func changeText(_ change: Int64?) -> String {
        guard let change else { return "—" }
        if change == 0 { return "±0" }
        let sign = change > 0 ? "+" : "−"
        return sign + OverviewFormat.footprint(UInt64(abs(change)))
    }
}
