import AppKit
import Combine
import Sparkle
import SwiftUI

@main
struct MacPulseApp: App {
    @State private var model = OverviewModel()
    // Sparkle giữ đối tượng sống cả vòng đời app; không khởi động khi
    // chạy dưới test host để test không chạm mạng/không hiện UI cập nhật.
    @State private var updaterController: SPUStandardUpdaterController = MacPulseApp.makeUpdaterController()

    private static func makeUpdaterController() -> SPUStandardUpdaterController {
        let startUpdater = ProcessInfo.processInfo.environment["XCTestBundlePath"] == nil
        return SPUStandardUpdaterController(
            startingUpdater: startUpdater,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
    }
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
            MenuBarContent(model: model, updaterController: updaterController)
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
