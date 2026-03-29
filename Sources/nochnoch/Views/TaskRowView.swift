import SwiftUI

struct TaskRowView: View {
    let task: TaskItem
    let onToggleCompletion: () -> Void
    let onApplySuggestion: () -> Void
    let onDiscardSuggestion: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Button(action: onToggleCompletion) {
                    Image(systemName: task.status == .completed ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(task.status == .completed ? Color.green : Color.white.opacity(0.55))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 6) {
                    Text(task.displayTitle)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(task.status == .completed ? 0.48 : 0.92))
                        .strikethrough(task.status == .completed, color: .white.opacity(0.5))

                    HStack(spacing: 8) {
                        if task.priority != .none {
                            pill(text: task.priority.label, accent: .orange)
                        }

                        if let category = task.category {
                            pill(text: category, accent: .blue)
                        }
                    }
                }

                Spacer(minLength: 0)
            }

            if task.hasSuggestion {
                suggestionView
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var suggestionView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AI suggestion")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))

            VStack(alignment: .leading, spacing: 6) {
                if let title = task.suggestedTitle {
                    Text("Title: \(title)")
                }

                if let suggestedAssignedDay = task.suggestedAssignedDay {
                    Text("Day: \(suggestedAssignedDay, format: .dateTime.weekday(.wide).month(.abbreviated).day())")
                }

                if let priority = task.suggestedPriority {
                    Text("Priority: \(priority.label)")
                }

                if let category = task.suggestedCategory {
                    Text("Category: \(category)")
                }

                if let reason = task.suggestionReason {
                    Text(reason)
                        .foregroundStyle(.white.opacity(0.56))
                }
            }
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.84))

            HStack {
                Button("Dismiss", action: onDiscardSuggestion)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.56))

                Spacer()

                Button("Apply", action: onApplySuggestion)
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white)
                    .clipShape(Capsule())
            }
        }
        .padding(10)
        .background(Color.black.opacity(0.16))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func pill(text: String, accent: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(.white.opacity(0.86))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(accent.opacity(0.2))
            .clipShape(Capsule())
    }
}
