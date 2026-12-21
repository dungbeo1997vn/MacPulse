#if DEBUG
import SwiftUI

#Preview("Alerts wide · populated") {
    let model = M4PreviewFixtures.previewModel
    model.section = .alerts
    return OverviewView(model: model)
        .frame(width: 1240, height: 820)
}

#Preview("Alerts compact · populated") {
    let model = M4PreviewFixtures.previewModel
    model.section = .alerts
    return OverviewView(model: model)
        .frame(width: 680, height: 704)
}

#Preview("Alerts · empty") {
    let model = OverviewModel.preview(
        snapshot: M1PreviewFixtures.populatedSnapshot,
        monitorSettings: MonitorSettings()
    )
    model.section = .alerts
    return OverviewView(model: model)
        .frame(width: 1240, height: 820)
}

#Preview("Settings wide") {
    let model = M4PreviewFixtures.previewModel
    model.section = .settings
    return OverviewView(model: model)
        .frame(width: 1240, height: 820)
}

#Preview("Settings compact") {
    let model = M4PreviewFixtures.previewModel
    model.section = .settings
    return OverviewView(model: model)
        .frame(width: 680, height: 704)
}

#Preview("Overview wide · chart + alert banner") {
    OverviewView(model: M4PreviewFixtures.previewModel)
        .frame(width: 1240, height: 820)
}
#endif
