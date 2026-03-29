import Foundation

struct RelativeDateParser: Sendable {
    private let weekCalendar: WeekCalendar
    private let weekdaySymbols: [(name: String, value: Int)]

    init(calendar: Calendar = WeekCalendar.defaultCalendar) {
        self.weekCalendar = WeekCalendar(calendar: calendar)

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")

        self.weekdaySymbols = formatter.weekdaySymbols.enumerated().map { index, symbol in
            let normalizedValue = ((index + 1) - calendar.firstWeekday + 7) % 7
            return (name: symbol.lowercased(), value: normalizedValue)
        }
    }

    func resolveDate(in text: String, referenceDate: Date, visibleWeek: [Date]) -> Date? {
        let normalizedText = text.lowercased()
        let startOfReference = weekCalendar.startOfDay(referenceDate)

        if containsWord("today", in: normalizedText), weekCalendar.isDateInCurrentWeek(startOfReference, week: visibleWeek) {
            return startOfReference
        }

        if containsWord("tomorrow", in: normalizedText),
           let tomorrow = weekCalendar.calendar.date(byAdding: .day, value: 1, to: startOfReference),
           weekCalendar.isDateInCurrentWeek(tomorrow, week: visibleWeek) {
            return tomorrow
        }

        for weekday in weekdaySymbols {
            guard containsWord(weekday.name, in: normalizedText) else { continue }

            if let date = dateForUpcomingWeekday(weekday.value, referenceDate: startOfReference),
               weekCalendar.isDateInCurrentWeek(date, week: visibleWeek) {
                return date
            }
        }

        return nil
    }

    func strippedTaskText(from text: String) -> String {
        var result = text
        let patterns = [
            "\\b(today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\\b",
            "\\b(high|medium|low) priority\\b",
            "\\bpriority\\b",
            "\\burgent\\b",
        ]

        for pattern in patterns {
            result = result.replacingOccurrences(
                of: pattern,
                with: " ",
                options: [.regularExpression, .caseInsensitive]
            )
        }

        result = result.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func inferPriority(from text: String) -> TaskPriority? {
        let normalized = text.lowercased()
        if normalized.contains("high priority") || normalized.contains("urgent") {
            return .high
        }

        if normalized.contains("medium priority") {
            return .medium
        }

        if normalized.contains("low priority") {
            return .low
        }

        return nil
    }

    private func dateForUpcomingWeekday(_ weekdayOffsetFromWeekStart: Int, referenceDate: Date) -> Date? {
        let currentWeekday = weekCalendar.calendar.component(.weekday, from: referenceDate)
        let normalizedCurrentWeekday = (currentWeekday - weekCalendar.calendar.firstWeekday + 7) % 7
        let delta = (weekdayOffsetFromWeekStart - normalizedCurrentWeekday + 7) % 7
        return weekCalendar.calendar.date(byAdding: .day, value: delta, to: referenceDate)
    }

    private func containsWord(_ word: String, in text: String) -> Bool {
        let pattern = "\\b\(NSRegularExpression.escapedPattern(for: word))\\b"
        return text.range(of: pattern, options: .regularExpression) != nil
    }
}
