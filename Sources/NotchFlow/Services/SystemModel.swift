import AppKit
import Combine
import EventKit
import IOKit.ps

@MainActor
final class SystemModel: ObservableObject {
    enum CalendarAccess {
        case pending
        case granted
        case denied
    }

    struct Battery: Equatable {
        var level: Int
        var charging: Bool
    }

    struct UpcomingEvent: Equatable, Identifiable {
        var title: String
        var start: Date

        var id: String { "\(start.timeIntervalSinceReferenceDate)-\(title)" }
    }

    @Published private(set) var battery: Battery?
    @Published private(set) var nextEvent: UpcomingEvent?
    @Published private(set) var todayEvents: [UpcomingEvent] = []
    @Published private(set) var eventDays: Set<Int> = []
    @Published private(set) var calendarAccess: CalendarAccess = .pending

    private let store = EKEventStore()
    private var timer: Timer?

    init() {
        refreshBattery()
        requestCalendarAccess()

        let timer = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refreshBattery()
                self?.refreshEvents()
            }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func refreshBattery() {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else {
            battery = nil
            return
        }

        for source in sources {
            guard let raw = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any]
            else { continue }
            guard (raw["Type"] as? String) == "InternalBattery" else { continue }

            let level = raw["Current Capacity"] as? Int ?? 0
            let charging = raw["Is Charging"] as? Bool ?? false
            battery = Battery(level: level, charging: charging)
            return
        }

        battery = nil
    }

    private func requestCalendarAccess() {
        // EventKit needs a real app bundle and a usage description.
        guard Bundle.main.bundleIdentifier != nil,
              Bundle.main.object(forInfoDictionaryKey: "NSCalendarsFullAccessUsageDescription") != nil
        else {
            calendarAccess = .denied
            return
        }

        Task {
            do {
                let granted = try await store.requestFullAccessToEvents()
                calendarAccess = granted ? .granted : .denied
            } catch {
                calendarAccess = .denied
            }
            refreshEvents()
        }
    }

    private func refreshEvents() {
        guard calendarAccess == .granted else { return }

        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)

        // Next appointment in the coming 24 hours, for the info column.
        if let end = calendar.date(byAdding: .day, value: 1, to: now) {
            let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
            let next = store.events(matching: predicate)
                .filter { !$0.isAllDay }
                .sorted { $0.startDate < $1.startDate }
                .first
            nextEvent = next.map { UpcomingEvent(title: $0.title ?? "Événement", start: $0.startDate) }
        }

        // All of today, for the calendar page.
        if let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) {
            let predicate = store.predicateForEvents(withStart: startOfToday, end: endOfToday, calendars: nil)
            // Finished events drop out: the calendar page only lists what is left today.
            todayEvents = store.events(matching: predicate)
                .filter { !$0.isAllDay && ($0.endDate ?? $0.startDate) > now }
                .sorted { $0.startDate < $1.startDate }
                .prefix(3)
                .map { UpcomingEvent(title: $0.title ?? "Événement", start: $0.startDate) }
        }

        // Days of this month that hold an event: the month grid marks them with a dot.
        if let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)),
           let startOfNextMonth = calendar.date(byAdding: .month, value: 1, to: startOfMonth) {
            let predicate = store.predicateForEvents(withStart: startOfMonth, end: startOfNextMonth, calendars: nil)
            eventDays = Set(
                store.events(matching: predicate).map { calendar.component(.day, from: $0.startDate) }
            )
        }
    }
}
