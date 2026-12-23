import SwiftUI
import UniformTypeIdentifiers
import Security

@main
struct TezSignApp: App {
    var body: some Scene {
        WindowGroup { Home().tint(.blue) }
    }
}

struct Home: View {
    @State private var tab = 0
    @State private var picking = false
    @State private var kind = "ipa"
    @State private var cert = ""
    @State private var key: Data?
    @State private var profile: Data?
    @State private var keyName = ""
    @State private var profileName = ""
    @State private var password = ""
    @State private var job: Job?
    @State private var busy = false
    @State private var error = ""
    @State private var destination = URL.documentsDirectory
    @State private var revision = 0
    @State private var installFile: URL?
    @State private var showingInstall = false
    @State private var identity: SecIdentity?
    @StateObject private var service = LocalInstall()
    @AppStorage("theme") var theme = 0
    @AppStorage("game") var game = false
    @AppStorage("files") var files = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var bytes: Int64 = 0
    private let fm = FileManager.default

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Label("TezSign", systemImage: "bolt.fill")
                            .font(.largeTitle.bold()).foregroundStyle(.primary, .blue)
                        HStack {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Sertifikat").foregroundStyle(.white.opacity(0.8))
                                Text(cert.isEmpty ? "Tanlanmagan" : cert).font(.title2.bold())
                                Text(cert.isEmpty ? "Sozlamalarda qo‘shing" : "Keychain’da saqlangan")
                                    .font(.footnote)
                            }
                            Spacer()
                            Image(systemName: cert.isEmpty ? "shield" : "checkmark.shield.fill")
                                .symbolEffect(.bounce, value: cert).font(.system(size: 66)).foregroundStyle(.primary, .blue)
                        }
                        .foregroundStyle(.white).padding(22).frame(minHeight: 160)
                        .background(LinearGradient(colors: [.blue, .indigo, .black], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26))
                        Button { pick("ipa") } label: {
                            Label("IPA import qilish", systemImage: "square.and.arrow.down")
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                        }.buttonStyle(.borderedProminent).controlSize(.large)
                        Text("Ilovalar").font(.title2.bold())
                        if let installFile, fm.fileExists(atPath: installFile.path) {
                            Button { showingInstall = true } label: { Label("Install · " + installFile.lastPathComponent, systemImage: "arrow.down.app.fill") }
                        }
                        if let job {
                            Label(job.ipa.lastPathComponent, systemImage: "app.fill").font(.headline)
                            Options(job: Binding(get: { self.job ?? job }, set: { self.job = $0 }),
                                    pick: { pick("dylib") })
                            Button { sign(job) } label: {
                                Label("Imzolash", systemImage: "signature").frame(maxWidth: .infinity)
                            }.buttonStyle(.borderedProminent).controlSize(.large).disabled(cert.isEmpty)
                        } else {
                            ContentUnavailableView("IPA tanlang", systemImage: "square.stack.3d.up",
                                description: Text("Imzolash sozlamalari shu yerda ochiladi."))
                        }
                    }.padding(20)
                }.background(Color(uiColor: .systemGroupedBackground))
            }.tabItem { Label("Asosiy", systemImage: "house.fill") }.tag(0)
            NavigationStack {
                FileBrowser(folder: .documentsDirectory, choose: { url in
                    kind = url.pathExtension.lowercased()
                    if kind == "dylib" && job == nil { error = "Avval IPA tanlang"; return }
                    tab = ["p12","mobileprovision"].contains(kind) ? 2 : 0
                    receive(url)
                }, install: { url in installFile = url; showingInstall = true },
                add: { folder in destination = folder; pick("any") }, revision: revision)
            }.tabItem { Label("Fayllar", systemImage: "folder") }.tag(1)
            NavigationStack {
                Form {
                    Section {
                        NavigationLink("Sertifikat boshqaruvi") {
                            Form {
                            Section("Sertifikat") {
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
                                try Credentials(key: key, profile: profile, password: password, name: keyName).save()
                                cert = keyName
                                clearDraft()
                            } catch { self.error = error.localizedDescription }
                        }.disabled(key == nil || profile == nil)
                    }
                    Text("Bitta sertifikat ushbu iPhone’da saqlanadi. Yangisini saqlasangiz, avvalgisi almashtiriladi. Parol imzolash vaqtida tekshiriladi.")
                        .font(.footnote).foregroundStyle(.secondary)
                            }.navigationTitle("Sertifikat")
                        }
                        NavigationLink("Imzolash sozlamalari") {
                            Form {
                                Toggle("Game Mode", isOn: $game)
                                Toggle("Files’da ko‘rsatish", isOn: $files)
                                Text("Keyingi import uchun standart qiymatlar.")
                            }.navigationTitle("Imzolash")
                        }
                        Button("Resurs import qilish") { destination = .documentsDirectory; pick("any") }
                    }
                    Section {
                        Picker("Mavzu", selection: $theme) {
                            Text("Premium Dark").tag(0)
                            Text("Yorug‘").tag(1)
                            Text("Tizim").tag(2)
                        }
                        LabeledContent("Fayllar hajmi", value: ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                        Text("TezSign 1.1").foregroundStyle(.secondary)
                    }
                }.navigationTitle("Sozlamalar").onAppear { reload() }
            }.tabItem { Label("Sozlamalar", systemImage: "gearshape") }.tag(2)
        }
        .disabled(busy)
        .overlay {
            if busy { ProgressView("Ishlanmoqda…").padding(28).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18)) }
        }
        .onAppear {
            reload()
            do { cert = try Credentials.read()?.name ?? "" }
            catch { self.error = error.localizedDescription }
        }
        .preferredColorScheme(theme == 0 ? .dark : theme == 1 ? .light : nil)
        .animation(reduce ? nil : .spring(duration: 0.4), value: job?.ipa)
        .animation(reduce ? nil : .easeInOut(duration: 0.22), value: busy)
        .sensoryFeedback(.success, trigger: showingInstall)
        .sheet(isPresented: $picking) {
            ImportPanel { url in
                picking = false
                if let url { receive(url, imported: true) }
            }
        }
        .sheet(isPresented: $showingInstall) {
            if let installFile { InstallPanel(file: installFile, service: service, identity: $identity) }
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
        bytes = total
    }

    private func pick(_ type: String) {
        kind = type
        picking = true
    }

    private func receive(_ source: URL, imported: Bool = false) {
        let type = kind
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
                    if let old = job {
                        try? fm.removeItem(at: old.ipa)
                        if let lib = old.library { try? fm.removeItem(at: lib) }
                    }
                    job = Job(ipa: local, files: files, game: game)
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
            } catch { self.error = error.localizedDescription }
        }
    }

    private func sign(_ request: Job) {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                installFile = try await Task.detached { try request.run() }.value
                showingInstall = true
                reload()
                tab = 1
            } catch { self.error = error.localizedDescription }
        }
    }
}

struct Options: View {
    @Binding var job: Job
    let pick: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextField("Yangi nom (ixtiyoriy)", text: $job.title)
            Divider()
            TextField("Bundle ID (ixtiyoriy)", text: $job.identifier)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Divider()
            DisclosureGroup("Qo‘shimcha funksiyalar") {
                VStack(alignment: .leading, spacing: 14) {
                    Toggle("Game Mode", isOn: $job.game)
                    Text("Mos o‘yinlarda rejimni iOS boshqaradi.").font(.caption).foregroundStyle(.secondary)
                    Toggle("Files’da ko‘rsatish", isOn: $job.files)
                    Text("Documents ichidagi fayllarni ko‘rish va tahrirlash mumkin bo‘ladi.").font(.caption).foregroundStyle(.secondary)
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
