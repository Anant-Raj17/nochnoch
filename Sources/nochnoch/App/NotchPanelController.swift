import AppKit
import Combine
import SwiftUI

@MainActor
final class NotchPanelController {
    private let coordinator: AppCoordinator
    private let panel: NotchOverlayPanel
    private let hostingView: FirstMouseHostingView<AnyView>
    private var cancellables = Set<AnyCancellable>()

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.panel = NotchOverlayPanel(
            contentRect: .zero,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        self.hostingView = FirstMouseHostingView(rootView: AnyView(EmptyView()))

        configurePanel()
        bindState()
        bindScreenUpdates()
    }

    func showPanel() {
        refreshPresentation(animated: false)
        panel.orderFrontRegardless()
    }

    private func bindState() {
        coordinator.panelState.$mode
            .sink { [weak self] _ in
                self?.refreshPresentation(animated: true)
            }
            .store(in: &cancellables)

        coordinator.panelState.$isComposerVisible
            .removeDuplicates()
            .sink { [weak self] isComposerVisible in
                self?.refreshPresentation(animated: true)
                if isComposerVisible {
                    self?.panel.makeKeyAndOrderFront(nil)
                }
            }
            .store(in: &cancellables)
    }

    private func bindScreenUpdates() {
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                self?.refreshPresentation(animated: false)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSWorkspace.activeSpaceDidChangeNotification)
            .sink { [weak self] _ in
                self?.refreshPresentation(animated: false)
            }
            .store(in: &cancellables)
    }

    private func refreshPresentation(animated: Bool) {
        guard let geometry = currentGeometryForActiveScreen() else {
            panel.orderOut(nil)
            return
        }

        let size = coordinator.panelState.currentPanelSize(closedSize: geometry.closedSize)
        let frame = geometry.overlayFrame(size: size)

        panel.canBecomeInteractive = coordinator.panelState.isExpanded
        hostingView.rootView = AnyView(makeRootView(geometry: geometry))
        hostingView.frame = CGRect(origin: .zero, size: size)

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
        }

        panel.orderFrontRegardless()
    }

    private func configurePanel() {
        panel.isFloatingPanel = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = false
        panel.animationBehavior = .none
        panel.becomesKeyOnlyIfNeeded = true
        panel.acceptsMouseMovedEvents = true

        hostingView.onHoverChanged = { [weak coordinator] isHovering in
            coordinator?.panelState.setHoveringWindow(isHovering)
        }

        panel.contentView = hostingView
    }

    private func makeRootView(geometry: NotchGeometry) -> some View {
        NotchPanelRootView(hasHardwareNotch: geometry.hasHardwareNotch)
            .environmentObject(coordinator.panelState)
            .environmentObject(coordinator.weekState)
            .environmentObject(coordinator.workflow)
            .modelContainer(coordinator.modelContainer)
    }

    private func currentGeometryForActiveScreen() -> NotchGeometry? {
        guard let screen = activeScreen() else { return nil }
        return NotchGeometry(screen: screen)
    }

    private func activeScreen() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        if let screenUnderMouse = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) {
            return screenUnderMouse
        }

        if let main = NSScreen.main {
            return main
        }

        return NSScreen.screens.first
    }
}

private final class NotchOverlayPanel: NSPanel {
    var canBecomeInteractive = false

    override var canBecomeKey: Bool { canBecomeInteractive }
    override var canBecomeMain: Bool { canBecomeInteractive }
}

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    var onHoverChanged: ((Bool) -> Void)?
    private var trackingAreaRef: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()

        if let trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }

        let trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
        trackingAreaRef = trackingArea
    }

    override func mouseEntered(with event: NSEvent) {
        onHoverChanged?(true)
        super.mouseEntered(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        onHoverChanged?(false)
        super.mouseExited(with: event)
    }
}
