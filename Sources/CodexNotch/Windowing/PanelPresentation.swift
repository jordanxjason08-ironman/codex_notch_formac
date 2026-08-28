import SwiftUI

enum PanelPhase: Equatable {
    case collapsed
    case opening
    case expanded
    case closing

    var surfaceOpacity: Double {
        self == .collapsed ? 0 : 1
    }
}

@MainActor
final class PanelPresentation: ObservableObject {
    @Published var phase: PanelPhase = .collapsed
    @Published var isContentVisible = false
    @Published var notchHeight: CGFloat

    init(notchHeight: CGFloat) {
        self.notchHeight = notchHeight
    }
}
