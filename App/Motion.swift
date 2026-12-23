import SwiftUI

struct SpringPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.97 : 1)
            .animation(reduce ? nil : (configuration.isPressed ? .easeOut(duration:0.09) : .spring(response:0.32,dampingFraction:1)),value:configuration.isPressed)
    }
}

