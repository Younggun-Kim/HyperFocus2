import SwiftUI
import WidgetKit

@main
struct HyperFocusWidgetBundle: WidgetBundle {
    var body: some Widget {
        FocusWidget()
        FocusLiveActivity()
    }
}
