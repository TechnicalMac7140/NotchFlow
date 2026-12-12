import SwiftUI

/// Timer page: big countdown, presets, start and reset.
struct TimerPage: View {
    @ObservedObject var timer: TimerModel

    var body: some View {
        HStack(alignment: .center, spacing: 30) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: timer.finished ? "checkmark.circle.fill" : "timer")
                        .font(.system(size: 11, weight: .semibold))
                    Text(timer.finished ? "Terminé" : timer.isRunning ? "En cours" : "Minuteur")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(timer.finished ? Theme.charging : Theme.secondary)

                Text(TimerModel.clock(timer.remaining))
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(timer.finished ? Theme.charging : Theme.primary)

                HStack(spacing: 10) {
                    Button {
                        timer.toggle()
                    } label: {
                        Text(timer.isRunning ? "Pause" : "Démarrer")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.black)
                            .frame(width: 92, height: 28)
                            .background(Capsule().fill(Color.white))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        timer.reset()
                    } label: {
                        Text("Réinitialiser")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.secondary)
                            .frame(height: 28)
                            .padding(.horizontal, 12)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 7) {
                Text("Durée")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Theme.tertiary)

                ForEach(TimerModel.presets, id: \.self) { minutes in
                    Button {
                        timer.set(minutes: minutes)
                    } label: {
                        Text("\(minutes) min")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(minutes * 60 == Int(timer.total) ? Theme.primary : Theme.secondary)
                            .frame(width: 64, height: 24)
                            .background(
                                Capsule().fill(Color.white.opacity(minutes * 60 == Int(timer.total) ? 0.18 : 0.06))
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 4)
    }
}
