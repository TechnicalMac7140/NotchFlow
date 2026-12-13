import SwiftUI

/// Black shape glued to the top edge of the screen, rounded at the bottom only.
/// It hugs the real notch on a MacBook. A screen without a notch instead gets
/// a floating pill, rounded on every corner.
struct IslandShape: Shape {
    var cornerRadius: CGFloat = Theme.panelCornerRadius
    var roundsTop: Bool = false

    func path(in rect: CGRect) -> Path {
        let radius = min(cornerRadius, rect.height / 2, rect.width / 2)
        if roundsTop {
            return RoundedRectangle(cornerRadius: radius, style: .continuous)
                .path(in: rect)
        }
        return UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: radius,
            bottomTrailingRadius: radius,
            topTrailingRadius: 0,
            style: .continuous
        )
        .path(in: rect)
    }
}
