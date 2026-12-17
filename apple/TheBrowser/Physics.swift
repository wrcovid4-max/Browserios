import SwiftUI

/*
 Spring physics for the whole app.
 Pressing squashes a control; letting go springs it back with a small overshoot, like a real button.
 Only scale is animated (drawing, not layout), so nothing re-measures and lists stay smooth.
 System sheets, alerts and menus already use iOS's own spring animations, so they are left to the system.
*/

/// For icon and toolbar buttons: squash on press, bounce back, keep the usual accent tint.
struct SpringButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.82
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint))
            .scaleEffect(configuration.isPressed ? pressedScale : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.4), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

/// For buttons that are rows in a Form or List: the whole row is tappable, and it squashes a little.
struct SpringRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.tint))
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.45), value: configuration.isPressed)
    }
}

/// Rise, scale and fade in on a spring the first time a view appears (list rows, pop-ups).
struct SpringAppear: ViewModifier {
    @State private var shown = false
    var delay: Double = 0
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown ? 1 : 0.94)
            .offset(y: shown ? 0 : 16)
            .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.58).delay(delay)) { shown = true } }
    }
}

extension View {
    func springAppear(delay: Double = 0) -> some View { modifier(SpringAppear(delay: delay)) }
}
