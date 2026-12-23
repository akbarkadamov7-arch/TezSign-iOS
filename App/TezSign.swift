import SwiftUI
import UniformTypeIdentifiers
import Security

@main
struct TezSignApp: App {
    @AppStorage("type19") private var type = 0
    @AppStorage("accepted16") private var accepted = false
    @AppStorage("accent16") private var color = 0
    var body: some Scene {
        WindowGroup {
            Group {
                if accepted { Home() } else { Intro() }
            }.fontDesign(TypePicker.styles.indices.contains(type) ? TypePicker.styles[type] : .rounded).tint(Look.colors.indices.contains(color) ? Look.colors[color] : Color.coral).preferredColorScheme(.dark)
        }
    }
}

struct Home: View {
    @State private var tab = 0
    @State private var picking: SelectionKind?
    @State private var meter: SignMeter?
    @State private var kind = "ipa"
    @State private var cert = ""
    @State private var key: Data?
    @State private var profile: Data?
    @State private var keyName = ""
    @State private var profileName = ""
    @State private var password = ""
    @State private var job: Job?
    @State private var items: [StoredApp] = []
    @State private var current: StoredApp?
    @State private var busy = false
    @State private var error = ""
    @State private var destination = URL.documentsDirectory
    @State private var revision = 0
    @State private var installFile: URL?
    @State private var showingInstall = false

    @StateObject private var service = LocalInstall()
    @AppStorage("snow") var snow = true
    @AppStorage("lastLog17") var lastLog = ""
    @State private var downloading = false
    @State private var updatingSelf = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var bytes: Int64 = 0
    private let fm = FileManager.default

    var body: some View {
        ZStack {
            if tab == 0 {
            NavigationStack {
                Dashboard(items: items,add: { pick("ipa") },select: openApp,delete: erase)
                    .navigationDestination(item: $current) { app in
                        if let job {
                            AppEditor(app: app,job: Binding(get: { self.job ?? job },set: { self.job = $0 }),
                                      cert: cert,pick: { pick("dylib") },save: save,sign: sign,delete: { erase(app) })
                        }
                    }
            }
            } else if tab == 3 {
                NavigationStack {
                    SignedApps(revision:revision) { url in installFile = url; showingInstall = true }
                }
            } else if tab == 1 {
            NavigationStack {
                FileBrowser(folder: .documentsDirectory, choose: { url in
                    kind = url.pathExtension.lowercased()
                    if kind == "dylib" && job == nil { error = "Avval IPA tanlang"; return }
                    tab = ["p12","mobileprovision"].contains(kind) ? 2 : 0
                    receive(url)
                }, install: { url in installFile = url; showingInstall = true },
                add: { folder in destination = folder; pick("any") }, revision: revision)
            }
            } else {
            NavigationStack {
                ScrollView {
                    VStack(spacing:21) {
                        MenuBlock(title:"Asosiy") {
                            NavigationLink { Look() } label: {
                                MenuLine("Mavzu","Rang va shrift","paintpalette")
                            }
                            Divider().padding(.leading,45)
                            NavigationLink {
                            Form {
                            Section("Sertifikat") {
                        Link(destination: URL(string: "https://tezstore.uz")!) {
                            VStack(alignment: .leading,spacing: 6) {
                                Text("Sertifikatingiz yo‘qmi?").font(.subheadline).foregroundStyle(.primary)
                                Label("tezstore.uz orqali sotib olish",systemImage: "arrow.up.right.square")
                            }
                        }
                        if !cert.isEmpty {
                            ProfileCard().id(cert)
                            Text(cert)
                            Button("Sertifikatni o‘chirish", role: .destructive) {
                                if SecItemDelete(Credentials.query as CFDictionary) == errSecSuccess {
                                    cert = ""
                                    clearDraft()
                                } else { error = "O‘chirib bo‘lmadi" }
                            }
                        }
                        Button(keyName.isEmpty ? "P12 tanlash" : keyName) { pick("p12") }
                        SecureField("P12 paroli", text: $password)
                        Button(profileName.isEmpty ? "Mobileprovision tanlash" : profileName) { pick("mobileprovision") }
                        Button("Saqlash") {
                            guard let key, let profile else { return }
                            do {
                                let candidate = Credentials(key: key, profile: profile, password: password, name: keyName)
                                try candidate.inspect()
                                try candidate.save()
                                cert = keyName
                                clearDraft()
                            } catch { self.error = explain(error) }
                        }.disabled(key == nil || profile == nil)
                    }
                    Text("Bitta sertifikat ushbu iPhone’da saqlanadi. Yangisini saqlasangiz, avvalgisi almashtiriladi. Parol va profil saqlashdan oldin tekshiriladi.")
                        .font(.footnote).foregroundStyle(.secondary)
                            }.blackCanvas().navigationTitle("Sertifikat")
                            } label: {
                                MenuLine("Sertifikat",cert.isEmpty ? "P12 qo‘shish" : cert,"checkmark.seal")
                            }
                            Divider().padding(.leading,45)
                            NavigationLink { DefaultConfig() } label: {
                                MenuLine("Imzolash sozlamalari","Eksport, siqish va ruxsatlar","slider.horizontal.3")
                            }
                            Divider().padding(.leading,45)
                            NavigationLink {
                                Form {
                                    Label("Mahalliy o‘rnatish",systemImage:"checkmark.circle.fill").foregroundStyle(.tint)
                                    Text("IPA telefonda qoladi. O‘rnatish uchun api.palera.in orqali manifest olinadi. Har safar rozilik so‘raladi.")
                                }.blackCanvas().navigationTitle("O‘rnatish xizmati").navigationBarTitleDisplayMode(.inline)
                            } label: { MenuLine("O‘rnatish xizmati","Mahalliy o‘rnatish","iphone.gen3") }
                            Divider().padding(.leading,45)
                            NavigationLink { ActivityLog() } label: { MenuLine("Imzolash jurnali","","clock.arrow.circlepath") }
                        }
                        MenuBlock(title:"Fayllar") {
                            NavigationLink { FilePreferences() } label: {
                                MenuLine("Fayl menejeri",ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file),"folder")
                            }
                            Divider().padding(.leading,45)
                            Button { downloading = true } label: { MenuLine("IPA yuklab olish","","arrow.down.circle") }
                            Divider().padding(.leading,45)
                            Button { destination = .documentsDirectory; pick("any") } label: { MenuLine("Resurs import qilish","","square.and.arrow.down") }
                        }
                        MenuBlock(title:"TezSign") {
                            Button { updatingSelf = true } label: {
                                MenuLine("TezSign’ni yangilash","Yangi IPA faylidan","arrow.triangle.2.circlepath")
                            }
                            Divider().padding(.leading,45)
                            NavigationLink { Intro(review:true) } label: { MenuLine("Shartlar va maxfiylik","","lock.shield") }
                            Divider().padding(.leading,45)
                            Link(destination:URL(string:"https://tezstore.uz")!) { MenuLine("Tezstore","tezstore.uz","bag") }
                        }
                        Text("TezSign 2.3").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }.buttonStyle(SpringPress()).padding(17)
                }.background(Color.ink).navigationTitle("Sozlamalar").onAppear { reload() }
            }
            }
        }
        .animation(reduce ? nil : .easeInOut(duration:0.22),value:tab)
        .safeAreaInset(edge:.bottom,spacing:0) { Dock(selection:$tab) }
        .background(Color.black.ignoresSafeArea())
        .overlay { if snow && !reduce { Flakes() } }
        .disabled(busy)
        .overlay {
            if let meter { SigningOverlay(meter: meter) }
            else if busy { ProgressView("Ishlanmoqda…").padding(28).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18)) }
        }
        .onAppear {
            reload()
            do { items = try StoredApp.load(); cert = try Credentials.read()?.name ?? "" }
            catch { self.error = explain(error) }
        }

        .animation(reduce ? nil : .spring(duration: 0.4), value: job?.ipa)
        .animation(reduce ? nil : .easeInOut(duration: 0.22), value: busy)
        .sensoryFeedback(.success, trigger: showingInstall)
        .sheet(isPresented:$updatingSelf,onDismiss:{ reload() }) { SelfUpdate() }
        .sheet(isPresented:$downloading) {
            DownloadView { url in
                downloading = false
                reload()
                if UserDefaults.standard.bool(forKey:"autoImport17") {
                    kind = "ipa"
                    receive(url,download:true)
                } else { tab = 1 }
            }
        }
        .sheet(item: $picking) { selection in
            ImportPanel(kind: selection.id) { url in
                picking = nil
                kind = selection.id
                if let url { receive(url, imported: true) }
            }
        }
        .sheet(isPresented: $showingInstall) {
            if let installFile { InstallPanel(file: installFile, service: service) }
        }
        .onOpenURL { url in
            guard url.isFileURL, !busy, !updatingSelf else { return }
            kind = url.pathExtension.lowercased()
            guard ["ipa","tipa","mobileprovision","p12","dylib"].contains(kind) else { return }
            tab = ["mobileprovision","p12"].contains(kind) ? 2 : 0
            if kind == "tipa" { kind = "ipa" }
            receive(url)
        }
        .alert("TezSign", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) {
            Button("Yopish") { error = "" }
        } message: { Text(error) }
    }

    private func clearDraft() {
        key = nil
        profile = nil
        password = ""
        keyName = ""
        profileName = ""
    }

    private func reload() {
        revision += 1
        let urls = fm.enumerator(at: .documentsDirectory, includingPropertiesForKeys: [.fileSizeKey])
        var total: Int64 = 0
        while let item = urls?.nextObject() as? URL {
            total += Int64((try? item.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        bytes = total + items.reduce(Int64(0)) { $0 + $1.size }
    }

    private func pick(_ type: String) {
        kind = type
        picking = SelectionKind(id: type)
    }

    private func receive(_ source: URL, imported: Bool = false,download:Bool = false) {
        let ext = source.pathExtension.lowercased()
        let isApp = ["ipa","tipa"].contains(ext)
        let type = (kind == "any" || kind == "tipa") && isApp ? "ipa" : kind
        guard type == "any" || ext == type || (type == "ipa" && isApp) else {
            error = ".\(type) faylni tanlang"
            return
        }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                let folder = destination
                let local = try await Task.detached { () throws -> URL in
                    let scoped = source.startAccessingSecurityScopedResource()
                    defer { if scoped { source.stopAccessingSecurityScopedResource() } }
                    let manager = FileManager.default
                    let dir = type == "any" ? folder : manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                    guard (try source.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true else { throw Problem("Fayl tanlang") }
                    if type == "any" && ["p12","mobileprovision"].contains(source.pathExtension.lowercased()) { throw Problem("Sertifikatni Sozlamalar orqali tanlang") }
                    try manager.createDirectory(at: dir, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.complete])
                    let url = dir.appendingPathComponent(source.lastPathComponent)
                    try manager.copyItem(at: source, to: url)
                    if imported && !UserDefaults.standard.bool(forKey:"retainTemp17") && source.path.hasPrefix(manager.temporaryDirectory.path + "/") { try? manager.removeItem(at: source) }
                    return url
                }.value
                switch type {
                case "any": tab = 1; reload()
                case "ipa":
                    let saved = try await Task.detached { try StoredApp.store(local) }.value
                    items.insert(saved, at: 0)
                    if download && UserDefaults.standard.bool(forKey:"deleteDownload17") {
                        do { try fm.removeItem(at: source) } catch { self.error = "Import qilindi. Nusxani o‘chirib bo‘lmadi. " + explain(error) }
                    }
                    tab = 0
                    openApp(saved)
                    reload()
                case "dylib":
                    guard job != nil else { try? fm.removeItem(at:local); throw Problem("Avval loyiha tanlang.") }
                    if let old = job?.library, old.path.hasPrefix(fm.temporaryDirectory.path + "/") { try? fm.removeItem(at: old) }
                    job?.library = local
                default:
                    defer { try? fm.removeItem(at: local) }
                    guard let size = try local.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                          (1...4194304).contains(size) else { throw Problem("Sertifikat hajmi mos emas") }
                    let bytes = try Data(contentsOf: local)
                    if type == "p12" { key = bytes; keyName = local.lastPathComponent }
                    else { profile = bytes; profileName = local.lastPathComponent }
                }
            } catch { self.error = explain(error) }
        }
    }

    private func openApp(_ app: StoredApp) {
        if let library = job?.library, library.path.hasPrefix(fm.temporaryDirectory.path + "/") { try? fm.removeItem(at: library) }
        var work = Job(ipa:app.ipa,title:app.title,identifier:app.bundle,artwork:app.artwork)
        work.config = app.settings ?? .defaults
        work.sourceFormat = app.importedFormat ?? "ipa"
        work.displayTitle = app.title
        work.restoredIcon = app.originalIcon
        if let name = app.pluginName {
            work.library = app.directory.appendingPathComponent("Plugins").appendingPathComponent(name)
        }
        job = work
        current = app
    }

    private func erase(_ app: StoredApp) {
        do {
            try fm.removeItem(at: app.directory)
            if job?.ipa == app.ipa { current = nil; job = nil }
            items.removeAll { $0.id == app.id }
            reload()
        } catch { self.error = explain(error) }
    }

    private func save(_ request: Job) -> Bool {
        guard let index = items.firstIndex(where: { $0.ipa == request.ipa }) else { return false }
        guard !request.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              request.identifier.range(of: "^[a-zA-Z0-9-]+([.][a-zA-Z0-9-]+)*$",options: .regularExpression) != nil else {
            error = "Nom va Bundle ID ni tekshiring"
            return false
        }
        var app = items[index]
        app.title = request.title
        app.bundle = request.identifier
        app.artwork = request.artwork
        app.settings = request.config
        do {
            if let plugin = request.library {
                let dir = app.directory.appendingPathComponent("Plugins")
                try fm.createDirectory(at:dir,withIntermediateDirectories:true)
                let target = dir.appendingPathComponent(plugin.lastPathComponent)
                if plugin != target {
                    try Data(contentsOf:plugin,options:.mappedIfSafe).write(to:target,options:.atomic)
                }
                app.pluginName = plugin.lastPathComponent
            } else { app.pluginName = nil }
            try app.persist()
            if let old = items[index].pluginName, old != app.pluginName {
                try? fm.removeItem(at:app.directory.appendingPathComponent("Plugins").appendingPathComponent(old))
            }
            items[index] = app
            return true
        } catch { self.error = explain(error); return false }
    }

    private func sign(_ request: Job) {
        busy = true
        Task { @MainActor in
            let tracker = SignMeter()
            meter = tracker
            let previous = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
            defer {
                UIApplication.shared.isIdleTimerDisabled = previous
                meter = nil
                busy = false
            }
            do {
                installFile = try await Task.detached { try request.run(meter: tracker) }.value
                try? await Task.sleep(for: .milliseconds(380))
                current = nil
                lastLog = tracker.log
                showingInstall = request.config.showInstall
                reload()
                tab = 3
            } catch { self.error = tracker.snapshot.0 + "\n" + explain(error); lastLog = tracker.log + "\n" + self.error }
        }
    }
}

struct Options: View {
    @Binding var job: Job
    let pick: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LabeledContent("Nomi") { TextField("Nomi", text: $job.title).multilineTextAlignment(.trailing) }
            Divider()
            Label("Bundle ID",systemImage:"number").font(.caption).foregroundStyle(.secondary)
            TextField("Bundle ID", text: $job.identifier)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
        }.card()
        ConfigChoices(config:$job.config).card()
        VStack(alignment:.leading,spacing:14) {
                    Label("Ulangan plaginlar",systemImage:"puzzlepiece.fill").font(.headline)
                    Button(action: pick) { Label("Dylib qo‘shish", systemImage: "plus.circle") }
                    if let lib = job.library {
                        Text(lib.lastPathComponent)
                        Button("Olib tashlash", role: .destructive) {
                            if lib.path.hasPrefix(FileManager.default.temporaryDirectory.path + "/") { try? FileManager.default.removeItem(at:lib) }
                            job.library = nil
                        }
                    }
                    Text("Faqat o‘zingizga tegishli ilova va ishonchli kutubxonani tanlang.").font(.caption).foregroundStyle(.secondary)
        }.card()
    }
}
