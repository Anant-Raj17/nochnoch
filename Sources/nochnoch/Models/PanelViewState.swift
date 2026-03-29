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

    private var isHoveringWindow = false
    private var isEditing = false
    private var openTask: Task<Void, Never>?
    private var closeTask: Task<Void, Never>?

    let expandedSize = CGSize(width: 420, height: 500)
    let expandedComposerSize = CGSize(width: 420, height: 560)
    private let openDelay: Duration = .milliseconds(180)
    private let closeDelay: Duration = .milliseconds(220)

    deinit {
        openTask?.cancel()
        closeTask?.cancel()
    }

    var isExpanded: Bool {
        mode != .closed
    }

    func currentPanelSize(closedSize: CGSize) -> CGSize {
        isExpanded ? (isComposerVisible ? expandedComposerSize : expandedSize) : closedSize
    }

    func setHoveringWindow(_ isHovering: Bool) {
        guard isHoveringWindow != isHovering else { return }
        isHoveringWindow = isHovering

        if isHovering {
            expandForInteraction(immediate: false)
        } else {
            collapseIfNeeded(immediate: false)
        }
    }

    func togglePin() {
        isPinned.toggle()

        if isPinned {
            expandForInteraction(immediate: true)
        } else {
            collapseIfNeeded(immediate: false)
        }
    }

    func setComposerVisible(_ isVisible: Bool) {
        isComposerVisible = isVisible

        if isVisible {
            expandForInteraction(immediate: true)
        } else {
            isEditing = false
            collapseIfNeeded(immediate: false)
        }
    }

    func setEditing(_ isEditing: Bool) {
        self.isEditing = isEditing

        if isEditing {
            expandForInteraction(immediate: true)
        } else {
            collapseIfNeeded(immediate: false)
        }
    }

    private var shouldRemainVisible: Bool {
        isHoveringWindow || isPinned || isComposerVisible || isEditing
    }

    private func expandForInteraction(immediate: Bool) {
        closeTask?.cancel()
        closeTask = nil

        guard mode == .closed, !immediate else {
            setExpandedMode()
            return
        }

        openTask?.cancel()
        openTask = Task { [weak self] in
            try? await Task.sleep(for: openDelay)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                guard let self, self.shouldRemainVisible else { return }
                self.setExpandedMode()
            }
        }
    }

    private func collapseIfNeeded(immediate: Bool) {
        openTask?.cancel()
        openTask = nil

        guard !shouldRemainVisible else {
            setExpandedMode()
            return
        }

        guard !immediate else {
            setMode(.closed)
            return
        }

        closeTask?.cancel()
        closeTask = Task { [weak self] in
            try? await Task.sleep(for: closeDelay)
            guard !Task.isCancelled else { return }

            await MainActor.run {
                guard let self, !self.shouldRemainVisible else { return }
                self.setMode(.closed)
            }
        }
    }

    private func setExpandedMode() {
        openTask?.cancel()
        openTask = nil
        setMode(isPinned ? .pinned : .expanded)
    }

    private func setMode(_ newMode: PanelMode) {
        if mode != newMode {
            mode = newMode
        }
    }
}
