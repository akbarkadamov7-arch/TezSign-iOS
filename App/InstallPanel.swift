import SwiftUI

/// Imzolangan ilovani o‘rnatish: logo, nom va bitta tugma. Nima yuborilishi kirish sahifasida aytiladi.
struct InstallPanel: View {
    let file:URL
    @ObservedObject var service:LocalInstall
    @Environment(\.dismiss) private var dismiss
    @State private var icon:Data?
    @State private var name = ""
    @State private var unsigned = false

    private var done:Bool { service.percent == 100 && !service.failure }
    private var running:Bool { service.active && !done }
    private var note:String {
        service.status.isEmpty && unsigned ? "Bu IPA’da imzo topilmadi. Avval imzolang." : service.status
    }

    var body: some View {
        ScrollView {
            VStack(spacing:6) {
                InstallRing(icon:icon,percent:service.percent,idle:!running && !done).padding(.bottom,10)
                Text(name.isEmpty ? " " : name).font(.title2.bold())
                Text(note).font(.subheadline)
                    .foregroundStyle(service.failure || service.status.isEmpty ? Color.orange : Color.secondary)
                    .textSelection(.enabled).accessibilityAddTraits(.updatesFrequently)
            }.multilineTextAlignment(.center).frame(maxWidth:.infinity).padding(.top,34).padding(.horizontal,24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge:.bottom) { button.padding(.horizontal,24).padding(.vertical,12) }
        .presentationDetents([.height(370),.large]).presentationDragIndicator(.visible)
        .presentationBackground(Color.panel)
        .interactiveDismissDisabled(running)
        .onDisappear { service.stop() }
        .task(id:file) { await load() }
    }

    private var button: some View {
        Group {
            if running {
                Button(role:.destructive) { service.stop() } label: { wide(Text("To‘xtatish")) }.buttonStyle(.bordered)
            } else if done {
                Button { dismiss() } label: { wide(Text("Tayyor")) }.buttonStyle(.borderedProminent)
            } else {
                Button { install() } label: { wide(Label("O‘rnatish",systemImage:"arrow.down.circle")) }.buttonStyle(.borderedProminent)
            }
        }.controlSize(.large).buttonBorderShape(.capsule)
    }

    private func wide<Content:View>(_ content:Content) -> some View {
        content.font(.headline).frame(maxWidth:.infinity,minHeight:32)
    }

    private func install() {
        do { try service.start(file) }
        catch { service.fail(explain(error)) }
    }

    private func load() async {
        do {
            let package = file
            let result = try await Task.detached { try StoredApp.inspectPackage(package) }.value
            name = result.0.title
            icon = result.0.originalIcon
            unsigned = !result.1
        } catch { service.fail(explain(error)) }
    }
}

/// Logo atrofidagi foiz halqasi. O‘rnatish boshlanmaguncha faqat logo ko‘rinadi.
private struct InstallRing: View {
    let icon:Data?
    let percent:Int
    let idle:Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            Group {
                Circle().stroke(.quaternary,lineWidth:7)
                Circle().trim(from:0,to:CGFloat(percent)/100)
                    .stroke(.tint,style:StrokeStyle(lineWidth:7,lineCap:.round)).rotationEffect(.degrees(-90))
            }.opacity(idle ? 0 : 1)
            AppTile(png:icon,side:96).scaleEffect(idle ? 1 : 0.75)
        }.frame(width:124,height:124)
        .animation(reduce ? nil : .easeOut(duration:0.2),value:idle)
        .animation(reduce ? nil : .easeOut(duration:0.16),value:percent)
        .accessibilityHidden(true)
    }
}
