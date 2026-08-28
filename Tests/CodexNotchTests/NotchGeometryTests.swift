import CoreGraphics
import Testing
@testable import CodexNotch

struct NotchGeometryTests {
    @Test
    func usesThePhysicalNotchGapAndKeepsTheTopEdgeAnchored() {
        let geometry = NotchGeometry(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            leftAuxiliaryFrame: CGRect(x: 0, y: 950, width: 663, height: 32),
            rightAuxiliaryFrame: CGRect(x: 848, y: 950, width: 664, height: 32)
        )

        #expect(geometry.physicalNotchFrame == CGRect(x: 663, y: 950, width: 185, height: 32))
        #expect(geometry.collapsedFrame == CGRect(x: 689, y: 964, width: 133, height: 18))
        #expect(geometry.wideStripFrame == CGRect(x: 396, y: 950, width: 720, height: 32))
        #expect(geometry.expandedFrame == CGRect(x: 396, y: 830, width: 720, height: 152))
        #expect(geometry.collapsedFrame.maxY == geometry.expandedFrame.maxY)
    }

    @Test
    func constrainsTheExpandedPanelToANarrowScreen() {
        let geometry = NotchGeometry(
            screenFrame: CGRect(x: 100, y: 0, width: 600, height: 800),
            leftAuxiliaryFrame: nil,
            rightAuxiliaryFrame: nil
        )

        #expect(geometry.expandedFrame.width == 568)
        #expect(geometry.expandedFrame.minX == 116)
        #expect(geometry.expandedFrame.maxX == 684)
    }
}

struct PanelPhaseTests {
    @Test
    func onlyTheCollapsedSurfaceIsTransparent() {
        #expect(PanelPhase.collapsed.surfaceOpacity == 0)
        #expect(PanelPhase.opening.surfaceOpacity == 1)
        #expect(PanelPhase.expanded.surfaceOpacity == 1)
        #expect(PanelPhase.closing.surfaceOpacity == 1)
    }
}
