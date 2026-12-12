import SwiftUI

enum Theme {
    static let panelWidth: CGFloat = 620
    static let panelHeight: CGFloat = 240
    static let panelCornerRadius: CGFloat = 28

    /// Black wings that sit left and right of the notch when music plays.
    static let wingWidth: CGFloat = 68
    static let compactExtraHeight: CGFloat = 4
    static let compactCornerRadius: CGFloat = 14
    static let idleCornerRadius: CGFloat = 9

    /// Notification alert: the island grows down to show title and body.
    static let notificationWidth: CGFloat = 356
    static let notificationHeight: CGFloat = 64
    static let notificationExtraHeight: CGFloat = 44
    static let notificationCornerRadius: CGFloat = 20

    /// Screens without a notch: small tab at rest, wider tab with music.
    static let notchlessIdleWidth: CGFloat = 112
    static let notchlessIdleHeight: CGFloat = 20
    static let notchlessLiveWidth: CGFloat = 178
    static let notchlessLiveHeight: CGFloat = 30

    static let primary = Color.white
    static let secondary = Color.white.opacity(0.62)
    /// Charging green, for the alert shown when the charger goes in.
    static let charging = Color(red: 0.22, green: 0.90, blue: 0.46)
    /// Battery low, in the same alert.
    static let warning = Color(red: 1.0, green: 0.62, blue: 0.26)
    /// Filled heart on the music controls.
    static let favorite = Color(red: 1.0, green: 0.34, blue: 0.44)
    static let tertiary = Color.white.opacity(0.38)
    static let bar = Color.white.opacity(0.14)
    static let surface = Color.white.opacity(0.08)
}

/// One source of truth for the island geometry:
/// the view draws it, the panel controller uses it for the hover area.
enum IslandMetrics {
    static func compactSize(
        hasNotch: Bool,
        notchWidth: CGFloat,
        notchHeight: CGFloat,
        isLive: Bool,
        hasNotification: Bool = false
    ) -> CGSize {
        if hasNotch {
            let wingHeight = min(max(notchHeight, 24), 40)
            if hasNotification {
                return CGSize(
                    width: notchWidth + Theme.wingWidth * 2,
                    height: wingHeight + Theme.notificationExtraHeight
                )
            }
            let width = notchWidth + (isLive ? Theme.wingWidth * 2 : 0)
            let height = wingHeight + (isLive ? Theme.compactExtraHeight : 2)
            return CGSize(width: width, height: height)
        }

        if hasNotification {
            return CGSize(width: Theme.notificationWidth, height: Theme.notificationHeight)
        }

        return isLive
            ? CGSize(width: Theme.notchlessLiveWidth, height: Theme.notchlessLiveHeight)
            : CGSize(width: Theme.notchlessIdleWidth, height: Theme.notchlessIdleHeight)
    }

    static func cornerRadius(
        isExpanded: Bool,
        isLive: Bool,
        hasNotification: Bool = false
    ) -> CGFloat {
        if isExpanded { return Theme.panelCornerRadius }
        if hasNotification { return Theme.notificationCornerRadius }
        return isLive ? Theme.compactCornerRadius : Theme.idleCornerRadius
    }
}
