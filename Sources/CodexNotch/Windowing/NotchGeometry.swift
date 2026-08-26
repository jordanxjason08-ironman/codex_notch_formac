import AppKit

struct NotchGeometry: Equatable, Sendable {
    static let preferredExpandedWidth: CGFloat = 720
    static let preferredExpandedHeight: CGFloat = 152

    let screenFrame: CGRect
    let physicalNotchFrame: CGRect
    let collapsedFrame: CGRect
    let wideStripFrame: CGRect
    let expandedFrame: CGRect

    var notchHeight: CGFloat {
        physicalNotchFrame.height
    }

    init(
        screenFrame: CGRect,
        leftAuxiliaryFrame: CGRect?,
        rightAuxiliaryFrame: CGRect?,
        expandedWidth: CGFloat = preferredExpandedWidth,
        expandedHeight: CGFloat = preferredExpandedHeight
    ) {
        self.screenFrame = screenFrame

        let notchBounds: (minimumX: CGFloat, maximumX: CGFloat, height: CGFloat)
        if let leftAuxiliaryFrame,
           let rightAuxiliaryFrame,
           rightAuxiliaryFrame.minX > leftAuxiliaryFrame.maxX,
           leftAuxiliaryFrame.height > 0,
           rightAuxiliaryFrame.height > 0 {
            notchBounds = (
                leftAuxiliaryFrame.maxX,
                rightAuxiliaryFrame.minX,
                max(leftAuxiliaryFrame.height, rightAuxiliaryFrame.height)
            )
        } else {
            let fallbackWidth = min(184, screenFrame.width * 0.18)
            let fallbackHeight = min(32, max(24, screenFrame.height * 0.035))
            notchBounds = (
                screenFrame.midX - fallbackWidth / 2,
                screenFrame.midX + fallbackWidth / 2,
                fallbackHeight
            )
        }

        let notchHeight = min(44, max(24, notchBounds.height))
        let notchWidth = max(1, notchBounds.maximumX - notchBounds.minimumX)
        let physicalNotchFrame = CGRect(
            x: notchBounds.minimumX,
            y: screenFrame.maxY - notchHeight,
            width: notchWidth,
            height: notchHeight
        ).integral

        let horizontalInset = min(26, physicalNotchFrame.width * 0.18)
        let bottomInset = min(14, physicalNotchFrame.height * 0.44)
        let collapsedFrame = CGRect(
            x: physicalNotchFrame.minX + horizontalInset,
            y: physicalNotchFrame.minY + bottomInset,
            width: physicalNotchFrame.width - horizontalInset * 2,
            height: physicalNotchFrame.height - bottomInset
        ).integral

        let availableWidth = max(physicalNotchFrame.width, screenFrame.width - 32)
        let finalWidth = min(max(expandedWidth, physicalNotchFrame.width), availableWidth)
        let finalHeight = max(expandedHeight, physicalNotchFrame.height)
        let finalX = min(
            max(screenFrame.midX - finalWidth / 2, screenFrame.minX + 16),
            screenFrame.maxX - finalWidth - 16
        )

        let expandedFrame = CGRect(
            x: finalX,
            y: screenFrame.maxY - finalHeight,
            width: finalWidth,
            height: finalHeight
        ).integral

        self.physicalNotchFrame = physicalNotchFrame
        self.collapsedFrame = collapsedFrame
        self.wideStripFrame = CGRect(
            x: expandedFrame.minX,
            y: physicalNotchFrame.minY,
            width: expandedFrame.width,
            height: physicalNotchFrame.height
        ).integral
        self.expandedFrame = expandedFrame
    }

    @MainActor
    init(screen: NSScreen) {
        self.init(
            screenFrame: screen.frame,
            leftAuxiliaryFrame: screen.auxiliaryTopLeftArea,
            rightAuxiliaryFrame: screen.auxiliaryTopRightArea
        )
    }

    @MainActor
    static func preferredScreen() -> NSScreen? {
        NSScreen.screens.first(where: hasPhysicalNotch) ?? NSScreen.main ?? NSScreen.screens.first
    }

    @MainActor
    private static func hasPhysicalNotch(_ screen: NSScreen) -> Bool {
        guard
            let left = screen.auxiliaryTopLeftArea,
            let right = screen.auxiliaryTopRightArea
        else {
            return false
        }

        return right.minX - left.maxX > 24 && left.height > 0 && right.height > 0
    }
}
