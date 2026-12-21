import SwiftUI

/// Xếp hạng workload cho phần "Workload nổi bật" trên Overview.
/// Ưu tiên CPU tươi, sau đó footprint tươi; thiếu số liệu xuống cuối.
enum WorkloadRanking {
    static func top(_ snapshot: WorkloadSnapshot?, limit: Int) -> [WorkloadUsage] {
        guard let snapshot, limit > 0 else { return [] }
        let sorted = snapshot.workloads.filter(\.hasMembers).sorted(by: ranksBefore)
        return Array(sorted.prefix(limit))
    }

    static func ranksBefore(_ left: WorkloadUsage, _ right: WorkloadUsage) -> Bool {
        let byCPU = compareDescending(freshValue(left.cpu), freshValue(right.cpu))
        if byCPU != .orderedSame { return byCPU == .orderedAscending }
        let byFootprint = compareDescending(freshValue(left.footprint), freshValue(right.footprint))
        if byFootprint != .orderedSame { return byFootprint == .orderedAscending }
        let byTitle = left.title.localizedStandardCompare(right.title)
        if byTitle != .orderedSame { return byTitle == .orderedAscending }
        return String(describing: left.id) < String(describing: right.id)
    }

    private static func freshValue<Value>(_ reading: MetricReading<Value>) -> Value? {
        reading.hasFreshValue ? reading.value : nil
    }

    private static func compareDescending<Value: Comparable>(_ left: Value?, _ right: Value?) -> ComparisonResult {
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

extension WorkloadGroupID {
    var symbolName: String {
        switch self {
        case .tool(let family): return family.symbolName
        case .shared: return "square.stack.3d.up"
        case .unattributed: return "questionmark.circle"
        }
    }
}

enum WorkloadPaletteColor {
    static func color(for confidence: AttributionConfidence, palette: OverviewPalette) -> Color {
        switch confidence {
        case .exact: return palette.live
        case .inferred: return palette.accent
        case .shared: return palette.warning
        case .unknown: return palette.textSecondary
        }
    }
}

struct AttributionConfidenceBadge: View {
    let confidence: AttributionConfidence
    let palette: OverviewPalette

    var body: some View {
        Text(confidence.rawValue)
            .font(.macPulse(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(WorkloadPaletteColor.color(for: confidence, palette: palette))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(WorkloadPaletteColor.color(for: confidence, palette: palette).opacity(0.13))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(WorkloadPaletteColor.color(for: confidence, palette: palette).opacity(0.22), lineWidth: 1)
            )
            .help(confidence.detail)
            .accessibilityLabel("Evidence level \(confidence.rawValue): \(confidence.detail)")
    }
}

/// Ô CPU của workload/process, giữ format và trạng thái thiếu giống Overview.
struct WorkloadCPUValue: View {
    let reading: MetricReading<Double>
    let context: String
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
        .font(.macPulse(size: 12.5, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .help("\(context) · \(OverviewFormat.sampleDetails(reading))")
    }
}

struct WorkloadFootprintValue: View {
    let reading: MetricReading<UInt64>
    let context: String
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
        .font(.macPulse(size: 12.5, weight: .semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .help("\(context) · \(OverviewFormat.sampleDetails(reading))")
    }
}

struct WorkloadCoverageLabel: View {
    let label: String
    let measured: Int
    let total: Int
    let palette: OverviewPalette

    var body: some View {
        let complete = total > 0 && measured == total
        Text("\(label) \(measured)/\(total)")
            .font(.macPulse(size: 10, weight: .medium, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(complete ? palette.textTertiary : palette.warning)
            .lineLimit(1)
            .help("Coverage \(label): \(measured)/\(total) members with fresh readings; missing or stale members are excluded from the total.")
    }
}

struct WorkloadMetricColumns: View {
    let cpu: MetricReading<Double>
    let footprint: MetricReading<UInt64>
    let coverage: WorkloadCoverage
    let context: String
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        HStack(spacing: mode.isWide ? 14 : 10) {
            VStack(alignment: .trailing, spacing: 2) {
                WorkloadCPUValue(reading: cpu, context: context, palette: palette)
                WorkloadCoverageLabel(
                    label: "CPU", measured: coverage.measuredCPU, total: coverage.total, palette: palette
                )
            }
            .frame(width: mode.isWide ? 92 : 78, alignment: .trailing)

            VStack(alignment: .trailing, spacing: 2) {
                WorkloadFootprintValue(reading: footprint, context: context, palette: palette)
                WorkloadCoverageLabel(
                    label: "Footprint", measured: coverage.measuredFootprint, total: coverage.total, palette: palette
                )
            }
            .frame(width: mode.isWide ? 116 : 98, alignment: .trailing)
        }
    }
}
