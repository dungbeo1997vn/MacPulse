import SwiftUI

/// Màn Settings theo board Penpot; saved sessions (M4b) gồm lưu snapshot
/// phiên hiện tại xuống đĩa cục bộ, xem lại và xoá.
struct SettingsContentView: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    @State private var notificationPermissionDenied = false
    @State private var expandedSessionID: UUID?
    @State private var selectedSavedMarkID: SessionMark.ID?

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: mode.isWide ? 14 : 10) {
                titleRow
                monitoringCard
                alertsCard
                dataAvailabilityCard
            }
            .padding(.horizontal, mode.isWide ? 28 : 20)
            .padding(.top, mode.isWide ? 24 : 16)
            .padding(.bottom, mode.isWide ? 20 : 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.automatic)
        .background(palette.canvas)
        .onAppear { model.refreshSavedSessions() }
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Settings")
                    .font(.macPulse(size: mode.isWide ? 25 : 21, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Text("Choose which metrics to show and when to be notified.")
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

    private var monitoringCard: some View {
        sectionCard(title: "Monitoring") {
            pickerRow(
                title: "Sampling interval",
                selection: samplingBinding,
                options: MonitorSettings.samplingIntervalOptions,
                label: { "\(AlertSettings.trim($0)) seconds" }
            )
            divider
            pickerRow(
                title: "History window",
                selection: historyBinding,
                options: MonitorSettings.historyWindowOptions,
                label: {
                    $0 >= 60 && $0.truncatingRemainder(dividingBy: 60) == 0
                        ? "\(Int($0 / 60)) minutes"
                        : "\(AlertSettings.trim($0)) seconds"
                }
            )
            divider
            savedSessionsSection
        }
    }

    private var alertsCard: some View {
        sectionCard(title: "Alerts") {
            toggleRow(
                title: "CPU · Dashboard",
                threshold: model.monitorSettings.alertSettings.cpuDashboardThresholdText,
                isOn: alertBinding(\.cpuDashboardEnabled)
            )
            divider
            toggleRow(
                title: "CPU · Notify",
                threshold: model.monitorSettings.alertSettings.cpuCriticalThresholdText,
                isOn: alertBinding(\.cpuCriticalEnabled)
            )
            divider
            toggleRow(
                title: "Memory · Dashboard",
                threshold: model.monitorSettings.alertSettings.memoryDashboardThresholdText,
                isOn: alertBinding(\.memoryDashboardEnabled)
            )
            divider
            toggleRow(
                title: "Memory · Notify",
                threshold: model.monitorSettings.alertSettings.memoryCriticalThresholdText,
                isOn: alertBinding(\.memoryCriticalEnabled)
            )
            divider
            toggleRow(
                title: "macOS notifications",
                threshold: "Critical episodes only",
                isOn: notificationsBinding
            )
            if notificationPermissionDenied {
                Text("Notification permission was not granted. In-app critical alerts still appear on the dashboard.")
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.warning)
                    .padding(.horizontal, 12)
                    .padding(.top, 2)
            }
        }
    }

    private var dataAvailabilityCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Data availability")
                .font(.macPulse(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
            Text("Fan speed is hidden on unsupported Macs. Unreadable channels show Unavailable.")
                .font(.macPulse(size: 12.5, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Where supported, fan speed appears in the small Overview; fanless and unsupported Macs hide it.")
                .font(.macPulse(size: 11, weight: .regular))
                .foregroundStyle(palette.textTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.cardMuted))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    // MARK: - Phiên đã lưu (M4b snapshot)

    private var savedSessionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("Saved sessions")
                    .font(.macPulse(size: 13, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                Spacer(minLength: 8)
                Text("\(model.savedSessions.count) saved")
                    .font(.macPulse(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            Text("Save a snapshot of the current history window and its marks to review later. Stored locally as JSON; nothing leaves this Mac.")
                .font(.macPulse(size: 11, weight: .regular))
                .foregroundStyle(palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Save current session") {
                _ = model.saveCurrentSession()
            }
            .font(.macPulse(size: 12, weight: .semibold))
            .buttonStyle(.bordered)
            .tint(palette.accent)
            .controlSize(.small)
            .disabled(model.historySamples.isEmpty)
            .accessibilityLabel("Save current session")

            if model.savedSessions.isEmpty {
                Text("No saved sessions yet.")
                    .font(.macPulse(size: 11.5, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
            } else {
                ForEach(model.savedSessions) { session in
                    savedSessionRow(session)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func savedSessionRow(_ session: SavedSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                expandedSessionID = expandedSessionID == session.id ? nil : session.id
                selectedSavedMarkID = nil
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.name)
                            .font(.macPulse(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Text(sessionSubtitle(session))
                            .font(.macPulse(size: 11, weight: .regular))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    Image(systemName: expandedSessionID == session.id ? "chevron.up" : "chevron.down")
                        .font(.macPulse(size: 10, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Saved session \(session.name). \(sessionSubtitle(session))")

            if expandedSessionID == session.id {
                savedSessionPreview(session)
            }
        }
        .padding(.vertical, 6)
    }

    private func sessionSubtitle(_ session: SavedSession) -> String {
        let range: String
        if let first = session.samples.first?.date, let last = session.samples.last?.date {
            range = "\(OverviewFormat.time(first))–\(OverviewFormat.time(last))"
        } else {
            range = OverviewFormat.time(session.createdAt)
        }
        return "\(range) · \(session.samples.count) samples · \(session.marks.count) marks"
    }

    @ViewBuilder
    private func savedSessionPreview(_ session: SavedSession) -> some View {
        let history = session.historySamples
        let marks = session.sessionMarks
        let selectedMark = marks.first { $0.id == selectedSavedMarkID }
        let detail = selectedMark.flatMap { SessionMarkLookup.detail(near: $0.date, in: history) }
        VStack(alignment: .leading, spacing: 8) {
            SystemActivityChart(
                samples: history,
                palette: palette,
                title: session.name,
                marks: marks,
                selectedMarkID: selectedSavedMarkID,
                height: 100
            )
            SessionMarksBar(
                marks: marks,
                selectedMark: selectedMark,
                detail: detail,
                palette: palette,
                allowsEditing: false,
                onAdd: { _ in },
                onSelect: { id in selectedSavedMarkID = selectedSavedMarkID == id ? nil : id },
                onDelete: { _ in }
            )
            Button("Delete session") {
                model.deleteSavedSession(id: session.id)
                expandedSessionID = nil
                selectedSavedMarkID = nil
            }
            .font(.macPulse(size: 12, weight: .semibold))
            .foregroundStyle(palette.critical)
            .buttonStyle(.plain)
            .accessibilityLabel("Delete saved session \(session.name)")
        }
    }

    // MARK: - Thành phần

    private func sectionCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.macPulse(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 4)
            content()
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(palette.border)
            .frame(height: 1)
            .padding(.horizontal, 14)
            .padding(.vertical, 2)
    }

    private func pickerRow(
        title: String,
        selection: Binding<Double>,
        options: [Double],
        label: @escaping (Double) -> String
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.macPulse(size: 13, weight: .medium))
                .foregroundStyle(palette.textPrimary)
            Spacer(minLength: 8)
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { option in
                    Text(label(option)).tag(option)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .tint(palette.accent)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 38)
    }

    private func toggleRow(
        title: String,
        threshold: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.macPulse(size: 13, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Text(threshold)
                    .font(.macPulse(size: 11.5, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .tint(palette.accent)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 38)
    }

    // MARK: - Bindings

    private var samplingBinding: Binding<Double> {
        Binding(
            get: { model.monitorSettings.samplingIntervalSeconds },
            set: { model.monitorSettings.samplingIntervalSeconds = $0 }
        )
    }

    private var historyBinding: Binding<Double> {
        Binding(
            get: { model.monitorSettings.historyWindowSeconds },
            set: { model.monitorSettings.historyWindowSeconds = $0 }
        )
    }

    private func alertBinding(_ keyPath: WritableKeyPath<AlertSettings, Bool>) -> Binding<Bool> {
        Binding(
            get: { model.monitorSettings.alertSettings[keyPath: keyPath] },
            set: { model.monitorSettings.alertSettings[keyPath: keyPath] = $0 }
        )
    }

    private var notificationsBinding: Binding<Bool> {
        Binding(
            get: { model.monitorSettings.macOSNotificationsEnabled },
            set: { newValue in
                notificationPermissionDenied = false
                if newValue {
                    Task { @MainActor in
                        let granted = await AlertNotifier.shared.requestAuthorization()
                        if granted {
                            model.monitorSettings.macOSNotificationsEnabled = true
                        } else {
                            notificationPermissionDenied = true
                        }
                    }
                } else {
                    model.monitorSettings.macOSNotificationsEnabled = false
                }
            }
        )
    }
}
