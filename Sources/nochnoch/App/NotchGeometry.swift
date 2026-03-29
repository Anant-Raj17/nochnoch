import AppKit
import Foundation

struct NotchGeometry {
    let screen: NSScreen

    var screenFrame: CGRect { screen.frame }
    var safeAreaInsets: NSEdgeInsets { screen.safeAreaInsets }
    var leftAuxiliaryArea: CGRect? { screen.auxiliaryTopLeftArea }
    var rightAuxiliaryArea: CGRect? { screen.auxiliaryTopRightArea }
    var menuBarHeight: CGFloat { screenFrame.maxY - screen.visibleFrame.maxY }

    var hasHardwareNotch: Bool {
        notchRect != nil && safeAreaInsets.top > 0
    }

    var notchRect: CGRect? {
        guard
            let leftAuxiliaryArea,
            let rightAuxiliaryArea,
            leftAuxiliaryArea.maxX < rightAuxiliaryArea.minX
        else {
            return nil
        }

        let minY = min(leftAuxiliaryArea.minY, rightAuxiliaryArea.minY)
        let height = max(leftAuxiliaryArea.height, rightAuxiliaryArea.height)

        return CGRect(
            x: leftAuxiliaryArea.maxX,
            y: minY,
            width: rightAuxiliaryArea.minX - leftAuxiliaryArea.maxX,
            height: height
        )
    }

    var anchorX: CGFloat {
        notchRect?.midX ?? screenFrame.midX
    }

    var closedSize: CGSize {
        let height = max(
            hasHardwareNotch ? safeAreaInsets.top : menuBarHeight,
            28
        )

        if let leftWidth = leftAuxiliaryArea?.width,
           let rightWidth = rightAuxiliaryArea?.width {
            let measuredWidth = screenFrame.width - leftWidth - rightWidth + 4
            return CGSize(width: max(measuredWidth, 160), height: height)
        }

        return CGSize(width: 220, height: height)
    }

    func overlayFrame(size: CGSize) -> CGRect {
        let minMargin: CGFloat = 12
        let desiredX = anchorX - (size.width / 2)
        let clampedX = min(
            max(screenFrame.minX + minMargin, desiredX),
            screenFrame.maxX - size.width - minMargin
        )

        return CGRect(
            x: clampedX,
            y: screenFrame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }
}
