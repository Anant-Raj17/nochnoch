import Foundation
import SwiftData

enum TaskStatus: String, Codable, CaseIterable, Sendable {
    case pending
    case completed
}

enum TaskPriority: String, Codable, CaseIterable, Sendable {
    case none
    case low
    case medium
    case high

    var label: String {
        switch self {
        case .none:
            return "No priority"
        case .low:
            return "Low"
        case .medium:
            return "Medium"
        case .high:
            return "High"
        }
    }
}

@Model
final class TaskItem {
    @Attribute(.unique) var id: UUID
    var originalText: String
    var displayTitle: String
    var assignedDay: Date
    var statusRawValue: String
    var priorityRawValue: String
    var category: String?
    var createdAt: Date
    var completedAt: Date?
    var suggestedTitle: String?
    var suggestedAssignedDay: Date?
    var suggestedPriorityRawValue: String?
    var suggestedCategory: String?
    var suggestionReason: String?
    var suggestionUpdatedAt: Date?

    init(
        id: UUID = UUID(),
        originalText: String,
        displayTitle: String,
        assignedDay: Date,
        status: TaskStatus = .pending,
        priority: TaskPriority = .none,
        category: String? = nil,
        createdAt: Date = .now,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.originalText = originalText
        self.displayTitle = displayTitle
        self.assignedDay = assignedDay
        self.statusRawValue = status.rawValue
        self.priorityRawValue = priority.rawValue
        self.category = category
        self.createdAt = createdAt
        self.completedAt = completedAt
    }

    var status: TaskStatus {
        get { TaskStatus(rawValue: statusRawValue) ?? .pending }
        set { statusRawValue = newValue.rawValue }
    }

    var priority: TaskPriority {
        get { TaskPriority(rawValue: priorityRawValue) ?? .none }
        set { priorityRawValue = newValue.rawValue }
    }

    var suggestedPriority: TaskPriority? {
        get {
            guard let suggestedPriorityRawValue else { return nil }
            return TaskPriority(rawValue: suggestedPriorityRawValue)
        }
        set {
            suggestedPriorityRawValue = newValue?.rawValue
        }
    }

    var hasSuggestion: Bool {
        suggestedTitle != nil
            || suggestedAssignedDay != nil
            || suggestedPriority != nil
            || suggestedCategory != nil
    }

    func applySuggestion(_ suggestion: LLMTaskSuggestion) {
        if let suggestedTitle = suggestion.title?.trimmedIfPresent {
            displayTitle = suggestedTitle
        }

        if let assignedDay = suggestion.assignedDay {
            self.assignedDay = assignedDay
        }

        if let priority = suggestion.priority {
            self.priority = priority
        }

        if let category = suggestion.category?.trimmedIfPresent {
            self.category = category
        }

        clearSuggestion()
    }

    func storeSuggestion(_ suggestion: LLMTaskSuggestion) {
        suggestedTitle = suggestion.title?.trimmedIfPresent
        suggestedAssignedDay = suggestion.assignedDay
        suggestedPriority = suggestion.priority
        suggestedCategory = suggestion.category?.trimmedIfPresent
        suggestionReason = suggestion.reason?.trimmedIfPresent
        suggestionUpdatedAt = .now
    }

    func clearSuggestion() {
        suggestedTitle = nil
        suggestedAssignedDay = nil
        suggestedPriority = nil
        suggestedCategory = nil
        suggestionReason = nil
        suggestionUpdatedAt = nil
    }
}

private extension String {
    var trimmedIfPresent: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            return nil
        }
        return value
    }
}
