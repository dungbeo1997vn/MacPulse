#if DEBUG
import SwiftUI

#Preview("Workloads wide · populated, expanded") {
    let model = OverviewModel.preview(snapshot: M3PreviewFixtures.overviewSnapshot)
    model.section = .workloads
    return OverviewView(model: model)
        .frame(width: 1240, height: 820)
}

#Preview("Workloads compact · populated, expanded") {
    let model = OverviewModel.preview(snapshot: M3PreviewFixtures.overviewSnapshot)
    model.section = .workloads
    return OverviewView(model: model)
        .frame(width: 680, height: 704)
}

#Preview("Workloads wide · Xcode + Shared expanded") {
    let model = OverviewModel.preview(snapshot: M3PreviewFixtures.overviewSnapshot)
    let palette = OverviewPalette(scheme: .dark)
    return WorkloadsContentView(
        model: model,
        mode: .wide,
        palette: palette,
        initiallyExpanded: [.tool(.xcode), .shared]
    )
    .frame(width: 1024, height: 760)
    .background(palette.canvas)
}

#Preview("Workloads compact · partial, denied + stale") {
    let model = OverviewModel.preview(snapshot: M3PreviewFixtures.partialOverviewSnapshot)
    let palette = OverviewPalette(scheme: .dark)
    return WorkloadsContentView(
        model: model,
        mode: .compact,
        palette: palette,
        initiallyExpanded: [.tool(.xcode), .tool(.codex)]
    )
    .frame(width: 680, height: 704)
    .background(palette.canvas)
}

#Preview("Workloads · scanning") {
    let model = OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot)
    let palette = OverviewPalette(scheme: .dark)
    return WorkloadsContentView(model: model, mode: .compact, palette: palette)
        .frame(width: 680, height: 704)
        .background(palette.canvas)
}

#Preview("Workloads · no matching processes") {
    let base = M1PreviewFixtures.populatedSnapshot
    let snapshot = OverviewSnapshot(
        system: base.system,
        reference: base.reference,
        apps: base.apps,
        appsSampledAt: base.appsSampledAt,
        workloads: M3PreviewFixtures.emptyWorkloads,
        workloadsSampledAt: base.appsSampledAt
    )
    let palette = OverviewPalette(scheme: .light)
    return WorkloadsContentView(model: OverviewModel.preview(snapshot: snapshot), mode: .wide, palette: palette)
        .frame(width: 1024, height: 760)
        .background(palette.canvas)
        .preferredColorScheme(.light)
}

#Preview("Overview wide · top workloads") {
    OverviewView(model: OverviewModel.preview(snapshot: M3PreviewFixtures.overviewSnapshot))
        .frame(width: 1240, height: 820)
}

#Preview("Overview compact · top workloads") {
    OverviewView(
        model: OverviewModel.preview(
            snapshot: M3PreviewFixtures.overviewSnapshot,
            forceQuit: M3PreviewFixtures.allowedForceQuitService
        )
    )
    .frame(width: 680, height: 704)
}

#Preview("Overview small · top workloads") {
    OverviewView(model: OverviewModel.preview(snapshot: M3PreviewFixtures.overviewSnapshot))
        .frame(width: 380, height: 560)
}

#Preview("Overview ultra-small · top workload") {
    OverviewView(model: OverviewModel.preview(snapshot: M3PreviewFixtures.overviewSnapshot))
        .frame(width: 280, height: 256)
}

#Preview("Force Quit · confirmation") {
    ForceQuitPreviewHost(prompt: .confirm(M3PreviewFixtures.forceQuitTarget))
        .frame(width: 680, height: 704)
}

#Preview("Force Quit · refused outcome") {
    ForceQuitPreviewHost(
        prompt: .outcome(
            .refused("macOS refused the force quit request for Xcode."),
            M3PreviewFixtures.forceQuitTarget
        )
    )
    .frame(width: 680, height: 704)
}

private struct ForceQuitPreviewHost: View {
    let palette: OverviewPalette
    @State private var prompt: ForceQuitPrompt?

    init(prompt: ForceQuitPrompt) {
        _prompt = State(initialValue: prompt)
        palette = OverviewPalette(scheme: .dark)
    }

    var body: some View {
        OverviewView(
            model: OverviewModel.preview(
                snapshot: M3PreviewFixtures.overviewSnapshot,
                forceQuit: M3PreviewFixtures.allowedForceQuitService
            )
        )
        .forceQuitAlert(prompt: $prompt) { _ in }
    }
}
#endif
