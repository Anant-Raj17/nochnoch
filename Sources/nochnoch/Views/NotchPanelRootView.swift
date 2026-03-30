import SwiftData
import SwiftUI

struct NotchPanelRootView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var panelState: PanelViewState
    @EnvironmentObject private var weekState: WeekViewState
    @EnvironmentObject private var workflow: TaskWorkflowController
    @Query(sort: \TaskItem.createdAt, order: .forward) private var tasks: [TaskItem]

    @State private var composerText = ""
    @State private var hoverTask: Task<Void, Never>?
    @State private var isHovering = false
    @FocusState private var composerFocused: Bool

    let hasHardwareNotch: Bool

    private let weekCalendar = WeekCalendar()
    private let hoverOpenDelay: Duration = .milliseconds(180)
    private let hoverCloseDelay: Duration = .milliseconds(100)

    private var tasksForSelectedDay: [TaskItem] {
        tasks.filter { weekCalendar.isSameDay($0.assignedDay, weekState.selectedDay) }
    }

    private var pendingTasks: [TaskItem] {
        tasksForSelectedDay.filter { $0.status == .pending }
    }

    private var completedTasks: [TaskItem] {
        tasksForSelectedDay.filter { $0.status == .completed }
    }

    var body: some View {
        surface
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ReliableHoverRegion(onHoverChanged: handleHover))
        .onChange(of: composerFocused) { _, isFocused in
            panelState.setEditing(isFocused)
        }
        .onChange(of: panelState.mode) { _, mode in
            if mode == .closed && isHovering {
                isHovering = false
            }
        }
        .onDisappear {
            hoverTask?.cancel()
            hoverTask = nil
        }
        .task {
            weekState.refresh()
            await workflow.refreshAvailability()
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: panelState.mode)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: panelState.isComposerVisible)
    }

    private var surface: some View {
        ZStack(alignment: .top) {
            Group {
                if panelState.isExpanded {
                    backgroundStyle
                } else {
                    Color.black
                }
            }

            if panelState.isExpanded {
                VStack(spacing: 14) {
                    header
                    WeekStripView(
                        weekDays: weekState.weekDays,
                        selectedDay: weekState.selectedDay,
                        today: weekState.today,
                        onSelect: weekState.select(_:))

                    if !workflow.availability.isAvailable {
                        availabilityBanner
                    }

                    taskSections
                    composer
                }
                .padding(.top, hasHardwareNotch ? 18 : 16)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
        .compositingGroup()
        .clipShape(NotchSurfaceShape(hasHardwareNotch: hasHardwareNotch, isExpanded: panelState.isExpanded))
    }

    private func handleHover(_ hovering: Bool) {
        hoverTask?.cancel()

        if hovering {
            isHovering = true

            guard panelState.mode == .closed else { return }

            let delay = hoverOpenDelay
            hoverTask = Task {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }

                await MainActor.run {
                    guard isHovering, panelState.mode == .closed else { return }
                    panelState.openForHover()
                }
            }
        } else {
            let delay = hoverCloseDelay
            hoverTask = Task {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }

                await MainActor.run {
                    if panelState.isPointerInsideOverlay?() ?? false {
                        isHovering = true
                        return
                    }

                    isHovering = false
                    panelState.closeForHoverExit()
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("NochNoch")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(weekState.selectedDay, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.62))
            }

            Spacer()

            Button {
                panelState.togglePin()
            } label: {
                Image(systemName: panelState.mode == .pinned ? "pin.fill" : "pin")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 30, height: 30)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var availabilityBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.yellow.opacity(0.9))

            Text(workflow.availability.message)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var taskSections: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                taskSection(
                    title: "To do",
                    count: pendingTasks.count,
                    emptyMessage: "No tasks for this day yet.",
                    tasks: pendingTasks
                )

                if !completedTasks.isEmpty {
                    taskSection(
                        title: "Done",
                        count: completedTasks.count,
                        emptyMessage: "",
                        tasks: completedTasks
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 4)
        }
        .layoutPriority(1)
    }

    private func taskSection(title: String, count: Int, emptyMessage: String, tasks: [TaskItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
            }

            if tasks.isEmpty {
                Text(emptyMessage)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.42))
                    .padding(.top, 4)
            } else {
                ForEach(tasks) { task in
                    TaskRowView(
                        task: task,
                        onToggleCompletion: {
                            workflow.toggleCompletion(for: task, in: modelContext)
                        },
                        onApplySuggestion: {
                            workflow.applySuggestion(for: task, in: modelContext)
                        },
                        onDiscardSuggestion: {
                            workflow.discardSuggestion(for: task, in: modelContext)
                        }
                    )
                }
            }
        }
    }

    private var composer: some View {
        VStack(spacing: 10) {
            if panelState.isComposerVisible {
                VStack(spacing: 10) {
                    TextEditor(text: $composerText)
                        .focused($composerFocused)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white)
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .frame(minHeight: 74, maxHeight: 92)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack {
                        Button("Cancel") {
                            composerText = ""
                            composerFocused = false
                            panelState.setComposerVisible(false)
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))

                        Spacer()

                        Button {
                            Task {
                                await workflow.addTask(
                                    rawText: composerText,
                                    selectedDay: weekState.selectedDay,
                                    visibleWeek: weekState.weekDays,
                                    context: modelContext
                                )
                                composerText = ""
                                composerFocused = false
                                panelState.setComposerVisible(false)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if workflow.isSubmitting {
                                    ProgressView()
                                        .progressViewStyle(.circular)
                                        .tint(.black)
                                }
                                Text("Add Task")
                            }
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(workflow.isSubmitting || composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            } else {
                Button {
                    panelState.setComposerVisible(true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        composerFocused = true
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .bold))
                        Text("Add task")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var backgroundStyle: some View {
        LinearGradient(
            colors: [
                Color(red: 0.035, green: 0.035, blue: 0.04),
                Color(red: 0.01, green: 0.01, blue: 0.015),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

private struct ReliableHoverRegion: NSViewRepresentable {
    let onHoverChanged: (Bool) -> Void

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.onHoverChanged = onHoverChanged
        return view
    }

    func updateNSView(_ nsView: TrackingView, context: Context) {
        nsView.onHoverChanged = onHoverChanged
        DispatchQueue.main.async {
            nsView.refreshPointerState()
        }
    }
}

private final class TrackingView: NSView {
    var onHoverChanged: ((Bool) -> Void)?
    private var trackingAreaRef: NSTrackingArea?
    private var isInside = false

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
        refreshPointerState()
    }

    override func mouseEntered(with event: NSEvent) {
        setInside(true)
        super.mouseEntered(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        setInside(false)
        super.mouseExited(with: event)
    }

    func refreshPointerState() {
        guard let window else { return }
        let mouseLocation = window.mouseLocationOutsideOfEventStream
        let inside = bounds.contains(mouseLocation)
        setInside(inside)
    }

    private func setInside(_ inside: Bool) {
        guard isInside != inside else { return }
        isInside = inside
        onHoverChanged?(inside)
    }
}

private struct NotchSurfaceShape: Shape {
    let hasHardwareNotch: Bool
    let isExpanded: Bool

    private var topCornerRadius: CGFloat {
        if hasHardwareNotch {
            return isExpanded ? 19 : 6
        }

        return isExpanded ? 19 : 14
    }

    private var bottomCornerRadius: CGFloat {
        if hasHardwareNotch {
            return isExpanded ? 24 : 14
        }

        return isExpanded ? 24 : 14
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let topCornerRadius = min(self.topCornerRadius, rect.width / 2, rect.height)
        let bottomCornerRadius = min(self.bottomCornerRadius, rect.width / 2, rect.height)

        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topCornerRadius, y: rect.minY + topCornerRadius),
            control: CGPoint(x: rect.minX + topCornerRadius, y: rect.minY)
        )
        path.addLine(
            to: CGPoint(x: rect.minX + topCornerRadius, y: rect.maxY - bottomCornerRadius)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + topCornerRadius + bottomCornerRadius, y: rect.maxY),
            control: CGPoint(x: rect.minX + topCornerRadius, y: rect.maxY)
        )
        path.addLine(
            to: CGPoint(x: rect.maxX - topCornerRadius - bottomCornerRadius, y: rect.maxY)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - topCornerRadius, y: rect.maxY - bottomCornerRadius),
            control: CGPoint(x: rect.maxX - topCornerRadius, y: rect.maxY)
        )
        path.addLine(
            to: CGPoint(x: rect.maxX - topCornerRadius, y: rect.minY + topCornerRadius)
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - topCornerRadius, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        return path
    }
}
