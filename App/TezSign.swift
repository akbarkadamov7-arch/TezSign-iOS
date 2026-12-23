import SwiftUI
import UniformTypeIdentifiers
import Security

@main
struct TezSignApp: App {
    var body: some Scene {
        WindowGroup { Home().preferredColorScheme(.dark).tint(.blue) }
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
    @State private var results: [URL] = []
    private let fm = FileManager.default

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Label("TezSign", systemImage: "bolt.fill")
                            .font(.largeTitle.bold()).foregroundStyle(.white, .blue)
                        HStack {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Sertifikat").foregroundStyle(.white.opacity(0.8))
                                Text(cert.isEmpty ? "Tanlanmagan" : cert).font(.title2.bold())
                                Text(cert.isEmpty ? "Sozlamalarda qo‘shing" : "Keychain’da saqlangan")
                                    .font(.footnote)
                            }
                            Spacer()
                            Image(systemName: cert.isEmpty ? "shield" : "checkmark.shield.fill")
                                .font(.system(size: 66)).foregroundStyle(.white, .blue)
                        }
                        .padding(22).frame(minHeight: 160)
                        .background(LinearGradient(colors: [.blue, .indigo, .black], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26))
                        Button { pick("ipa") } label: {
                            Label("IPA import qilish", systemImage: "square.and.arrow.down")
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                        }.buttonStyle(.borderedProminent).controlSize(.large)
                        Text("Ilovalar").font(.title2.bold())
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
                }.background(Color(white: 0.045))
            }.tabItem { Label("Asosiy", systemImage: "house.fill") }.tag(0)
            NavigationStack {
                List {
                    ForEach(results, id: \.self) { file in
                        ShareLink(item: file) { Label(file.lastPathComponent, systemImage: "square.and.arrow.up") }
                    }.onDelete { offsets in
                        do {
                            for index in offsets { try fm.removeItem(at: results[index]) }
                        } catch { self.error = error.localizedDescription }
                        reload()
                    }
                }.overlay {
                    if results.isEmpty { ContentUnavailableView("Fayllar yo‘q", systemImage: "folder") }
                }.navigationTitle("Imzolangan IPA")
            }.tabItem { Label("Fayllar", systemImage: "folder") }.tag(1)
            NavigationStack {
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
                }.navigationTitle("Sozlamalar")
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
        .fileImporter(isPresented: $picking, allowedContentTypes: [.item]) { result in
            do { receive(try result.get()) } catch { self.error = error.localizedDescription }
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
        do {
            results = try fm.contentsOfDirectory(at: .documentsDirectory, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "ipa" }
        } catch { self.error = error.localizedDescription }
    }

    private func pick(_ type: String) {
        kind = type
        picking = true
    }

    private func receive(_ source: URL) {
        let type = kind
        guard source.pathExtension.lowercased() == type else {
            error = ".\(type) faylni tanlang"
            return
        }
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                let local = try await Task.detached { () throws -> URL in
                    let scoped = source.startAccessingSecurityScopedResource()
                    defer { if scoped { source.stopAccessingSecurityScopedResource() } }
                    let manager = FileManager.default
                    let dir = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                    try manager.createDirectory(at: dir, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.complete])
                    let url = dir.appendingPathComponent(source.lastPathComponent)
                    try manager.copyItem(at: source, to: url)
                    return url
                }.value
                switch type {
                case "ipa":
                    if let old = job {
                        try? fm.removeItem(at: old.ipa)
                        if let lib = old.library { try? fm.removeItem(at: lib) }
                    }
                    job = Job(ipa: local)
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
                _ = try await Task.detached { try request.run() }.value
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
        }.padding().background(Color(white: 0.105), in: RoundedRectangle(cornerRadius: 18))
    }
}
