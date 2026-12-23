import SwiftUI

struct SpringPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.94 : 1)
            .animation(reduce ? nil : .spring(duration:0.28,bounce:0.32),value:configuration.isPressed)
    }
}

struct ProjectPopover: View {
    @Binding var config: ProjectSettings
    @Binding var open: Bool
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment:.bottomLeading) {
                Color.black.opacity(0.36).onTapGesture { open = false }
                VStack(alignment:.leading,spacing:0) {
                    ConfigPanel(config:$config,close:{ open = false })
                        .frame(height:min(510,proxy.size.height*0.94))
                        .background(.thickMaterial,in:RoundedRectangle(cornerRadius:24))
                        .overlay(RoundedRectangle(cornerRadius:24).stroke(.white.opacity(0.2)))
                    Rectangle().fill(.thickMaterial).frame(width:15,height:15).rotationEffect(.degrees(45))
                        .offset(x:46,y:-8)
                }.padding(.horizontal,13).shadow(color:.black.opacity(0.32),radius:16)
                    .accessibilityAction(.escape) { open = false }
            }
        }
    }
}
