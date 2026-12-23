import SwiftUI
import UniformTypeIdentifiers
import Security

struct ImportPanel: UIViewControllerRepresentable {
    let callback: (URL?) -> Void
    class Delegate: NSObject, UIDocumentPickerDelegate {
        let done: (URL?) -> Void
        init(_ done: @escaping (URL?) -> Void) { self.done = done }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { done(nil) }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { done(urls.first) }
    }
    func makeCoordinator() -> Delegate { Delegate(callback) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: [.data, .content, .archive], asCopy: true)
        p.delegate = context.coordinator
        p.shouldShowFileExtensions = true
        return p
    }
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
}

struct InstallPanel: View {
    let file: URL
    @ObservedObject var service: LocalInstall
    @Binding var identity: SecIdentity?
    @AppStorage("tlsHost") var host = "localhost"
    @State private var picking = false
    @State private var password = ""
    @State private var data: Data?
    @State private var message = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Imzolangan IPA") {
                    Text(file.lastPathComponent)
                    ShareLink(item: file) { Label("Ulashish", systemImage: "square.and.arrow.up") }
                }
                Section("Mahalliy HTTPS") {
                    Text("iOS ishonadigan, tanlangan manzilga mos TLS server sertifikati kerak. Bu ilova imzolash sertifikatidan alohida. IPA iPhone ichida qoladi.").font(.footnote)
                    Picker("Manzil", selection: $host) {
                        Text("localhost").tag("localhost")
                        Text("127.0.0.1").tag("127.0.0.1")
                    }
                    if identity == nil {
                        Button(data == nil ? "TLS .p12 tanlash" : "TLS fayli tanlandi") { picking = true }
                        SecureField("TLS paroli", text: $password)
                    } else {
                        Button("TLS sertifikatini almashtirish") { service.stop(); identity = nil; data = nil }
                    }
                }
                Button {
                    do {
                        if identity == nil, let data {
                            var items: CFArray?
                            let options = [kSecImportExportPassphrase as String:password] as CFDictionary
                            guard SecPKCS12Import(data as CFData, options, &items) == errSecSuccess,
                                let entry = (items as? [[String:Any]])?.first,
                                let obj = entry[kSecImportItemIdentity as String] else { throw Problem("TLS paroli yoki P12 xato") }
                            identity = (obj as! SecIdentity)
                            password = ""
                            self.data = nil
                        }
                        guard let identity else { throw Problem("TLS sertifikatini tanlang") }
                        message = ""
                        try service.start(file, identity: identity, host: host)
                    } catch { message = error.localizedDescription }
                } label: { Label("Install", systemImage: "arrow.down.app.fill") }
                if !message.isEmpty { Text(message).foregroundStyle(.orange) }
                if !service.status.isEmpty {
                    Text(service.status)
                    Button("To‘xtatish") { service.stop() }
                }
            }.navigationTitle("O‘rnatish")
            .sheet(isPresented: $picking) {
                ImportPanel { url in
                    picking = false
                    guard let url else { return }
                    do {
                        guard url.pathExtension.lowercased() == "p12",
                              let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 4194304 else { throw Problem("TLS .p12 tanlang") }
                        data = try Data(contentsOf: url)
                        try? FileManager.default.removeItem(at: url)
                        message = ""
                    } catch { message = error.localizedDescription }
                }
            }
        }
    }
}

struct FileBrowser: View {
    let folder: URL
    let choose: (URL) -> Void
    let install: (URL) -> Void
    let add: (URL) -> Void
    let revision: Int
    @State private var list: [URL] = []
    @State private var query = ""
    @State private var name = ""
    @State private var creating = false
    @State private var directory = true
    @State private var error = ""
    @State private var selected = Set<URL>()
    @State private var editing = false
    @State private var confirm = false
    @AppStorage("order") private var order = 1
    private let fm = FileManager.default
    private func refresh() {
        do {
            list = try fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey,.fileSizeKey,.isDirectoryKey],options: .skipsHiddenFiles).sorted {
                if order == 1 {
                    return ((try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) >
                        ((try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
                }
                if order == 2 && $0.pathExtension != $1.pathExtension { return $0.pathExtension < $1.pathExtension }
                return $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending
            }
        } catch { self.error = error.localizedDescription }
    }
    private func row(_ u: URL) -> some View {
        let values = try? u.resourceValues(forKeys: [.fileSizeKey,.contentModificationDateKey])
        return HStack {
            if editing { Image(systemName: selected.contains(u) ? "checkmark.circle.fill" : "circle") }
            Image(systemName: u.hasDirectoryPath ? "folder.fill" : "doc.fill").font(.title).foregroundStyle(.blue)
            VStack(alignment: .leading) {
                Text(u.lastPathComponent).lineLimit(1).truncationMode(.middle).foregroundStyle(.primary)
                Text((u.hasDirectoryPath ? "Papka" : ByteCountFormatter.string(fromByteCount: Int64(values?.fileSize ?? 0), countStyle: .file)) + "  ·  " + (values?.contentModificationDate?.formatted(date: .numeric,time: .shortened) ?? "")).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }.contentShape(Rectangle())
    }
    var body: some View {
        List {
            ForEach(list.filter { query.isEmpty || $0.lastPathComponent.localizedCaseInsensitiveContains(query) }, id: \.self) { u in
                if editing {
                    Button { if selected.contains(u) { selected.remove(u) } else { selected.insert(u) } } label: { row(u) }
                } else if u.hasDirectoryPath {
                    NavigationLink { FileBrowser(folder: u, choose: choose, install: install, add: add, revision: revision) } label: { row(u) }
                } else {
                    Menu {
                        if u.pathExtension.lowercased() == "ipa" {
                            Button("Imzolash") { choose(u) }
                            Button("Install") { install(u) }
                        } else if ["dylib","p12","mobileprovision"].contains(u.pathExtension.lowercased()) {
                            Button("Tanlash") { choose(u) }
                        }
                        ShareLink(item: u)
                        Button("O‘chirish", role: .destructive) { selected = [u]; confirm = true }
                    } label: { row(u) }
                }
            }
        }.listStyle(.plain)
        .overlay { if list.isEmpty { Button("＋  Import") { add(folder) }.buttonStyle(.borderedProminent) } }
        .navigationTitle(folder == URL.documentsDirectory ? "Fayllar" : folder.lastPathComponent)
        .searchable(text: $query, prompt: "Qidirish")
        .toolbar {
            if editing {
                Button("O‘chirish", role: .destructive) { confirm = true }.disabled(selected.isEmpty)
                Button("Tayyor") { editing = false; selected.removeAll() }
            } else {
                Menu {
                    Button("Tanlash") { editing = true }
                    Button("Import") { add(folder) }
                    Button("Yangi papka") { directory = true; name = ""; creating = true }
                    Button("Yangi fayl") { directory = false; name = ""; creating = true }
                    Picker("Saralash", selection: $order) {
                        Text("Nomi").tag(0)
                        Text("Vaqti").tag(1)
                        Text("Turi").tag(2)
                    }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
        .onAppear { refresh() }.onChange(of: order) { refresh() }.onChange(of: revision) { refresh() }
        .alert("Nomi", isPresented: $creating) {
            TextField("Nom kiriting", text: $name)
            Button("Yaratish") {
                do {
                    let dest = folder.appendingPathComponent(name)
                    guard !name.isEmpty, !name.hasPrefix("."), !name.contains("/"), !fm.fileExists(atPath: dest.path) else { throw Problem("Boshqa nom tanlang") }
                    if directory { try fm.createDirectory(at: dest, withIntermediateDirectories: false) }
                    else { try Data().write(to: dest, options: .withoutOverwriting) }
                    refresh()
                } catch { self.error = error.localizedDescription }
            }
            Button("Bekor qilish", role: .cancel) {}
        }
        .confirmationDialog("Tanlangan fayllar o‘chirilsinmi?", isPresented: $confirm, titleVisibility: .visible) {
            Button("O‘chirish", role: .destructive) {
                do { for u in selected { try fm.removeItem(at: u) } } catch { self.error = error.localizedDescription }
                selected.removeAll(); editing = false; refresh()
            }
        }
        .alert("Xatolik", isPresented: Binding(get: { !error.isEmpty },set: { _ in error = "" })) { Button("OK") {} } message: { Text(error) }
    }
}
