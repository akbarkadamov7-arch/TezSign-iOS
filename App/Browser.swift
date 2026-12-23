import SwiftUI
import UniformTypeIdentifiers
import Security

struct SelectionKind: Identifiable {
    let id: String
}

struct ImportPanel: UIViewControllerRepresentable {
    let kind: String
    private var allowed: [UTType] {
        if kind == "any" { return [.data] }
        let tagged = UTType.types(tag: kind, tagClass: .filenameExtension, conformingTo: .data)
        var types = tagged.filter { type in
            ![UTType.data, .content, .archive, .item, .zip, .executable].contains(type)
        }
        if kind == "ipa" {
            types += UTType.types(tag:"tipa",tagClass:.filenameExtension,conformingTo:.data)
        }
        if kind == "p12" { types.append(.pkcs12) }
        if let own = UTType("uz.akbar.tezsign." + kind) { types.append(own) }
        if types.isEmpty, let standard = UTType(filenameExtension: kind) { types.append(standard) }
        return Array(Set(types))
    }
    let callback: (URL?) -> Void
    class Delegate: NSObject, UIDocumentPickerDelegate {
        let done: (URL?) -> Void
        init(_ done: @escaping (URL?) -> Void) { self.done = done }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { done(nil) }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { done(urls.first) }
    }
    func makeCoordinator() -> Delegate { Delegate(callback) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: allowed, asCopy: true)
        p.allowsMultipleSelection = false
        p.delegate = context.coordinator
        p.shouldShowFileExtensions = true
        return p
    }
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
}

struct InstallPanel: View {
    let file: URL
    @ObservedObject var service: LocalInstall
    @State private var approved = false
    var body: some View {
        NavigationStack {
            Form {
                Section("IPA") {
                    InstallSummary(file:file,service:service)
                    Text(file.lastPathComponent)
                    ShareLink(item: file) { Label("Ulashish", systemImage: "square.and.arrow.up") }
                }
                Section("Mahalliy o‘rnatish · Sinov") {
                    Label("IPA iPhone’da qoladi",systemImage: "lock.shield.fill")
                    Text("«O‘rnatish» bosilganda api.palera.in saytiga faqat Bundle ID, versiya, mahalliy port va vaqtinchalik yo‘l yuboriladi. Imzolash kaliti va parol yuborilmaydi.").font(.footnote)
                    Text("Internet kerak. iOS mahalliy manzilni rad qilishi mumkin.").font(.footnote).foregroundStyle(.secondary)
                    Toggle("Manifest uchun ma’lumot yuborishga roziman", isOn: $approved)
                    Button {
                        do { try service.start(file) }
                        catch { service.fail(explain(error)) }
                    } label: { Label("O‘rnatish",systemImage: "arrow.down.app.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).disabled(!approved || service.active)
                    if !service.status.isEmpty {
                        MeterView(label: service.failure ? "Xatolik" : service.percent == 100 ? "IPA uzatildi" : "O‘rnatish",percent: service.percent)
                        Text(service.status).foregroundStyle(service.failure ? Color.orange : Color.primary).textSelection(.enabled)
                        if service.active { Button("To‘xtatish",role: .destructive) { service.stop() } }
                        Text("100% — fayl uzatish tugaganini bildiradi. iOS yakuniy natijani ilovaga qaytarmaydi.").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }.blackCanvas().navigationTitle("O‘rnatish").interactiveDismissDisabled(service.active && service.percent < 100)
            .onDisappear { service.stop() }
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
    @State private var scope = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var visibleFiles:[URL] {
        list.filter { url in
            let ipa = !url.hasDirectoryPath && ["ipa","tipa"].contains(url.pathExtension.lowercased())
            return (scope == 0 || (scope == 1 ? ipa : !ipa)) &&
                (query.isEmpty || url.lastPathComponent.localizedCaseInsensitiveContains(query))
        }
    }
    @State private var query = ""
    @State private var name = ""
    @State private var creating = false
    @State private var directory = true
    @State private var error = ""
    @State private var selected = Set<URL>()
    @State private var editing = false
    @State private var confirm = false
    @AppStorage("directApp17") var directApp = true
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
            FileIcon(url:u)
            VStack(alignment: .leading) {
                Text(u.lastPathComponent).font(.subheadline.bold()).lineLimit(1).truncationMode(.middle).foregroundStyle(.primary)
                Text((u.hasDirectoryPath ? "Papka" : ByteCountFormatter.string(fromByteCount: Int64(values?.fileSize ?? 0), countStyle: .file)) + "  ·  " + (values?.contentModificationDate?.formatted(date: .numeric,time: .shortened) ?? "")).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }.contentShape(Rectangle())
    }
    var body: some View {
        List {
            Picker("Fayl turi",selection:$scope) {
                Text("Barchasi").tag(0)
                Text("IPA").tag(1)
                Text("Boshqa").tag(2)
            }.pickerStyle(.segmented).listRowInsets(EdgeInsets()).listRowBackground(Color.clear).disabled(editing)
            Section {
            let files = visibleFiles
            ForEach(files,id:\.self) { u in
                Group {
                if editing {
                    Button { if selected.contains(u) { selected.remove(u) } else { selected.insert(u) } } label: { row(u) }
                } else if u.hasDirectoryPath && u.pathExtension == "app" && !directApp {
                    DisclosureGroup { NavigationLink("Papka ichiga kirish") { FileBrowser(folder:u,choose:choose,install:install,add:add,revision:revision) } } label: { row(u) }
                } else if u.hasDirectoryPath {
                    NavigationLink { FileBrowser(folder: u, choose: choose, install: install, add: add, revision: revision) } label: { row(u) }
                } else {
                    Menu {
                        if ["ipa","tipa"].contains(u.pathExtension.lowercased()) {
                            Button("Imzolash",systemImage:"signature") { choose(u) }
                            Button("O‘rnatish",systemImage:"arrow.down.circle") { install(u) }
                        } else if ["dylib","p12","mobileprovision"].contains(u.pathExtension.lowercased()) {
                            Button("Tanlash",systemImage:"checkmark.circle") { choose(u) }
                        }
                        ShareLink(item: u)
                        Button("O‘chirish", role: .destructive) { selected = [u]; confirm = true }
                    } label: { row(u) }
                }
                }.listRowBackground(FrostRow(first:u == files.first,last:u == files.last))
            }
            if files.isEmpty && !list.isEmpty { Text("Fayl topilmadi").foregroundStyle(.secondary) }
            } header: {
                HStack {
                    Text(folder == URL.documentsDirectory ? "Shu iPhone’da" : folder.lastPathComponent)
                    Text(String(visibleFiles.count)).font(.caption.bold()).padding(6).background(.quaternary,in:Circle())
                }.font(.headline).foregroundStyle(.white).textCase(nil)
            }
        }.animation(reduce ? nil : .snappy,value:scope).listStyle(.insetGrouped).scrollContentBackground(.hidden).background(Backdrop()).overlay { Snowfall() }
        .overlay { if list.isEmpty { Button("＋  Import") { add(folder) }.buttonStyle(.borderedProminent) } }
        .navigationTitle(folder == URL.documentsDirectory ? "Fayllar" : folder.lastPathComponent)
        .searchable(text: $query, prompt: "Qidirish")
        .toolbar {
            if editing {
                Button("O‘chirish", role: .destructive) { confirm = true }.disabled(selected.isEmpty)
                Button("Tayyor") { editing = false; selected.removeAll() }
            } else {
                Menu {
                    Button("Tanlash",systemImage:"checkmark.circle") { editing = true }
                    Button("Import",systemImage:"square.and.arrow.down") { add(folder) }
                    Button("Yangi papka",systemImage:"folder.badge.plus") { directory = true; name = ""; creating = true }
                    Button("Yangi fayl",systemImage:"doc.badge.plus") { directory = false; name = ""; creating = true }
                    Picker("Saralash", selection: $order) {
                        Text("Nomi").tag(0)
                        Text("Vaqti").tag(1)
                        Text("Turi").tag(2)
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.title3).frame(width:44,height:44).accessibilityLabel("Fayl amallari") }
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

