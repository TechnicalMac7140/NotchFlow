import Combine
import Foundation
import IOKit.ps

/// Watches the power source and shows an alert in the island, the way Alcove
/// does: charger in, battery low, or battery full. Reading the battery needs
/// no permission.
@MainActor
final class PowerAlert: ObservableObject {
    enum Kind: Equatable {
        case charging
        case low
        case full
    }

    @Published private(set) var isVisible = false
    @Published private(set) var kind: Kind?
    @Published private(set) var level = 0

    // The run loop keeps the notification source alive; no need to store it.
    private var hideTask: Task<Void, Never>?
    private var wasPluggedIn: Bool?
    private var lowFired: Set<Int> = []
    private var fullFired = false
    private var started = false
    private let visibleSeconds: Double

    private static let lowThresholds = [20, 10]

    /// The alert stays 2 s on screen. Tests pass a shorter delay.
    init(visibleSeconds: Double = 2) {
        self.visibleSeconds = visibleSeconds
    }

    func start() {
        guard !started else { return }
        started = true

        // Instant reaction when the charger goes in or comes out.
        if let source = IOPSNotificationCreateRunLoopSource(
            powerSourceChanged,
            Unmanaged.passUnretained(self).toOpaque()
        )?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }

        // Safety net: not every Mac sends that notification.
        let timer = Timer(timeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh()
            }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)

        refresh()
    }

    func refresh() {
        guard let state = readPower() else { return }
        evaluate(level: state.level, pluggedIn: state.pluggedIn)
    }

    /// Applies one reading. Each event shows once: charging on plug-in, low at
    /// 20 % and 10 %, full at 100 %. A launch reading stays quiet.
    func evaluate(level newLevel: Int, pluggedIn: Bool) {
        let was = wasPluggedIn
        wasPluggedIn = pluggedIn
        let clamped = min(max(newLevel, 0), 100)
        if level != clamped { level = clamped }

        if pluggedIn {
            if was != true { lowFired.removeAll() }

            if was == false {
                // Fresh plug-in. Do not also announce "full" right after.
                fullFired = clamped >= 100
                flash(.charging)
                return
            }

            if was == nil {
                // Launch while plugged in: no alert, but note a full battery.
                fullFired = clamped >= 100
                return
            }

            if clamped >= 100, !fullFired {
                fullFired = true
                flash(.full)
            }
            return
        }

        // On battery. A full battery is no longer relevant.
        fullFired = false

        if was == true || was == nil {
            // Just unplugged, or first reading: stay quiet, but never announce
            // a threshold that is already behind us.
            lowFired = Set(Self.lowThresholds.filter { clamped <= $0 })
            return
        }

        for threshold in Self.lowThresholds where clamped <= threshold {
            guard clamped > 0, !lowFired.contains(threshold) else { continue }
            lowFired.insert(threshold)
            flash(.low)
            return
        }
    }

    private struct PowerState {
        var level: Int
        var pluggedIn: Bool
    }

    private func readPower() -> PowerState? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }

        // "External Connected" is missing on some Macs; the provider type is always there.
        // It says AC Power as soon as the charger is plugged in, full or not.
        let provider = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue() as String?
        let pluggedIn = provider == (kIOPSACPowerValue as String)

        for source in sources {
            guard let raw = IOPSGetPowerSourceDescription(snapshot, source)?
                .takeUnretainedValue() as? [String: Any],
                (raw["Type"] as? String) == "InternalBattery"
            else { continue }

            let level = raw["Current Capacity"] as? Int ?? 0
            return PowerState(level: min(max(level, 0), 100), pluggedIn: pluggedIn)
        }

        return nil
    }

    /// The island shows the alert for 2 s, then goes back to its normal size.
    private func flash(_ kind: Kind) {
        isVisible = true
        self.kind = kind
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(visibleSeconds))
            guard !Task.isCancelled else { return }
            self?.isVisible = false
            self?.kind = nil
        }
    }
}

/// C callback of the power source notification. It runs on the main run loop.
private func powerSourceChanged(_ context: UnsafeMutableRawPointer?) {
    guard let context else { return }
    let monitor = Unmanaged<PowerAlert>.fromOpaque(context).takeUnretainedValue()
    MainActor.assumeIsolated {
        monitor.refresh()
    }
}
