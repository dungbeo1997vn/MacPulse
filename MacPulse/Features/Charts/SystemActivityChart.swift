import Charts
import SwiftUI

/// Chart CPU busy theo lịch sử RAM, đứt đoạn ở gap/sleep. Không nối qua đoạn thiếu.
/// Chỉ vẽ CPU busy; RAM dùng hiển thị ở thẻ Memory pressure, không vẽ đường riêng.
struct SystemActivityChart: View {
    let samples: [HistorySample]
    let palette: OverviewPalette
    var title: String = "System activity"
    var subtitle: String? = nil
    var eventDate: Date? = nil
    var height: CGFloat = 110

    private var segments: [(segment: Int, points: [HistorySample])] {
        Dictionary(grouping: samples.filter { $0.cpuBusy != nil }, by: \.segment)
            .sorted { $0.key < $1.key }
            .map { (segment: $0.key, points: $0.value.sorted { $0.date < $1.date }) }
            .filter { !$0.points.isEmpty }
    }

    /// Miền trục X cố định theo dữ liệu thật, tránh chart tự giãn về quá khứ.
    private var xDomain: ClosedRange<Date> {
        let dates = samples.map(\.date)
        guard let first = dates.min(), let last = dates.max() else {
            let now = Date()
            return now.addingTimeInterval(-300)...now
        }
        if first == last {
            return first.addingTimeInterval(-60)...last.addingTimeInterval(60)
        }
        return first...last
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.macPulse(size: 14, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.macPulse(size: 11.5, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                legend("CPU busy", color: palette.accent)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)

            if segments.isEmpty {
                Text("Collecting samples…")
                    .font(.macPulse(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: height, alignment: .center)
            } else {
                Chart {
                    // Mỗi đoạn một series riêng: không có series, Swift Charts nối
                    // mọi LineMark thành một đường duy nhất kể cả qua gap.
                    ForEach(segments, id: \.segment) { segment in
                        ForEach(segment.points) { sample in
                            if let busy = sample.cpuBusy {
                                LineMark(
                                    x: .value("Time", sample.date),
                                    y: .value("CPU busy", busy),
                                    series: .value("Series", "CPU busy \(segment.segment)")
                                )
                                .foregroundStyle(palette.accent)
                                .lineStyle(StrokeStyle(lineWidth: 1.8))
                            }
                        }
                    }
                    if let eventDate {
                        RuleMark(x: .value("Event", eventDate))
                            .foregroundStyle(palette.warning.opacity(0.85))
                            .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    }
                }
                .chartXScale(domain: xDomain)
                .chartYScale(domain: 0...100)
                .chartLegend(.hidden)
                .chartYAxis {
                    AxisMarks(values: [0, 25, 50, 75, 100]) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(palette.border)
                        AxisValueLabel {
                            if let percent = value.as(Double.self) {
                                Text("\(Int(percent))%")
                                    .font(.macPulse(size: 10, weight: .regular))
                                    .foregroundStyle(palette.textSecondary)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(palette.border)
                        AxisValueLabel()
                    }
                }
                .frame(height: height)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }

        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func legend(_ label: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label)
                .font(.macPulse(size: 11, weight: .medium))
                .foregroundStyle(color)
        }
    }

    private var accessibilityText: String {
        let values = samples.compactMap(\.cpuBusy)
        guard let first = values.first, let last = values.last else {
            return "\(title). No CPU samples yet."
        }
        return "\(title). CPU busy from \(OverviewFormat.percent(first)) to \(OverviewFormat.percent(last)) across \(samples.count) samples."
    }
}

/// Banner đợt đang mở trên Overview (dashboard/critical), bấm để mở Alerts.
struct ActiveAlertBanner: View {
    let event: AlertEvent
    let palette: OverviewPalette
    let openAlerts: () -> Void

    var body: some View {
        Button(action: openAlerts) {
            HStack(spacing: 8) {
                Circle()
                    .fill(event.level == .critical ? palette.critical : palette.warning)
                    .frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 2) {
                    Text(bannerTitle)
                        .font(.macPulse(size: 13, weight: .semibold))
                        .foregroundStyle(event.level == .critical ? palette.critical : palette.warning)
                        .lineLimit(1)
                    Text(event.summary)
                        .font(.macPulse(size: 11.5, weight: .regular))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Text("See Alerts")
                    .font(.macPulse(size: 12, weight: .semibold))
                    .foregroundStyle(palette.accent)
                Image(systemName: "chevron.right")
                    .font(.macPulse(size: 10, weight: .bold))
                    .foregroundStyle(palette.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.card))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(palette.border, lineWidth: 1)
        )
        .accessibilityLabel("\(bannerTitle). \(event.summary) See Alerts")
    }

    private var bannerTitle: String {
        switch event.kind {
        case .cpuHigh:
            return event.level == .critical ? "CPU load critical" : "CPU load elevated"
        case .memoryPressure:
            return event.level == .critical ? "Memory pressure critical" : "Memory pressure elevated"
        }
    }
}
