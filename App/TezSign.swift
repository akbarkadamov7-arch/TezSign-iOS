import SwiftUI
import UniformTypeIdentifiers
import Security

@main
struct TezSignApp: App {
    @AppStorage("accepted16") private var accepted = false
    @AppStorage("accent16") private var color = 0
    var body: some Scene {
        WindowGroup {
            Group {
                if accepted { Home() } else { Intro() }
            }.tint(Look.colors.indices.contains(color) ? Look.colors[color] : Color.coral).preferredColorScheme(.dark)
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
    @AppStorage("snow") var snow = false
    @AppStorage("compress16") var compress = false
    @AppStorage("install16") var installDefault = true
    @AppStorage("urls16") var urls = false
    @AppStorage("game") var game = false
    @AppStorage("files") var files = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var bytes: Int64 = 0
    private let fm = FileManager.default

    var body: some View {
        ZStack {
            if tab == 0 {
            NavigationStack {
                Dashboard(items: items,cert: cert,add: { pick("ipa") },select: openApp,delete: erase)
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
                Form {
                    Section {
                        NavigationLink("Ilova mavzusi") { Look() }
                        NavigationLink("Sertifikat boshqaruvi") {
                            Form {
                            Section("Sertifikat") {
                        Link(destination: URL(string: "https://tezstore.uz")!) {
                            VStack(alignment: .leading,spacing: 6) {
                                Text("Sertifikatingiz yo‘qmi?").font(.subheadline).foregroundStyle(.primary)
                                Label("tezstore.uz orqali sotib olish",systemImage: "arrow.up.right.square")
                            }
                        }
                        if !cert.isEmpty {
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
                            }.navigationTitle("Sertifikat")
                        }
                        NavigationLink("Imzolash sozlamalari") {
                            Form {
                                Toggle("IPA’ni siqish",isOn:$compress)
                                Toggle("Imzolangach o‘rnatish oynasini ochish",isOn:$installDefault)
                                Toggle("URL sxemalarini olib tashlash",isOn:$urls)
                                Toggle("Game Mode", isOn: $game)
                                Toggle("Files’da ko‘rsatish", isOn: $files)
                                Text("Keyingi import uchun standart qiymatlar.")
                            }.navigationTitle("Imzolash")
                        }
                        Button("Resurs import qilish") { destination = .documentsDirectory; pick("any") }
                    }
                    Section {
                        NavigationLink("O‘rnatish xizmati") {
                            Form {
                                Label("Mahalliy o‘rnatish",systemImage:"checkmark.circle.fill").foregroundStyle(.tint)
                                Text("IPA telefonda qoladi. O‘rnatish uchun api.palera.in orqali manifest olinadi. Har safar rozilik so‘raladi.")
                            }.navigationTitle("O‘rnatish xizmati").navigationBarTitleDisplayMode(.inline)
                        }
                        NavigationLink("Shartlar va maxfiylik") { Intro(review:true) }
                        Link("Tezstore ↗", destination:URL(string:"https://tezstore.uz")!)
                        LabeledContent("Fayllar hajmi", value: ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                        Text("TezSign 1.6").foregroundStyle(.secondary)
                    }
                }.navigationTitle("Sozlamalar").onAppear { reload() }
            }
            }
        }
        .safeAreaInset(edge:.bottom,spacing:0) { Dock(selection:$tab) }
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
            guard url.isFileURL, !busy else { return }
            kind = url.pathExtension.lowercased()
            guard ["ipa","mobileprovision","p12","dylib"].contains(kind) else { return }
            tab = ["mobileprovision","p12"].contains(kind) ? 2 : 0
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

    private func receive(_ source: URL, imported: Bool = false) {
        let type = kind == "any" && source.pathExtension.lowercased() == "ipa" ? "ipa" : kind
        guard type == "any" || source.pathExtension.lowercased() == type else {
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
                    if imported && source.path.hasPrefix(manager.temporaryDirectory.path + "/") { try? manager.removeItem(at: source) }
                    return url
                }.value
                switch type {
                case "any": tab = 1; reload()
                case "ipa":
                    let saved = try await Task.detached { try StoredApp.store(local) }.value
                    items.insert(saved, at: 0)
                    tab = 0
                    openApp(saved)
                    reload()
                case "dylib":
                    if let old = job?.library { try? fm.removeItem(at: old) }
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
        if let library = job?.library { try? fm.removeItem(at: library) }
        job = Job(ipa: app.ipa, title: app.title, identifier: app.bundle, files: files, game: game, artwork: app.artwork)
        job?.removeURLs = urls
        job?.compress = compress
        job?.showInstall = installDefault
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
        do {
            try app.persist()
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
                showingInstall = request.showInstall
                reload()
                tab = 3
            } catch { self.error = tracker.snapshot.0 + "\n" + explain(error) }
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
            Text("Bundle ID").font(.caption).foregroundStyle(.secondary)
            TextField("Bundle ID", text: $job.identifier)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Divider()
            DisclosureGroup("Ulangan plaginlar") {
                VStack(alignment: .leading, spacing: 14) {
                    Button(action: pick) { Label("Dylib qo‘shish", systemImage: "plus.circle") }
                    if let lib = job.library {
                        Text(lib.lastPathComponent)
                        Button("Olib tashlash", role: .destructive) {
                            try? FileManager.default.removeItem(at: lib)
                            job.library = nil
                        }
                    }
                    Text("Faqat o‘zingizga tegishli ilova va ishonchli kutubxonani tanlang.").font(.caption).foregroundStyle(.secondary)
                }.padding(.top)
            }
        }.padding().background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}
