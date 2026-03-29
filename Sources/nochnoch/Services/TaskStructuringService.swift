import Foundation

struct TaskStructuringService {
    private let relativeDateParser: RelativeDateParser
    private let ollamaService: OllamaService
    private let weekCalendar: WeekCalendar

    init(
        relativeDateParser: RelativeDateParser = RelativeDateParser(),
        ollamaService: OllamaService = OllamaService(),
        calendar: Calendar = WeekCalendar.defaultCalendar
    ) {
        self.relativeDateParser = relativeDateParser
        self.ollamaService = ollamaService
        self.weekCalendar = WeekCalendar(calendar: calendar)
    }

    func availability() async -> OllamaAvailability {
        await ollamaService.availability()
    }

    func suggestTask(
        from text: String,
        selectedDay: Date,
        visibleWeek: [Date]
    ) async -> LLMTaskSuggestion? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let localSuggestion = buildLocalSuggestion(from: trimmed, selectedDay: selectedDay, visibleWeek: visibleWeek)
        let remoteSuggestion = await ollamaService.suggestTask(for: trimmed, selectedDay: selectedDay, visibleWeek: visibleWeek)

        let merged = merge(local: localSuggestion, remote: remoteSuggestion, selectedDay: selectedDay, visibleWeek: visibleWeek)
        return merged.isEmpty ? nil : merged
    }

    private func buildLocalSuggestion(from text: String, selectedDay: Date, visibleWeek: [Date]) -> LLMTaskSuggestion {
        let assignedDay = relativeDateParser.resolveDate(in: text, referenceDate: .now, visibleWeek: visibleWeek)
        let strippedTitle = relativeDateParser.strippedTaskText(from: text)
        let normalizedTitle = strippedTitle.isEmpty ? nil : strippedTitle
        let inferredPriority = relativeDateParser.inferPriority(from: text)

        return LLMTaskSuggestion(
            title: normalizedTitle == text ? nil : normalizedTitle,
            assignedDay: assignedDay ?? weekCalendar.startOfDay(selectedDay),
            priority: inferredPriority,
            category: inferCategory(from: text),
            reason: assignedDay != nil ? "Detected a date phrase in the task." : "Defaulted to the currently selected day."
        )
    }

    private func merge(
        local: LLMTaskSuggestion,
        remote: LLMTaskSuggestion?,
        selectedDay: Date,
        visibleWeek: [Date]
    ) -> LLMTaskSuggestion {
        let remoteAssignedDay: Date? = {
            guard let assignedDay = remote?.assignedDay else { return nil }
            return weekCalendar.isDateInCurrentWeek(assignedDay, week: visibleWeek) ? weekCalendar.startOfDay(assignedDay) : nil
        }()

        return LLMTaskSuggestion(
            title: remote?.title ?? local.title,
            assignedDay: remoteAssignedDay ?? local.assignedDay ?? weekCalendar.startOfDay(selectedDay),
            priority: remote?.priority ?? local.priority,
            category: remote?.category ?? local.category,
            reason: remote?.reason ?? local.reason
        )
    }

    private func inferCategory(from text: String) -> String? {
        let normalized = text.lowercased()

        if normalized.contains("buy") || normalized.contains("grocer") || normalized.contains("shop") {
            return "Personal"
        }

        if normalized.contains("email") || normalized.contains("slack") || normalized.contains("deck") || normalized.contains("meeting") {
            return "Work"
        }

        if normalized.contains("call") {
            return "Calls"
        }

        return nil
    }
}
