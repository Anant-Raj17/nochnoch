import Combine
import Foundation

@MainActor
final class WeekViewState: ObservableObject {
    @Published private(set) var weekDays: [Date]
    @Published var selectedDay: Date

    private let weekCalendar: WeekCalendar

    init(referenceDate: Date = .now, calendar: Calendar = WeekCalendar.defaultCalendar) {
        let weekCalendar = WeekCalendar(calendar: calendar)
        let normalized = weekCalendar.startOfDay(referenceDate)
        self.weekCalendar = weekCalendar
        self.weekDays = weekCalendar.weekDates(containing: normalized)
        self.selectedDay = normalized
    }

    var today: Date {
        weekCalendar.startOfDay(.now)
    }

    func refresh(referenceDate: Date = .now) {
        let normalized = weekCalendar.startOfDay(referenceDate)
        weekDays = weekCalendar.weekDates(containing: normalized)

        if !weekDays.contains(where: { weekCalendar.isSameDay($0, selectedDay) }) {
            selectedDay = normalized
        }
    }

    func select(_ date: Date) {
        selectedDay = weekCalendar.startOfDay(date)
    }

    func isSelected(_ date: Date) -> Bool {
        weekCalendar.isSameDay(date, selectedDay)
    }

    func isToday(_ date: Date) -> Bool {
        weekCalendar.isSameDay(date, today)
    }
}

struct WeekCalendar: Sendable {
    static let defaultCalendar: Calendar = {
        var calendar = Calendar.autoupdatingCurrent
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }()

    let calendar: Calendar

    init(calendar: Calendar = defaultCalendar) {
        self.calendar = calendar
    }

    func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    func weekDates(containing date: Date) -> [Date] {
        let start = startOfWeek(containing: date)
        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: start)
        }
    }

    func startOfWeek(containing date: Date) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: startOfDay)
        let distance = (weekday - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -distance, to: startOfDay) ?? startOfDay
    }

    func isSameDay(_ lhs: Date, _ rhs: Date) -> Bool {
        calendar.isDate(lhs, inSameDayAs: rhs)
    }

    func isDateInCurrentWeek(_ date: Date, week: [Date]) -> Bool {
        week.contains { isSameDay($0, date) }
    }
}
