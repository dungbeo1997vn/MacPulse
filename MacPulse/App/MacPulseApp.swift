import AppKit
import Combine
import SwiftUI

@main
struct MacPulseApp: App {
    @State private var model = OverviewModel()
    @Environment(\.scenePhase) private var scenePhase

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
                .onChange(of: scenePhase) { _, phase in
                    model.setBackgrounded(phase != .active)
                }
        }
        .defaultSize(
            width: OverviewLayoutMode.defaultWindowWidth,
            height: OverviewLayoutMode.defaultWindowHeight
        )
        .windowResizability(.contentMinSize)

        // Menu bar luôn hiện khi app chạy; vòng lấy mẫu gắn vào label ở đây
        // để vẫn cập nhật kể cả khi cửa sổ chính đã đóng.
        MenuBarExtra {
            MenuBarContent(model: model)
        } label: {
            MenuBarLabel(model: model)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                    model.setBackgrounded(true)
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    model.setBackgrounded(false)
                }
                .task(id: model.samplingGeneration) { [generation = model.samplingGeneration] in
                    await model.run(generation: generation)
                }
        }
        .menuBarExtraStyle(.window)
    }
}
