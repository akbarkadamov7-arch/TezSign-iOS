import SwiftUI

struct SpringPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.97 : 1)
            .animation(reduce ? nil : (configuration.isPressed ? .easeOut(duration:0.09) : .spring(response:0.32,dampingFraction:1)),value:configuration.isPressed)
    }
}

struct ProjectPopover: View {
    @Binding var config: ProjectSettings
    @Binding var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.accessibilityReduceTransparency) private var solid
    @GestureState(resetTransaction: Transaction(animation: .spring(response:0.34,dampingFraction:1)))
    private var translation:CGFloat = 0

    private func handle(height:CGFloat) -> some View {
        Capsule().fill(.secondary).frame(width:38,height:5)
            .frame(maxWidth:.infinity,minHeight:34).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:6)
                .updating($translation) { drag, offset, transaction in
                    transaction.animation = nil
                    let dy = drag.translation.height
                    offset = dy >= 0 ? dy : dy / (1 + abs(dy)/16)
                }
                .onEnded { drag in
                    if drag.translation.height > 8 && drag.predictedEndTranslation.height > height * 0.34 {
                        open = false
                    }
                })
            .accessibilityHidden(true)
    }
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment:.bottomLeading) {
                Color.black.opacity(0.36).onTapGesture { open = false }
                VStack(alignment:.leading,spacing:0) {
                    VStack(spacing:0) {
                        handle(height:min(510,proxy.size.height*0.94))
                        ConfigPanel(config:$config,close:{ open = false })
                    }
                        .frame(height:min(510,proxy.size.height*0.94))
                        .background(solid ? AnyShapeStyle(Color.panel) : AnyShapeStyle(.thickMaterial),in:RoundedRectangle(cornerRadius:24))
                        .overlay(RoundedRectangle(cornerRadius:24).stroke(.white.opacity(0.2)))
                    Rectangle().fill(solid ? AnyShapeStyle(Color.panel) : AnyShapeStyle(.thickMaterial)).frame(width:15,height:15).rotationEffect(.degrees(45))
                        .offset(x:46,y:-8)
                }.padding(.horizontal,13).shadow(color:.black.opacity(0.32),radius:16)
                    .offset(y:reduce ? 0 : translation)
                    .opacity(reduce ? 1 - min(0.4,max(0,Double(translation)/500)) : 1)
                    .accessibilityAction(.escape) { open = false }
            }
        }
    }
}
