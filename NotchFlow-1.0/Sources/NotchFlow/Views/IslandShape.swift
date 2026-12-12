import SwiftUI

/// Black shape glued to the top edge of the screen, rounded at the bottom only.
/// It hugs the real notch on a MacBook, and stands in for it on other screens.
struct IslandShape: Shape {
    var cornerRadius: CGFloat = Theme.panelCornerRadius

    func path(in rect: CGRect) -> Path {
        let radius = min(cornerRadius, rect.height / 2, rect.width / 2)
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
