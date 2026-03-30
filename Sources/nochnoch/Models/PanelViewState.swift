import AppKit
import Combine
import Foundation

enum PanelMode: Equatable {
    case closed
    case expanded
    case pinned
}

@MainActor
final class PanelViewState: ObservableObject {
    @Published private(set) var mode: PanelMode = .closed
    @Published private(set) var isComposerVisible = false
    @Published private(set) var isPinned = false

    private var isEditing = false
    var isPointerInsideOverlay: (() -> Bool)?

    let expandedSize = CGSize(width: 420, height: 500)
    let expandedComposerSize = CGSize(width: 420, height: 560)

    var isExpanded: Bool {
        mode != .closed
    }

    func currentPanelSize(closedSize: CGSize) -> CGSize {
        isExpanded ? (isComposerVisible ? expandedComposerSize : expandedSize) : closedSize
    }

    var shouldSuppressHoverClose: Bool {
        isPinned || isComposerVisible || isEditing
    }

    func openForHover() {
        guard mode == .closed else { return }
        setMode(.expanded)
    }

    func closeForHoverExit() {
        guard mode == .expanded, !shouldSuppressHoverClose else { return }
        guard !(isPointerInsideOverlay?() ?? false) else { return }
        setMode(.closed)
    }

    func togglePin() {
        isPinned.toggle()

        if isPinned {
            setMode(.pinned)
        } else {
            reconcileMode()
        }
    }

    func setComposerVisible(_ isVisible: Bool) {
        isComposerVisible = isVisible

        if isVisible {
            setMode(isPinned ? .pinned : .expanded)
        } else {
            isEditing = false
            reconcileMode()
        }
    }

    func setEditing(_ isEditing: Bool) {
        self.isEditing = isEditing

        if isEditing {
            setMode(isPinned ? .pinned : .expanded)
        } else {
            reconcileMode()
        }
    }

    private func reconcileMode() {
        if isPinned {
            setMode(.pinned)
        } else if isComposerVisible || isEditing {
            setMode(.expanded)
        } else if mode != .closed {
            setMode(.closed)
        }
    }

    private func setMode(_ newMode: PanelMode) {
        if mode != newMode {
            mode = newMode
        }
    }
}
