import SwiftUI
import UniformTypeIdentifiers
import Security

@main
struct TezSignApp: App {
    @AppStorage("type19") private var type = 1
    @AppStorage("accepted16") private var accepted = false
    @AppStorage("guided24") private var guided = false
    @AppStorage("accent16") private var color = 0
    /// Shartlar yoki qo‘llanma ochiq payt kelgan fayl: bosh ekran ochilganda import qilinadi.
    @State private var waiting: URL?
    var body: some Scene {
        WindowGroup {
            Group {
                if !accepted { Intro().onOpenURL { waiting = $0 } }
                else if !guided { Guide { guided = true }.onOpenURL { waiting = $0 } }
                else { Home(waiting:$waiting) }
            }.modifier(WinterScope()).fontDesign(TypePicker.styles.indices.contains(type) ? TypePicker.styles[type] : .default).tint(Look.colors.indices.contains(color) ? Look.colors[color] : Color.coral).preferredColorScheme(.dark)
        }
    }
}

struct Home: View {
    @Binding var waiting: URL?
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
    @State private var confirmRemoval = false
    @State private var certRevision = 0
    @AppStorage("lastLog17") var lastLog = ""
    @State private var downloading = false
    @State private var updatingSelf = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.winter) private var winter
    @State private var bytes: Int64 = 0
    private let fm = FileManager.default

    var body: some View {
        TabView(selection:$tab) {
            NavigationStack {
                Dashboard(items: items,add: { pick("ipa") },select: openApp,delete: erase)
                    .navigationDestination(item: $current) { app in
                        if let job {
                            AppEditor(app: app,job: Binding(get: { self.job ?? job },set: { self.job = $0 }),
                                      cert: cert,pick: { pick("dylib") },save: save,sign: sign,delete: { erase(app) })
                        }
                    }
            }.tabItem { Label("Loyihalar",systemImage:"shippingbox") }.tag(0)
                NavigationStack {
                    SignedApps(revision:revision) { url in installFile = url; showingInstall = true }
                }.tabItem { Label("Ilovalar",systemImage:"square.grid.2x2") }.tag(3)
            NavigationStack {
                FileBrowser(folder: .documentsDirectory, choose: { url in
                    kind = url.pathExtension.lowercased()
                    if kind == "dylib" && job == nil { error = "Avval IPA tanlang"; return }
                    tab = ["p12","mobileprovision"].contains(kind) ? 2 : 0
                    receive(url)
                }, install: { url in installFile = url; showingInstall = true },
                add: { folder in destination = folder; pick("any") }, revision: revision)
            }.tabItem { Label("Fayllar",systemImage:"folder") }.tag(1)
            NavigationStack {
                ScrollView {
                    VStack(spacing:21) {
                        MenuBlock(title:"Asosiy",pieces:[.topLeft,.topRightDust]) {
                            NavigationLink { Look() } label: {
                                MenuLine("Mavzu",winter ? "Qishki, rang va shrift" : "Rang va shrift","paintpalette")
                            }
                            Divider().padding(.leading,45)
                            NavigationLink {
                                certificatePage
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
                        MenuBlock(title:"Fayllar",pieces:[.topRight,.bottomLeftDust]) {
                            NavigationLink { FilePreferences() } label: {
                                MenuLine("Fayl menejeri",ByteCountFormatter.string(fromByteCount:bytes,countStyle:.file),"folder")
                            }
                            Divider().padding(.leading,45)
                            Button { downloading = true } label: { MenuLine("IPA yuklab olish","","arrow.down.circle") }
                            Divider().padding(.leading,45)
                            Button { destination = .documentsDirectory; pick("any") } label: { MenuLine("Resurs import qilish","","square.and.arrow.down") }
                        }
                        MenuBlock(title:"TezSign",pieces:[.topLeftDust,.bottomRightDust]) {
                            Button { updatingSelf = true } label: {
                                MenuLine("TezSign’ni yangilash","Yangi IPA faylidan","arrow.triangle.2.circlepath")
                            }
                            Divider().padding(.leading,45)
                            NavigationLink { Guide(review:true) } label: { MenuLine("Qo‘llanma","Import, sertifikat, ikkinchi nusxa","book") }
                            Divider().padding(.leading,45)
                            NavigationLink { CommunityPage() } label: { MenuLine("Hamjamiyat",CommunityLinks.summary,"person.2") }
                            Divider().padding(.leading,45)
                            NavigationLink { Intro(review:true) } label: { MenuLine("Shartlar va maxfiylik","","lock.shield") }
                            Divider().padding(.leading,45)
                            Link(destination:URL(string:"https://tezstore.uz")!) { MenuLine("Tezstore","tezstore.uz","bag") }
                        }
                        Text("TezSign 2.4").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }.buttonStyle(.plain).padding(.horizontal,20).padding(.vertical,12)
                }.background(Backdrop()).overlay { Snowfall() }.navigationTitle("Sozlamalar").onAppear { reload() }
            }.tabItem { Label("Sozlamalar",systemImage:"gearshape") }.tag(2)
        }
        .sensoryFeedback(.selection,trigger:tab)
        .background(Color.black.ignoresSafeArea())
        .disabled(busy)
        .overlay {
            if let meter { SigningOverlay(meter: meter) }
            else if busy { ProgressView("Ishlanmoqda…").padding(28).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18)) }
        }
        .onAppear {
            reload()
            do { items = try StoredApp.load(); cert = try Credentials.read()?.name ?? "" }
            catch { self.error = explain(error) }
            if let url = waiting { waiting = nil; openIncoming(url) }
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
        .onOpenURL { openIncoming($0) }
        .alert("TezSign", isPresented: Binding(get: { !error.isEmpty }, set: { if !$0 { error = "" } })) {
            Button("Yopish") { error = "" }
        } message: { Text(error) }
    }

    /// Boshqa ilovadan ochilgan fayl.
    private func openIncoming(_ url: URL) {
        guard url.isFileURL, !busy, !updatingSelf else { return }
        kind = url.pathExtension.lowercased()
        guard ["ipa","tipa","mobileprovision","p12","dylib"].contains(kind) else { return }
        tab = ["mobileprovision","p12"].contains(kind) ? 2 : 0
        if kind == "tipa" { kind = "ipa" }
        receive(url)
    }

    private var certificatePage: some View {
        Form {
            if !cert.isEmpty {
                ProfileCard().id(certRevision)
                Section("Saqlangan sertifikat") {
                    Text(cert).font(.footnote).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                    Button("Sertifikatni o‘chirish",role:.destructive) { confirmRemoval = true }
                }
            }
            Section {
                Button { pick("p12") } label: {
                    Label(keyName.isEmpty ? "P12 tanlash" : keyName,systemImage:"key")
                        .font(.subheadline).frame(minHeight:44)
                }
                SecureField("P12 paroli",text:$password).frame(minHeight:44)
                Button { pick("mobileprovision") } label: {
                    Label(profileName.isEmpty ? "Profil tanlash" : profileName,systemImage:"doc.badge.gearshape")
                        .font(.subheadline).frame(minHeight:44)
                }
                Button("Saqlash") {
                    guard let key, let profile else { return }
                    do {
                        let candidate = Credentials(key:key,profile:profile,password:password,name:keyName)
                        try candidate.inspect()
                        try candidate.save()
                        cert = keyName
                        certRevision += 1
                        clearDraft()
                    } catch { self.error = explain(error) }
                }.disabled(key == nil || profile == nil)
            } header: {
                Text(cert.isEmpty ? "Sertifikat qo‘shish" : "Sertifikatni almashtirish")
            } footer: {
                Text("Saqlashdan oldin parol va profil tekshiriladi. Yangi sertifikat avvalgisini almashtiradi.")
            }
            Section {
                Link(destination:URL(string:"https://tezstore.uz")!) {
                    Label("Tezstore’dan sertifikat olish",systemImage:"arrow.up.right.square")
                        .font(.subheadline).frame(minHeight:44)
                }
            }
        }
        .buttonStyle(.automatic)
        .blackCanvas().navigationTitle("Sertifikat").navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden,for:.tabBar)
        .scrollDismissesKeyboard(.interactively)
        .confirmationDialog("Saqlangan sertifikat o‘chirilsinmi?",isPresented:$confirmRemoval,titleVisibility:.visible) {
            Button("O‘chirish",role:.destructive) {
                if SecItemDelete(Credentials.query as CFDictionary) == errSecSuccess {
                    cert = ""
                    clearDraft()
                } else { error = "O‘chirib bo‘lmadi" }
            }
        }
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
    var body:some View {
        Section("Ilova ma’lumotlari") {
            TextField("Nomi",text:$job.title).accessibilityLabel("Ilova nomi")
            VStack(alignment:.leading,spacing:6) {
                Text("Bundle ID").font(.caption).foregroundStyle(.secondary)
                TextField("Bundle ID",text:$job.identifier,axis:.vertical)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .font(.subheadline.monospaced())
            }.padding(.vertical,5)
        }
        Section("Eksport") {
            configMenus
        }
        Section {
            if let lib = job.library {
                Text(lib.lastPathComponent).font(.subheadline).textSelection(.enabled)
                Button("Olib tashlash",role:.destructive) {
                    if lib.path.hasPrefix(FileManager.default.temporaryDirectory.path + "/") { try? FileManager.default.removeItem(at:lib) }
                    job.library = nil
                }
            }
            Button(action:pick) {
                Label(job.library == nil ? "Dylib qo‘shish" : "Dylib almashtirish",systemImage:"plus.circle")
            }
        } header: { Text("Plaginlar") } footer: { Text("Faqat ishonchli kutubxonani tanlang.") }
    }

    private var configMenus:some View {
        Group {
            Picker("Format",selection:$job.config.format) {
                Text("Asl").tag(0)
                Text("IPA").tag(1)
                Text("TIPA").tag(2)
            }
            Picker("Siqish",selection:$job.config.level) {
                Text("Tez").tag(0)
                Text("Standart").tag(1)
                Text("Maksimal").tag(2)
            }
        }.pickerStyle(.menu)
    }
}
