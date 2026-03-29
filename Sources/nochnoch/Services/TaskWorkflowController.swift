import Combine
import Foundation
import SwiftData

@MainActor
final class TaskWorkflowController: ObservableObject {
    @Published private(set) var availability = OllamaAvailability(
        isAvailable: false,
        modelName: nil,
        message: "Checking Ollama availability..."
    )
    @Published private(set) var isSubmitting = false

    private let structuringService: TaskStructuringService

    init(structuringService: TaskStructuringService = TaskStructuringService()) {
        self.structuringService = structuringService

        Task {
            await refreshAvailability()
        }
    }

    func refreshAvailability() async {
        availability = await structuringService.availability()
    }

    func addTask(
        rawText: String,
        selectedDay: Date,
        visibleWeek: [Date],
        context: ModelContext
    ) async {
        let trimmedText = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        isSubmitting = true

        let day = WeekCalendar().startOfDay(selectedDay)
        let task = TaskItem(
            originalText: trimmedText,
            displayTitle: trimmedText,
            assignedDay: day
        )
        context.insert(task)
        try? context.save()

        let modelID = task.persistentModelID
        let suggestion = await structuringService.suggestTask(from: trimmedText, selectedDay: day, visibleWeek: visibleWeek)

        if let suggestion {
            if let fetchedTask = context.model(for: modelID) as? TaskItem {
                if suggestion.differs(from: fetchedTask) {
                    fetchedTask.storeSuggestion(suggestion)
                    try? context.save()
                }
            }
        }

        isSubmitting = false
    }

    func toggleCompletion(for task: TaskItem, in context: ModelContext) {
        switch task.status {
        case .pending:
            task.status = .completed
            task.completedAt = .now
        case .completed:
            task.status = .pending
            task.completedAt = nil
        }

        try? context.save()
    }

    func applySuggestion(for task: TaskItem, in context: ModelContext) {
        let suggestion = LLMTaskSuggestion(
            title: task.suggestedTitle,
            assignedDay: task.suggestedAssignedDay,
            priority: task.suggestedPriority,
            category: task.suggestedCategory,
            reason: task.suggestionReason
        )
        task.applySuggestion(suggestion)
        try? context.save()
    }

    func discardSuggestion(for task: TaskItem, in context: ModelContext) {
        task.clearSuggestion()
        try? context.save()
    }
}

private extension LLMTaskSuggestion {
    func differs(from task: TaskItem) -> Bool {
        if let title, title.trimmingCharacters(in: .whitespacesAndNewlines) != task.displayTitle {
            return true
        }

        if let assignedDay, !Calendar.autoupdatingCurrent.isDate(assignedDay, inSameDayAs: task.assignedDay) {
            return true
        }

        if let priority, priority != task.priority {
            return true
        }

        if let category, category.trimmingCharacters(in: .whitespacesAndNewlines) != task.category {
            return true
        }

        return false
    }
}
