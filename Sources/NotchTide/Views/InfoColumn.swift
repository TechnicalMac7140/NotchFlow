import SwiftUI

struct InfoColumn: View {
    @ObservedObject var system: SystemModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.date.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 36, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.primary)

                    Text(context.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(1)
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.tertiary)
                        .lineLimit(1)
                }
            }

            Rectangle()
                .fill(Theme.surface)
                .frame(height: 1)
                .padding(.vertical, 10)

            EventRow(system: system)
                .padding(.bottom, 8)

            BatteryRow(battery: system.battery)

            Spacer(minLength: 0)
        }
    }
}

private struct EventRow: View {
    @ObservedObject var system: SystemModel

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.tertiary)
                .frame(width: 15)

            if let event = system.nextEvent {
                Text(event.start, format: .dateTime.hour().minute())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
                Text(event.title)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.primary)
                    .lineLimit(1)
            } else {
                Text(system.calendarAccess == .denied ? "Calendrier non autorisé" : "Rien de prévu")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(1)
            }
        }
    }
}

private struct BatteryRow: View {
    var battery: SystemModel.Battery?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.tertiary)
                .frame(width: 15)

            if let battery {
                Text("\(battery.level) %")
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
                if battery.charging {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                }
            } else {
                Text("Sur secteur")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.tertiary)
            }
        }
    }

    private var symbol: String {
        guard let battery else { return "powerplug" }
        let level = battery.level
        if level >= 88 { return "battery.100percent" }
        if level >= 63 { return "battery.75percent" }
        if level >= 38 { return "battery.50percent" }
        if level >= 13 { return "battery.25percent" }
        return "battery.0percent"
    }
}
