import AppKit
import Combine
import Foundation

/// A small countdown timer for the timer page.
@MainActor
final class TimerModel: ObservableObject {
    static let presets = [1, 5, 10, 25]

    @Published private(set) var total: TimeInterval
    @Published private(set) var remaining: TimeInterval
    @Published private(set) var isRunning = false
    @Published private(set) var finished = false
    /// True for a few seconds when the countdown ends: the island shows it.
    @Published private(set) var alertVisible = false

    private var timer: Timer?
    private var endDate: Date?
    private var alertTask: Task<Void, Never>?

    init(minutes: Int = 5) {
        let duration = TimeInterval(minutes * 60)
        total = duration
        remaining = duration
    }

    func set(minutes: Int) {
        pause()
        total = TimeInterval(minutes * 60)
        remaining = total
        finished = false
    }

    func toggle() {
        isRunning ? pause() : start()
    }

    func start() {
        guard !isRunning else { return }
        if remaining <= 0 {
            remaining = total
        }
        guard remaining > 0 else { return }

        finished = false
        alertVisible = false
        alertTask?.cancel()
        isRunning = true
        endDate = Date().addingTimeInterval(remaining)
        startTicker()
    }

    func pause() {
        isRunning = false
        endDate = nil
        timer?.invalidate()
        timer = nil
    }

    func reset() {
        pause()
        remaining = total
        finished = false
    }

    /// "m:ss", rounded up so the first frame shows the full preset.
    static func clock(_ value: TimeInterval) -> String {
        let seconds = max(0, Int(value.rounded(.up)))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func startTicker() {
        timer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
            }
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        guard let endDate else { return }
        let left = endDate.timeIntervalSinceNow

        if left <= 0 {
            remaining = 0
            finished = true
            pause()
            alertFinished()
        } else {
            remaining = left
        }
    }

    /// Alert on the island for a few seconds, plus a short system sound.
    private func alertFinished() {
        alertVisible = true
        NSSound(named: "Glass")?.play()

        alertTask?.cancel()
        alertTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled else { return }
            self?.alertVisible = false
        }
    }
}
