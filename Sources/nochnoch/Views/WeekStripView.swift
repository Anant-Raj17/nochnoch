import SwiftUI

struct WeekStripView: View {
    let weekDays: [Date]
    let selectedDay: Date
    let today: Date
    let onSelect: (Date) -> Void

    private let weekCalendar = WeekCalendar()

    var body: some View {
        HStack(spacing: 8) {
            ForEach(weekDays, id: \.self) { day in
                Button {
                    onSelect(day)
                } label: {
                    VStack(spacing: 4) {
                        Text(day, format: .dateTime.weekday(.narrow))
                            .font(.system(size: 11, weight: .bold, design: .rounded))

                        Text(day, format: .dateTime.day())
                            .font(.system(size: 13, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(textColor(for: day))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(background(for: day))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func background(for day: Date) -> some ShapeStyle {
        if weekCalendar.isSameDay(day, selectedDay) {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [
                        Color.white,
                        Color.white.opacity(0.86),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }

        if weekCalendar.isSameDay(day, today) {
            return AnyShapeStyle(Color.orange.opacity(0.22))
        }

        return AnyShapeStyle(Color.white.opacity(0.06))
    }

    private func textColor(for day: Date) -> Color {
        if weekCalendar.isSameDay(day, selectedDay) {
            return .black
        }

        return .white.opacity(weekCalendar.isSameDay(day, today) ? 0.96 : 0.72)
    }
}
