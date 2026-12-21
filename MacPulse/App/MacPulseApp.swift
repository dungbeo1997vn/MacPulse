import AppKit
import Combine
import SwiftUI

@main
struct MacPulseApp: App {
    @State private var model = OverviewModel()

    var body: some Scene {
        Window("MacPulse", id: "main") {
            OverviewView(model: model)
                .frame(
                    minWidth: OverviewLayoutMode.minimumWindowWidth,
                    idealWidth: OverviewLayoutMode.defaultWindowWidth,
                    minHeight: OverviewLayoutMode.minimumWindowHeight,
                    idealHeight: OverviewLayoutMode.defaultWindowHeight
                )
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)) { _ in
                    model.setSleeping(true)
                }
                .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in
                    model.setSleeping(false)
                }
                .task(id: model.samplingGeneration) { [generation = model.samplingGeneration] in
                    await model.run(generation: generation)
                }
        }
        .defaultSize(
            width: OverviewLayoutMode.defaultWindowWidth,
            height: OverviewLayoutMode.defaultWindowHeight
        )
        .windowResizability(.contentMinSize)
    }
}
