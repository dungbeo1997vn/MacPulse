import SwiftUI

/// Màn Overview: chọn layout rộng/compact theo bề rộng thực của cửa sổ.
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
                if mode == .wide {
                    SidebarView(snapshot: model.snapshot, palette: palette)
                        .frame(width: mode.sidebarWidth)
                    Rectangle()
                        .fill(palette.border)
                        .frame(width: 1)
                }
                VStack(spacing: 0) {
                    if mode == .compact {
                        CompactHeaderView(snapshot: model.snapshot, palette: palette)
                        Rectangle()
                            .fill(palette.border)
                            .frame(height: 1)
                    }
                    OverviewContentView(model: model, mode: mode, palette: palette)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .background(palette.canvas)
        }
        .background(palette.canvas)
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
            self = system.pressure.hasFreshValue && system.swapUsed.hasFreshValue ? .live : .partial
        case .unavailable(let reason):
            self = reason == .warmingUp ? .warmingUp : .partial
        case .stale:
            self = .partial
        }
    }

    var label: String {
        switch self {
        case .starting:
            return "Đang khởi động"
        case .warmingUp:
            return "Đang làm nóng"
        case .live:
            return "Đang cập nhật"
        case .partial:
            return "Dữ liệu một phần"
        }
    }
}

struct StatusPill: View {
    let snapshot: OverviewSnapshot?
    let palette: OverviewPalette

    @ViewBuilder
    var body: some View {
        let status = OverviewStatus(snapshot: snapshot)
        HStack(spacing: 7) {
            Circle()
                .fill(dotColor(for: status))
                .frame(width: 7, height: 7)
            Text(status.label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
            if let sampledAt = snapshot?.system?.sampledAt {
                Text("·")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
                Text(OverviewFormat.time(sampledAt))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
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
            return "\(status.label), cập nhật lúc \(OverviewFormat.time(sampledAt))"
        }
        return status.label
    }
}

/// Dấu hiệu ứng dụng ở sidebar và header compact.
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
                .font(.system(size: size * 0.48, weight: .bold))
                .foregroundStyle(palette.markForeground)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Sidebar dọc của bản rộng. Chỉ có Overview là mục đang tồn tại ở M1;
/// các mục Workloads/Alerts/Settings chưa được dựng nên không hiện nút inert.
struct SidebarView: View {
    let snapshot: OverviewSnapshot?
    let palette: OverviewPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                AppMark(palette: palette, size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("MacPulse")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    Text("System monitor")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textTertiary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 22)

            Text("ĐIỀU HƯỚNG")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(palette.textTertiary)
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 8)

            HStack(spacing: 10) {
                Image(systemName: "rectangle.3.group")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 18)
                    .foregroundStyle(palette.accent)
                Text("Overview")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(palette.accentSoft)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(palette.accent.opacity(0.22), lineWidth: 1)
            )
            .padding(.horizontal, 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Overview, mục hiện tại")
            .accessibilityAddTraits(.isSelected)

            Spacer(minLength: 16)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(palette.live)
                        .frame(width: 6, height: 6)
                    Text("Cập nhật mỗi 2 giây")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text("Dữ liệu cục bộ, chỉ đọc")
                        .font(.system(size: 11))
                }
                .foregroundStyle(palette.textTertiary)

                Text(appCountText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textTertiary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.sidebar)
    }

    private var appCountText: String {
        if let count = snapshot?.apps?.count {
            return "\(count) ứng dụng GUI"
        }
        return "Đang quét ứng dụng"
    }
}

/// Bản compact bỏ sidebar dọc, thay bằng header ngang gọn.
struct CompactHeaderView: View {
    let snapshot: OverviewSnapshot?
    let palette: OverviewPalette

    var body: some View {
        HStack(spacing: 10) {
            AppMark(palette: palette, size: 26)
            Text("MacPulse")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Image(systemName: "rectangle.3.group")
                    .font(.system(size: 11.5, weight: .semibold))
                Text("Overview")
                    .font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(palette.accent)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(Capsule(style: .continuous).fill(palette.accentSoft))
            .overlay(Capsule(style: .continuous).strokeBorder(palette.accent.opacity(0.22), lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Overview, mục hiện tại")
            .accessibilityAddTraits(.isSelected)
            StatusPill(snapshot: snapshot, palette: palette)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(palette.sidebar)
    }
}

/// Nội dung chính của Overview: tiêu đề (bản rộng), hai thẻ metric và bảng app.
struct OverviewContentView: View {
    let model: OverviewModel
    let mode: OverviewLayoutMode
    let palette: OverviewPalette

    var body: some View {
        VStack(alignment: .leading, spacing: mode == .wide ? 20 : 14) {
            if mode == .wide {
                OverviewTitleRow(snapshot: model.snapshot, palette: palette)
            }
            MetricCardsRow(snapshot: model.snapshot, mode: mode, palette: palette)
            AppListSection(model: model, mode: mode, palette: palette)
        }
        .padding(.horizontal, mode == .wide ? 28 : 20)
        .padding(.top, mode == .wide ? 24 : 16)
        .padding(.bottom, mode == .wide ? 20 : 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.canvas)
    }
}

struct OverviewTitleRow: View {
    let snapshot: OverviewSnapshot?
    let palette: OverviewPalette

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Overview")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Text("Ứng dụng GUI đang chạy, CPU toàn máy và footprint tiến trình chính")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 12)
            StatusPill(snapshot: snapshot, palette: palette)
        }
    }
}
