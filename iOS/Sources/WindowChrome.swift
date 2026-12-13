import CoreGraphics

/// The Mac window's measures that the shared views read: on the iPhone, only the panels' corners.
enum WindowChrome {
    static let panelCornerRadius: CGFloat = 24
}

import SwiftUI

/// The Mac's round glyph buttons (Comments' sort, close and reply): on a phone, a plain button that dips when pressed.
struct GlyphButtonStyle: ButtonStyle {
    var size: CGFloat = 32
    var onGlass = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(minWidth: size, minHeight: size)
            .contentShape(.capsule)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}
