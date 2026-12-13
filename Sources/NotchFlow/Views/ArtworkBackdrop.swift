import AppKit
import SwiftUI

/// Canapé-like backdrop: two blurred copies of the cover drift slowly behind
/// the open panel. The blur is fixed and only the layers move, so Core
/// Animation does the work instead of redrawing every frame.
struct ArtworkBackdrop: View {
    var image: NSImage
    var cornerRadius: CGFloat
    var roundsTop: Bool = false

    @State private var drift = false
    @State private var sway = false

    var body: some View {
        ZStack {
            layer(offset: drift ? 26 : -26, scale: drift ? 1.24 : 1.14, opacity: 0.30)
            layer(offset: sway ? -34 : 34, scale: sway ? 1.16 : 1.28, opacity: 0.18)
        }
        .frame(width: Theme.panelWidth, height: Theme.panelHeight)
        .mask(IslandShape(cornerRadius: cornerRadius, roundsTop: roundsTop))
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black.opacity(0.55), location: 0.32),
                    .init(color: .clear, location: 0.62)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) {
                drift = true
            }
            withAnimation(.easeInOut(duration: 15).repeatForever(autoreverses: true)) {
                sway = true
            }
        }
    }

    private func layer(offset: CGFloat, scale: CGFloat, opacity: Double) -> some View {
        Image(nsImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: Theme.panelWidth, height: Theme.panelHeight)
            .scaleEffect(scale)
            .offset(x: offset)
            .blur(radius: 48)
            .opacity(opacity)
    }
}
