import AppKit
import Combine
import SwiftUI

@MainActor
final class NotchPanelController {
    private let coordinator: AppCoordinator
    private let panel: NotchOverlayPanel
    private let hostingView: FirstMouseHostingView<AnyView>
    private var cancellables = Set<AnyCancellable>()
    private var lastHasHardwareNotch: Bool?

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
        coordinator.panelState.isPointerInsideOverlay = { [weak self] in
            self?.isPointerInsideHoverZone() ?? false
        }
        hostingView.rootView = AnyView(makeRootView(hasHardwareNotch: false))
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
        if lastHasHardwareNotch != geometry.hasHardwareNotch {
            hostingView.rootView = AnyView(makeRootView(hasHardwareNotch: geometry.hasHardwareNotch))
            lastHasHardwareNotch = geometry.hasHardwareNotch
        }
        panel.setFrame(frame, display: true)
        hostingView.frame = CGRect(origin: .zero, size: frame.size)

        panel.orderFrontRegardless()
    }

    private func configurePanel() {
        hostingView.autoresizingMask = [.width, .height]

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

        panel.contentView = hostingView
    }

    private func makeRootView(hasHardwareNotch: Bool) -> some View {
        NotchPanelRootView(hasHardwareNotch: hasHardwareNotch)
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

    private func isPointerInsideHoverZone() -> Bool {
        let pointer = NSEvent.mouseLocation

        var expandedZone = panel.frame.insetBy(dx: -18, dy: -18)
        expandedZone.size.height += 18

        if NSMouseInRect(pointer, expandedZone, false) {
            return true
        }

        guard let geometry = currentGeometryForActiveScreen() else {
            return false
        }

        let closedFrame = geometry.overlayFrame(size: geometry.closedSize).insetBy(dx: -12, dy: -10)
        return NSMouseInRect(pointer, closedFrame, false)
    }
}

private final class NotchOverlayPanel: NSPanel {
    var canBecomeInteractive = false

    override var canBecomeKey: Bool { canBecomeInteractive }
    override var canBecomeMain: Bool { canBecomeInteractive }
}

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: NSView.noIntrinsicMetric)
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}
