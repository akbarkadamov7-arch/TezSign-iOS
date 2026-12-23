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

struct ImportBanner: View {
    let add:()->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var lifted = false
    var body: some View {
        Button(action:add) {
            HStack(spacing:8) {
                VStack(alignment:.leading,spacing:6) {
                    Text("IPA import qilish").font(.title3.bold())
                    Text("Fayllardan tanlang").font(.subheadline)
                }
                Spacer()
                Image(systemName:"shippingbox.fill").font(.largeTitle)
                    .frame(width:63,height:63)
                    .background(.white.opacity(0.15),in:RoundedRectangle(cornerRadius:18))
                    .overlay(RoundedRectangle(cornerRadius:18).stroke(.white.opacity(0.38)))
                    .rotationEffect(.degrees(lifted && !reduce ? -6 : 12))
                    .offset(y:lifted && !reduce ? -5 : 0)
                    .animation(reduce ? nil : .easeInOut(duration:2.6).repeatForever(),value:lifted)
                    .onAppear { lifted = true }
                    .background {
                        ZStack {
                            ForEach(1..<15,id:\.self) { i in
                                Circle().stroke(.white.opacity(0.13)).frame(width:CGFloat(i*23),height:CGFloat(i*23))
                            }
                        }
                    }
            }.foregroundStyle(.white).multilineTextAlignment(.leading).padding(21)
                .background(.tint).background(Color.panel)
                .overlay(LinearGradient(colors:[.clear,.black.opacity(0.22)],startPoint:.leading,endPoint:.trailing).allowsHitTesting(false))
                .clipShape(RoundedRectangle(cornerRadius:25))
                .shadow(color:Color.coral.opacity(0.15),radius:12,y:6)
        }.buttonStyle(SpringPress())
    }
}

struct OutputCard: View {
    let url:URL
    let install:(URL)->Void
    @State private var app:StoredApp?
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
                ShareLink(item:url) { Image(systemName:"square.and.arrow.up").frame(width:36,height:40) }
            }
            Button { install(url) } label: {
                Label("O‘rnatish",systemImage:"arrow.down.circle").font(.headline)
                    .frame(maxWidth:.infinity).padding(.vertical,12)
                    .background(.quaternary,in:RoundedRectangle(cornerRadius:15))
            }.foregroundStyle(.tint).buttonStyle(SpringPress())
        }.card().task(id:url) {
            let file = url
            let data = await Task.detached(priority:.utility) { try? StoredApp.inspectPackage(file).0 }.value
            if !Task.isCancelled { app = data }
        }
    }
}
