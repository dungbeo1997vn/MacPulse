#if DEBUG
import SwiftUI

#Preview("Overview wide · 1240 × 820") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 1240, height: 820)
}

#Preview("Overview compact · 680 × 704") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 680, height: 704)
}

#Preview("Overview small · 380 × 560") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 380, height: 560)
}

#Preview("Overview ultra-small · 280 × 256") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 280, height: 256)
}

#Preview("Compact · warming up CPU") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.warmingUpSnapshot))
        .frame(width: 680, height: 704)
}

#Preview("Wide · light") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 1240, height: 820)
        .preferredColorScheme(.light)
}
#endif
