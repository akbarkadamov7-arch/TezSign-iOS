import SwiftUI
import ZIPFoundation

struct ActivityLog:View {
    @AppStorage("lastLog17") var log = ""
    @State private var copied = false
    var body:some View {
        ScrollView {
            Text(log.isEmpty ? "Hozircha imzolash bajarilmagan." : log)
                .font(.system(.footnote,design:.monospaced)).lineSpacing(6).textSelection(.enabled).card().padding()
        }.blackCanvas().navigationTitle("Imzolash jurnali").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button(copied ? "Nusxalandi" : "Nusxalash") {
                UIPasteboard.general.setItems([["public.utf8-plain-text":log]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(180)])
                copied = true
            }.disabled(log.isEmpty)
        }
    }
}

struct FilePreferences:View {
    @AppStorage("directApp17") var direct = true
    @AppStorage("retainTemp17") var retain = false
    @AppStorage("autoImport17") var auto = false
    @AppStorage("flat17") var flat = false
    @AppStorage("deleteDownload17") var clear = false
    var body:some View {
        Form {
            Section("Fayllar") {
                Toggle(".app papkasini bevosita ochish",isOn:$direct)
                Toggle("Importdan so‘ng vaqtinchalik nusxani tozalash",isOn:Binding(get:{ !retain },set:{ retain = !$0 }))
                Text("Asl faylingizga tegilmaydi.").font(.caption).foregroundStyle(.secondary)
            }
            Section("HTTPS orqali yuklash") {
                Toggle("Avtomatik import",isOn:$auto)
                Toggle("Bitta papkaga saqlash",isOn:$flat)
                Toggle("Importdan so‘ng yuklangan nusxani o‘chirish",isOn:$clear).disabled(!auto)
                Text("Faqat muvaffaqiyatli avtomatik importdan so‘ng TezSign yuklagan nusxa o‘chadi.").font(.caption).foregroundStyle(.secondary)
            }
        }.blackCanvas().navigationTitle("Fayl menejeri").navigationBarTitleDisplayMode(.inline)
    }
}

struct DownloadView:View {
    let done:(URL)->Void
    @AppStorage("flat17") var flat = false
    @State private var address = ""
    @State private var task:Task<Void,Never>?
    @State private var issue = ""
    @Environment(\.dismiss) var dismiss
    var body:some View {
        NavigationStack {
            Form {
                Section("To‘g‘ridan-to‘g‘ri HTTPS havolasi") {
                    TextField("https://…/App.ipa",text:$address).keyboardType(.URL)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                    Text("Faqat ishonchli manba va o‘zingizga tegishli IPA yoki TIPA faylini tanlang.").font(.footnote)
                    if task != nil { ProgressView("Yuklanmoqda…") }
                    else { Button("Yuklash") { start() } }
                    if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
                }
            }.blackCanvas().navigationTitle("IPA yuklash").toolbar { Button("Bekor qilish") { task?.cancel(); dismiss() } }
        }.onDisappear { task?.cancel() }
    }
    private func start() {
        guard let url = URL(string:address.trimmingCharacters(in:.whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", url.host != nil, url.user == nil, url.password == nil else {
            issue = "To‘g‘ri HTTPS manzilini kiriting."; return
        }
        issue = ""
        task = Task { @MainActor in
            defer { task = nil }
            do {
                let config = URLSessionConfiguration.ephemeral
                config.httpShouldSetCookies = false
                let session = URLSession(configuration:config)
                defer { session.invalidateAndCancel() }
                let (local,response) = try await session.download(from:url)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse, http.url?.scheme == "https", http.statusCode == 200 else {
                    throw Problem("Yuklab bo‘lmadi. Havolani tekshiring.")
                }
                let archive = try Archive(url:local,accessMode:.read)
                guard archive.contains(where:{ $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist") }) else { throw Problem("Havola IPA qaytarmadi.") }
                var dir = URL.documentsDirectory.appendingPathComponent("Downloads")
                if !flat { dir = dir.appendingPathComponent(String(Date().ISO8601Format().prefix(10))) }
                try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
                let ext = url.pathExtension.lowercased() == "tipa" ? "tipa" : "ipa"
                let stem = String(url.deletingPathExtension().lastPathComponent.filter { $0.isLetter || $0.isNumber }.prefix(40))
                let dest = dir.appendingPathComponent("\(stem)-\(UUID().uuidString.prefix(7)).\(ext)")
                try FileManager.default.moveItem(at:local,to:dest)
                done(dest)
            } catch { if !Task.isCancelled { issue = explain(error) } }
        }
    }
}

struct InstallSummary: View {
    let file:URL
    @ObservedObject var service:LocalInstall
    @State private var icon:Data?
    @State private var name = ""
    @State private var hasResources = false
    var body:some View {
        VStack(alignment:.center,spacing:12) {
            ZStack {
                Circle().stroke(.quaternary,lineWidth:7)
                Circle().trim(from:0,to:CGFloat(service.percent)/100)
                    .stroke(.tint,style:StrokeStyle(lineWidth:7,lineCap:.round)).rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration:0.16),value:service.percent)
                AppTile(png:icon,side:68)
            }.frame(width:106,height:106)
            Text(name).font(.headline)
            Text("\(service.percent)%").font(.title.bold().monospacedDigit()).foregroundStyle(.tint)
            VStack(alignment:.leading,spacing:10) {
                stage("IPA o‘qildi",!name.isEmpty)
                stage("Imzo fayllari mavjud",hasResources)
                stage("Manifest tayyor",service.percent >= 18)
                stage("IPA iOS’ga uzatildi",service.percent == 100)
            }
        }.frame(maxWidth:.infinity)
        .task(id:file) {
            do {
                let result = try await Task.detached { try StoredApp.inspectPackage(file) }.value
                name = result.0.title
                icon = result.0.originalIcon
                hasResources = result.1
            } catch { service.fail(explain(error)) }
        }
    }
    func stage(_ label:String,_ ready:Bool) -> some View {
        Label(label,systemImage:ready ? "checkmark.circle.fill" : "circle").font(.subheadline).foregroundStyle(ready ? Color.green : Color.secondary)
    }
}
