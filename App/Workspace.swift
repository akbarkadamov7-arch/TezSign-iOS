import SwiftUI

struct LiftIn: ViewModifier {
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var shown = false
    let delay:Double
    func body(content:Content) -> some View {
        content.opacity(shown || reduce ? 1 : 0)
            .offset(y:shown || reduce ? 0 : 13)
            .onAppear {
                withAnimation(reduce ? nil : .spring(duration:0.43,bounce:0.12).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func blackCanvas() -> some View {
        scrollContentBackground(.hidden).background(Color.black.ignoresSafeArea())
    }
}

private struct CrystalFace: Shape {
    let points:[CGPoint]
    func path(in rect:CGRect) -> Path {
        var path = Path()
        for (index,point) in points.enumerated() {
            let p = CGPoint(x:rect.minX+point.x*rect.width,y:rect.minY+point.y*rect.height)
            if index == 0 { path.move(to:p) } else { path.addLine(to:p) }
        }
        path.closeSubpath()
        return path
    }
}

private struct CrystalMark: View {
    let color:Color
    private func face(_ points:[CGPoint],_ colors:[Color]) -> some View {
        let shape = CrystalFace(points:points)
        return shape.fill(LinearGradient(colors:colors,startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(shape.stroke(.white.opacity(0.65),style:StrokeStyle(lineWidth:1.3,lineJoin:.round)))
    }
    var body:some View {
        let a = CGPoint(x:0.08,y:0.2), b = CGPoint(x:0.54,y:0.05)
        let c = CGPoint(x:0.93,y:0.21), d = CGPoint(x:0.5,y:0.38)
        let e = CGPoint(x:0.09,y:0.76), f = CGPoint(x:0.5,y:0.95), g = CGPoint(x:0.92,y:0.77)
        ZStack {
            face([a,b,c,d],[.white,color,.white.opacity(0.86)])
            face([d,c,g,f],[color,.black.opacity(0.38),color,.white.opacity(0.75)])
            face([a,d,f,e],[.white.opacity(0.78),color,.black.opacity(0.28),color])
            Image("Mark").renderingMode(.template).resizable().scaledToFit()
                .frame(width:46,height:46).foregroundStyle(.white)
                .shadow(color:color,radius:5).offset(x:-4,y:11)
            Image(systemName:"sparkle").font(.caption).offset(x:37,y:-27)
        }.frame(width:98,height:98).shadow(color:color.opacity(0.5),radius:13,y:7)
        .accessibilityHidden(true)
    }
}

struct ImportBanner: View {
    let add:()->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.dynamicTypeSize) var typeSize
    @AppStorage("accent16") private var accent = 0
    @State private var lifted = false
    var body: some View {
        let color = Look.colors.indices.contains(accent) ? Look.colors[accent] : Color.coral
        Button(action:add) {
            HStack(spacing:8) {
                VStack(alignment:.leading,spacing:5) {
                    Text("IPA import qilish").font(.title3.bold())
                    Text("IPA yoki TIPA tanlang").font(.footnote).foregroundStyle(.white.opacity(0.8))
                    Label("Import",systemImage:"square.and.arrow.down")
                        .font(.subheadline.bold()).padding(.horizontal,16).frame(minHeight:42)
                        .background(.tint,in:Capsule()).padding(.top,8)
                }
                Spacer(minLength:0)
                if !typeSize.isAccessibilitySize {
                    CrystalMark(color:color)
                        .offset(y:lifted && !reduce ? -4 : 1)
                        .animation(reduce ? nil : .easeInOut(duration:2.8).repeatForever(),value:lifted)
                        .onAppear { lifted = true }
                }
            }.foregroundStyle(.white).multilineTextAlignment(.leading).padding(18)
                .background(LinearGradient(colors:[color.opacity(0.17),color.opacity(0.34)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .background(Color.ink)
                .clipShape(RoundedRectangle(cornerRadius:24))
                .overlay(RoundedRectangle(cornerRadius:24).stroke(color.opacity(0.45)))
        }.buttonStyle(SpringPress()).accessibilityLabel("IPA yoki TIPA import qilish")
    }
}

struct OutputCard: View {
    let url:URL
    let install:(URL)->Void
    @State private var app:StoredApp?
    @State private var expanded = false
    var body:some View {
        VStack(spacing:16) {
            HStack(spacing:12) {
                AppTile(png:app?.originalIcon,side:54)
                VStack(alignment:.leading,spacing:4) {
                    Text(app?.title ?? url.lastPathComponent).font(.headline).lineLimit(1).truncationMode(.middle)
                    Text(app?.bundle ?? url.pathExtension.uppercased()).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    if let app { Text(app.subtitle).font(.caption2).foregroundStyle(.secondary) }
                }
                Spacer(minLength:0)
                ShareLink(item:url) { Image(systemName:"square.and.arrow.up").frame(width:44,height:44).accessibilityLabel("Ulashish") }
            }
            DisclosureGroup(isExpanded:$expanded) {
                Text(url.lastPathComponent).font(.footnote).textSelection(.enabled)
            } label: { Label("Ma’lumot",systemImage:"info.circle").font(.subheadline) }
            Button { install(url) } label: {
                Label("O‘rnatish",systemImage:"arrow.down.circle").font(.headline)
                    .frame(maxWidth:.infinity).padding(.vertical,12)
                    .background(.tint,in:Capsule())
            }.foregroundStyle(.white).buttonStyle(SpringPress())
        }.card().task(id:url) {
            let file = url
            let data = await Task.detached(priority:.utility) { try? StoredApp.inspectPackage(file).0 }.value
            if !Task.isCancelled { app = data }
        }
    }
}
