import Foundation
import Testing
@testable import nochnoch

@Test
func weekCalendarBuildsMondayToSundayWeek() {
    let calendar = fixedCalendar()
    let weekCalendar = WeekCalendar(calendar: calendar)
    let referenceDate = date(year: 2026, month: 4, day: 1, hour: 12, calendar: calendar)

    let week = weekCalendar.weekDates(containing: referenceDate)

    #expect(week.count == 7)
    #expect(week.first == date(year: 2026, month: 3, day: 30, hour: 0, calendar: calendar))
    #expect(week.last == date(year: 2026, month: 4, day: 5, hour: 0, calendar: calendar))
}

@Test
func localSuggestionFallsBackToSelectedDayWhenTextIsAmbiguous() async {
    let calendar = fixedCalendar()
    let service = TaskStructuringService(
        relativeDateParser: RelativeDateParser(calendar: calendar),
        ollamaService: OllamaService(baseURL: URL(string: "http://127.0.0.1:9")!),
        calendar: calendar
    )
    let selectedDay = date(year: 2026, month: 3, day: 30, hour: 0, calendar: calendar)
    let visibleWeek = WeekCalendar(calendar: calendar).weekDates(containing: selectedDay)

    let suggestion = await service.suggestTask(
        from: "Refine keynote outline",
        selectedDay: selectedDay,
        visibleWeek: visibleWeek
    )

    #expect(suggestion?.assignedDay == selectedDay)
}

private func fixedCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.locale = Locale(identifier: "en_US_POSIX")
    calendar.firstWeekday = 2
    calendar.minimumDaysInFirstWeek = 4
    return calendar
}

private func date(year: Int, month: Int, day: Int, hour: Int, calendar: Calendar) -> Date {
    let components = DateComponents(
        calendar: calendar,
        timeZone: calendar.timeZone,
        year: year,
        month: month,
        day: day,
        hour: hour
    )
    return calendar.date(from: components)!
}
