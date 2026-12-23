import SwiftUI

struct SpringPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed && !reduce ? 0.94 : 1)
            .animation(reduce ? nil : .spring(duration:0.28,bounce:0.32),value:configuration.isPressed)
    }
}

struct SignatureWaves: View {
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/24,paused:reduce)) { frame in
            Canvas { context,size in
                let phase = reduce ? 0 : frame.date.timeIntervalSince(start)*0.76
                for row in 0..<20 {
                    var curve = Path()
                    for x in stride(from:0.0,through:Double(size.width)+5,by:5.0) {
                        let u = x / max(1,Double(size.width))
                        let t = Double(row)/19
                        let wave = sin(u*5.8+phase+t*2.4)*0.18
                        let y = 0.58 + wave + (t-0.5)*0.46 + cos(u*8-phase)*0.07
                        let point = CGPoint(x:x,y:y*Double(size.height))
                        if x == 0 { curve.move(to:point) } else { curve.addLine(to:point) }
                    }
                    context.stroke(curve,with:.color(.white.opacity(0.09+Double(row)*0.012)),lineWidth:0.85)
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct SignPass: View {
    let cert:String
    let add:()->Void
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Label("TezSign",systemImage:"bolt.fill").font(.title2.bold())
                Spacer()
                Label("iPhone",systemImage:"lock.fill").font(.caption.bold())
                    .padding(.horizontal,12).padding(.vertical,7).background(.black.opacity(0.23),in:Capsule())
            }
            VStack(alignment:.leading,spacing:5) {
                Text("IMZOLASH SERTIFIKATI").font(.caption2.bold()).tracking(1.5)
                Label(cert.isEmpty ? "Sozlamalarda tanlang" : cert,systemImage:cert.isEmpty ? "seal" : "checkmark.seal.fill")
                    .font(.headline).lineLimit(2)
            }.shadow(color:.black.opacity(0.6),radius:5)
            Button(action:add) {
                HStack {
                    Image(systemName:"square.and.arrow.down")
                    Text("IPA import qilish")
                    Spacer()
                    Image(systemName:"arrow.up.right")
                }.font(.headline).padding(15).foregroundStyle(.black).background(.white,in:RoundedRectangle(cornerRadius:16))
            }.buttonStyle(SpringPress())
        }.foregroundStyle(.white).padding(19)
            .background {
                ZStack {
                    Rectangle().fill(.tint)
                    LinearGradient(colors:[.black.opacity(0.77),.black.opacity(0.08)],startPoint:.leading,endPoint:.trailing)
                    SignatureWaves().mask(LinearGradient(colors:[.clear,.white],startPoint:.leading,endPoint:.trailing))
                }
            }.clipShape(RoundedRectangle(cornerRadius:27))
            .overlay(RoundedRectangle(cornerRadius:27).stroke(.white.opacity(0.2)))
            .shadow(color:.black.opacity(0.24),radius:14,y:8)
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
