#if DEBUG
import SwiftUI

#Preview("Overview rộng · 1240 × 820") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 1240, height: 820)
}

#Preview("Overview compact · 680 × 704") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 680, height: 704)
}

#Preview("Compact · đang làm nóng CPU") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.warmingUpSnapshot))
        .frame(width: 680, height: 704)
}

#Preview("Rộng · light") {
    OverviewView(model: OverviewModel.preview(snapshot: M1PreviewFixtures.populatedSnapshot))
        .frame(width: 1240, height: 820)
        .preferredColorScheme(.light)
}
#endif
