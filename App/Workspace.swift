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

struct OutputCard: View {
    let url:URL
    var pieces:[Frost] = []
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
        }.card(pieces).task(id:url) {
            let file = url
            let data = await Task.detached(priority:.utility) { try? StoredApp.inspectPackage(file).0 }.value
            if !Task.isCancelled { app = data }
        }
    }
}
