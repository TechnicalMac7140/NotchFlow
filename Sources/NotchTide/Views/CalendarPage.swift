import SwiftUI

/// Alcove-like calendar page: a month grid on the left, today's events on the right.
struct CalendarPage: View {
    @ObservedObject var system: SystemModel

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Date().formatted(.dateTime.month(.wide).year()))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.primary)

                    Spacer(minLength: 8)

                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(context.date.formatted(date: .omitted, time: .shortened))
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.secondary)
                    }
                }

                MonthGrid(eventDays: system.eventDays)
            }
            .frame(width: 232, alignment: .leading)

            Rectangle()
                .fill(Theme.bar)
                .frame(width: 1)

            EventsList(system: system)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}

/// The days of the current month, Monday or Sunday first, today in a white pill.
struct MonthGrid: View {
    var eventDays: Set<Int>

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 2) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Theme.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    DayCell(
                        day: day,
                        isToday: day == today,
                        hasEvent: day.map { eventDays.contains($0) } ?? false
                    )
                }
            }
        }
    }

    private var today: Int {
        calendar.component(.day, from: Date())
    }

    /// Empty slots first, then 1...31, so the month starts on the right column.
    private var days: [Int?] {
        let now = Date()
        guard let start = calendar.date(from: calendar.dateComponents([.year, .month], from: now)),
              let range = calendar.range(of: .day, in: .month, for: now)
        else { return [] }

        let weekday = calendar.component(.weekday, from: start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: leading) + range.map { Optional($0) }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let shift = max(0, min(symbols.count - 1, calendar.firstWeekday - 1))
        return Array(symbols[shift...]) + Array(symbols[..<shift])
    }
}

private struct DayCell: View {
    var day: Int?
    var isToday: Bool
    var hasEvent: Bool

    var body: some View {
        ZStack {
            if isToday {
                Circle()
                    .fill(Color.white)
                    .frame(width: 17, height: 17)
            }

            Text(day.map(String.init) ?? "")
                .font(.system(size: 9.5, weight: isToday ? .bold : .medium))
                .monospacedDigit()
                .foregroundStyle(colour)
        }
        .frame(height: 19)
        .overlay(alignment: .bottom) {
            if hasEvent && !isToday {
                Circle()
                    .fill(Color.white.opacity(0.7))
                    .frame(width: 2.5, height: 2.5)
                    .offset(y: -1)
            }
        }
    }

    private var colour: Color {
        if isToday { return .black }
        return day == nil ? .clear : Theme.primary.opacity(0.72)
    }
}

private struct EventsList: View {
    @ObservedObject var system: SystemModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Aujourd'hui")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.1)
                .textCase(.uppercase)
                .foregroundStyle(Theme.tertiary)

            if system.calendarAccess == .denied {
                Text("Calendrier non autorisé")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
            } else if system.todayEvents.isEmpty {
                Text("Rien de prévu")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.tertiary)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(system.todayEvents) { event in
                        HStack(alignment: .center, spacing: 10) {
                            Capsule()
                                .fill(Color.white.opacity(0.35))
                                .frame(width: 2, height: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(event.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.primary)
                                    .lineLimit(1)

                                Text(event.start, format: .dateTime.hour().minute())
                                    .font(.system(size: 10, weight: .medium))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.tertiary)
                            }

                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 7) {
                Image(systemName: batterySymbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.tertiary)

                Text(batteryText)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    private var batteryText: String {
        guard let battery = system.battery else { return "Sur secteur" }
        return battery.charging ? "\(battery.level) %  ·  en charge" : "\(battery.level) %"
    }

    private var batterySymbol: String {
        guard let battery = system.battery else { return "powerplug" }
        if battery.charging { return "battery.100percent.bolt" }
        if battery.level >= 88 { return "battery.100percent" }
        if battery.level >= 63 { return "battery.75percent" }
        if battery.level >= 38 { return "battery.50percent" }
        if battery.level >= 13 { return "battery.25percent" }
        return "battery.0percent"
    }
}
