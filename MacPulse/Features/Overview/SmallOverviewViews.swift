import SwiftUI

/// Overview · Small screen 380 × 560 theo Penpot.
struct SmallOverviewView: View {
    let model: OverviewModel
    let palette: OverviewPalette
    let openFullView: () -> Void

    private var snapshot: OverviewSnapshot? { model.snapshot }
    private var topWorkloads: [WorkloadUsage] {
        WorkloadRanking.top(snapshot?.workloads, limit: 4)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) {
                header
                metrics
                    .padding(.top, 12)
                topWorkloadsCard
                    .padding(.top, 12)
                if let alert = pressureAlert {
                    pressureAlertView(alert)
                        .padding(.top, 12)
                }
                Spacer(minLength: 16)
                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.canvas)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Overview")
                .font(.macPulse(size: 24, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 6)
            Text(referenceText)
                .font(.macPulse(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private var referenceText: String {
        let cores = snapshot?.reference.logicalCoreCount ?? SystemReference.current.logicalCoreCount
        let memory = OverviewFormat.memoryCapacity(
            snapshot?.reference.physicalMemoryBytes ?? SystemReference.current.physicalMemoryBytes
        )
        return "\(cores) cores · \(memory)"
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: 8) {
            smallMetricCard(title: "CPU busy") {
                if let reading = snapshot?.totalCPU, reading.hasFreshValue, let busy = reading.value {
                    Text(OverviewFormat.percent(busy))
                        .font(.macPulse(size: 24, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(cpuCaption(busy: busy, reading: reading))
                        .font(.macPulse(size: 11, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(cpuUnavailableText)
                        .font(.macPulse(size: 17, weight: .bold))
                        .foregroundStyle(snapshot?.totalCPU?.unavailableReason == .warmingUp ? palette.textSecondary : palette.warning)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    if let reason = snapshot?.totalCPU?.unavailableReason {
                        Text(reason.shortLabel)
                            .font(.macPulse(size: 11, weight: .regular))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                }
            }

            smallMetricCard(title: "Memory pressure") {
                Text(pressureText)
                    .font(.macPulse(size: 24, weight: .bold))
                    .foregroundStyle(pressureColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(memoryCaption)
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func smallMetricCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.macPulse(size: 12, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            content()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var topWorkloadsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Top workloads")
                    .font(.macPulse(size: 15, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Text("Sorted by CPU")
                    .font(.macPulse(size: 11, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

            HStack(spacing: 6) {
                Text("App / workload").frame(maxWidth: .infinity, alignment: .leading)
                Text("CPU · one core").frame(width: 84, alignment: .leading)
                Text("Footprint").frame(width: 70, alignment: .trailing)
            }
            .font(.macPulse(size: 11, weight: .semibold))
            .foregroundStyle(palette.textSecondary)
            .padding(.horizontal, 16)
            .padding(.bottom, 4)

            if topWorkloads.isEmpty {
                Text(snapshot?.workloads == nil ? "Building workloads…" : "No matching workloads")
                    .font(.macPulse(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 14)
            } else {
                VStack(spacing: 4) {
                    ForEach(topWorkloads) { usage in
                        Button(action: openFullView) {
                            smallWorkloadRow(usage)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(usage.title), CPU \(WorkloadMetricText.cpu(usage.cpu)), footprint \(WorkloadMetricText.footprint(usage.footprint))")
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

    private func smallWorkloadRow(_ usage: WorkloadUsage) -> some View {
        HStack(spacing: 6) {
            HStack(spacing: 8) {
                WorkloadGroupIcon(group: usage.id, palette: palette, size: 20)
                Text(usage.title)
                    .font(.macPulse(size: 13, weight: .regular))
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
                .frame(width: 84, alignment: .leading)
                .lineLimit(1)
            Text(WorkloadMetricText.footprint(usage.footprint))
                .font(.macPulse(size: 13, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(palette.textSecondary)
                .frame(width: 70, alignment: .trailing)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .frame(height: 38)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(palette.cardMuted))
        .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var pressureAlert: (title: String, subtitle: String, color: Color)? {
        guard let reading = snapshot?.system?.pressure, reading.hasFreshValue,
              let level = reading.value, level != .normal else {
            return nil
        }
        let title = level == .critical ? "Memory pressure critical" : "Memory pressure elevated"
        let subtitle = level == .critical
            ? "Critical pressure detected · See Alerts"
            : "Warning pressure detected · See Alerts"
        return (title, subtitle, level == .critical ? palette.critical : palette.warning)
    }

    private func pressureAlertView(
        _ alert: (title: String, subtitle: String, color: Color)
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(alert.title)
                .font(.macPulse(size: 13, weight: .semibold))
                .foregroundStyle(alert.color)
                .lineLimit(1)
            Text(alert.subtitle)
                .font(.macPulse(size: 12, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(freshnessColor)
                .frame(width: 6, height: 6)
            Text(freshnessText)
                .font(.macPulse(size: 11, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button(action: openFullView) {
                HStack(spacing: 4) {
                    Text("Open full view")
                    Image(systemName: "arrow.right")
                        .font(.macPulse(size: 10, weight: .bold))
                }
                .font(.macPulse(size: 11, weight: .bold))
                .foregroundStyle(palette.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open full view")
        }
        .padding(.horizontal, 2)
    }

    private var pressureText: String {
        guard let reading = snapshot?.system?.pressure else { return "Starting" }
        if let reason = reading.unavailableReason { return reason.label }
        return reading.value?.rawValue ?? "No data"
    }

    private var pressureColor: Color {
        guard let reading = snapshot?.system?.pressure, reading.hasFreshValue, let level = reading.value else {
            return palette.textSecondary
        }
        switch level {
        case .normal: return palette.live
        case .warning: return palette.warning
        case .critical: return palette.critical
        }
    }

    private func cpuCaption(busy: Double, reading: MetricReading<Double>) -> String {
        let cores = snapshot?.reference.logicalCoreCount ?? 0
        if let reason = reading.unavailableReason { return reason.label }
        let idle = max(0, min(100, 100 - busy))
        return "\(OverviewFormat.percent(idle)) idle · \(cores) cores"
    }

    private var cpuUnavailableText: String {
        guard let reading = snapshot?.totalCPU else { return "Starting" }
        return reading.unavailableReason?.shortLabel ?? "No data"
    }

    private var memoryCaption: String {
        guard let snapshot, let system = snapshot.system else { return "Waiting for sample" }
        let memory = OverviewFormat.memoryCapacity(snapshot.reference.physicalMemoryBytes)
        let used: String
        if system.memoryUsed.hasFreshValue, let bytes = system.memoryUsed.value {
            used = "\(OverviewFormat.footprint(bytes)) of \(memory)"
        } else if let reason = system.memoryUsed.unavailableReason {
            used = reason.label
        } else {
            used = "\(memory) RAM"
        }
        let reading = system.swapUsed
        if reading.hasFreshValue, let bytes = reading.value {
            return "\(used) · \(OverviewFormat.swap(bytes)) swap"
        }
        return used
    }

    private var freshnessColor: Color {
        isStale ? palette.warning : palette.live
    }

    private var freshnessText: String {
        guard let system = snapshot?.system else { return "Waiting for first sample" }
        if isStale { return "Stale data" }
        return OverviewFormat.updatedText(system.sampledAt)
    }

    private var isStale: Bool {
        guard let system = snapshot?.system else { return false }
        if case .stale = system.totalCPU.availability { return true }
        if case .stale = system.pressure.availability { return true }
        return false
    }
}

/// Overview · Ultra-small 280 × 256 theo Penpot.
struct UltraSmallOverviewView: View {
    let model: OverviewModel
    let palette: OverviewPalette
    let openFullView: () -> Void

    private var snapshot: OverviewSnapshot? { model.snapshot }
    private var topWorkload: WorkloadUsage? {
        WorkloadRanking.top(snapshot?.workloads, limit: 1).first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            metrics
                .padding(.horizontal, 14)
                .padding(.top, 8)

            Text("Top workload")
                .font(.macPulse(size: 10, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 14)
                .padding(.top, 8)

            workloadCard
                .padding(.horizontal, 14)
                .padding(.top, 4)

            pressureBanner
                .padding(.horizontal, 14)
                .padding(.top, 8)

            Spacer(minLength: 6)

            footer
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.canvas)
    }

    private var metrics: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text("CPU busy")
                    .font(.macPulse(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                if let reading = snapshot?.totalCPU, reading.hasFreshValue, let busy = reading.value {
                    Text(OverviewFormat.percent(busy))
                        .font(.macPulse(size: 30, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(cpuCaption(busy: busy))
                        .font(.macPulse(size: 10, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(snapshot?.totalCPU == nil ? "Starting" : "No data")
                        .font(.macPulse(size: 18, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let reason = snapshot?.totalCPU?.unavailableReason {
                        Text(reason.shortLabel)
                            .font(.macPulse(size: 10, weight: .regular))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(width: 118, alignment: .leading)

            Rectangle()
                .fill(palette.border)
                .frame(width: 1, height: 52)
                .padding(.horizontal, 12)

            VStack(alignment: .leading, spacing: 2) {
                Text("Memory pressure")
                    .font(.macPulse(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                Text(pressureText)
                    .font(.macPulse(size: 21, weight: .bold))
                    .foregroundStyle(pressureColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                Text(memoryCaption)
                    .font(.macPulse(size: 10, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 65, alignment: .top)
    }

    private var workloadCard: some View {
        Group {
            if let usage = topWorkload {
                Button(action: openFullView) {
                    HStack(spacing: 6) {
                        WorkloadGroupIcon(group: usage.id, palette: palette, size: 20)
                        Text(usage.title)
                            .font(.macPulse(size: 13, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 4)
                        Text(WorkloadMetricText.cpu(usage.cpu))
                            .font(.macPulse(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.accent)
                            .lineLimit(1)
                        Text(WorkloadMetricText.footprint(usage.footprint))
                            .font(.macPulse(size: 12, weight: .regular))
                            .monospacedDigit()
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 40)
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(usage.title), CPU \(WorkloadMetricText.cpu(usage.cpu)), footprint \(WorkloadMetricText.footprint(usage.footprint))")
            } else {
                Text(snapshot?.workloads == nil ? "Building workloads…" : "No matching workloads")
                    .font(.macPulse(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var pressureBanner: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(bannerColor)
                .frame(width: 6, height: 6)
            Text(bannerText)
                .font(.macPulse(size: 11, weight: .semibold))
                .foregroundStyle(bannerColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
    }

    private var pressureText: String {
        guard let reading = snapshot?.system?.pressure else { return "Starting" }
        if let reason = reading.unavailableReason { return reason.label }
        return reading.value?.rawValue ?? "No data"
    }

    private var pressureColor: Color {
        guard let reading = snapshot?.system?.pressure, reading.hasFreshValue, let level = reading.value else {
            return palette.textSecondary
        }
        switch level {
        case .normal: return palette.live
        case .warning: return palette.warning
        case .critical: return palette.critical
        }
    }

    private var bannerColor: Color {
        guard let reading = snapshot?.system?.pressure, reading.hasFreshValue, let level = reading.value else {
            return palette.textSecondary
        }
        switch level {
        case .normal: return palette.live
        case .warning: return palette.warning
        case .critical: return palette.critical
        }
    }

    private var bannerText: String {
        guard let reading = snapshot?.system?.pressure else { return "Waiting for pressure sample" }
        if let reason = reading.unavailableReason {
            return "Memory pressure · \(reason.shortLabel)"
        }
        switch reading.value {
        case .normal?: return "Memory pressure normal"
        case .warning?: return "Memory pressure elevated"
        case .critical?: return "Memory pressure critical"
        case nil: return "Memory pressure unavailable"
        }
    }

    private func cpuCaption(busy: Double) -> String {
        let cores = snapshot?.reference.logicalCoreCount ?? 0
        let idle = max(0, min(100, 100 - busy))
        return "\(OverviewFormat.percent(idle)) idle · \(cores) cores"
    }

    private var memoryCaption: String {
        guard let snapshot else { return "Waiting for sample" }
        let memory = OverviewFormat.memoryCapacity(snapshot.reference.physicalMemoryBytes)
        if let reading = snapshot.system?.memoryUsed, reading.hasFreshValue, let bytes = reading.value {
            return "\(OverviewFormat.footprint(bytes)) of \(memory)"
        }
        if let reason = snapshot.system?.memoryUsed.unavailableReason {
            return reason.label
        }
        return memory
    }

    private var footer: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(freshnessColor)
                .frame(width: 6, height: 6)
            Text(freshnessText)
                .font(.macPulse(size: 10, weight: .regular))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            Button(action: openFullView) {
                HStack(spacing: 3) {
                    Text("Open full view")
                    Image(systemName: "arrow.right")
                        .font(.macPulse(size: 9, weight: .bold))
                }
                .font(.macPulse(size: 10, weight: .bold))
                .foregroundStyle(palette.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open full view")
        }
    }

    private var freshnessColor: Color {
        isStale ? palette.warning : palette.live
    }

    private var freshnessText: String {
        guard let system = snapshot?.system else { return "Waiting for sample" }
        if isStale { return "Stale data" }
        return OverviewFormat.updatedText(system.sampledAt)
    }

    private var isStale: Bool {
        guard let system = snapshot?.system else { return false }
        if case .stale = system.totalCPU.availability { return true }
        if case .stale = system.pressure.availability { return true }
        return false
    }
}
