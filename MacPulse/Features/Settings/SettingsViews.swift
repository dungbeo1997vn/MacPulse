import SwiftUI

/// Màn Settings theo board Penpot (không có hàng fan speed trong M4 — thuộc P2,
/// và không có nút lưu session vì saved sessions tách sang M4b).
struct SettingsContentView: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette
    @State private var notificationPermissionDenied = false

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
            infoRow(
                title: "Saved sessions",
                value: "Off",
                caption: "Saved sessions are planned as a separate opt-in step (M4b). History stays in memory for this run."
            )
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

    private func infoRow(title: String, value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.macPulse(size: 13, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                Spacer(minLength: 8)
                Text(value)
                    .font(.macPulse(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            Text(caption)
                .font(.macPulse(size: 11, weight: .regular))
                .foregroundStyle(palette.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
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
