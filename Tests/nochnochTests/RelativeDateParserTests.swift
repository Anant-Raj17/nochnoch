import Foundation
import Testing
@testable import nochnoch

@Test
func resolvesTomorrowInsideCurrentWeek() {
    let calendar = fixedCalendar()
    let parser = RelativeDateParser(calendar: calendar)
    let referenceDate = date(year: 2026, month: 3, day: 30, hour: 12, calendar: calendar)
    let visibleWeek = WeekCalendar(calendar: calendar).weekDates(containing: referenceDate)

    let resolved = parser.resolveDate(in: "Buy milk tomorrow", referenceDate: referenceDate, visibleWeek: visibleWeek)

    #expect(resolved == date(year: 2026, month: 3, day: 31, hour: 0, calendar: calendar))
}

@Test
func doesNotResolveWeekdayOutsideVisibleWeek() {
    let calendar = fixedCalendar()
    let parser = RelativeDateParser(calendar: calendar)
    let referenceDate = date(year: 2026, month: 4, day: 5, hour: 12, calendar: calendar)
    let visibleWeek = WeekCalendar(calendar: calendar).weekDates(containing: referenceDate)

    let resolved = parser.resolveDate(in: "Send deck Friday", referenceDate: referenceDate, visibleWeek: visibleWeek)

    #expect(resolved == nil)
}

@Test
func stripsPriorityAndWeekdayTokensFromSuggestedTitle() {
    let parser = RelativeDateParser()
    let stripped = parser.strippedTaskText(from: "Finish deck Friday high priority")

    #expect(stripped == "Finish deck")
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
