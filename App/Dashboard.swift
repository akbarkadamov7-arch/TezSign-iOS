import SwiftUI
import PhotosUI

struct Dashboard: View {
    @AppStorage("wall16") private var wallpaper = Data()
    let items: [StoredApp]
    let cert: String
    let add: () -> Void
    let select: (StoredApp) -> Void
    let delete: (StoredApp) -> Void
    @State private var searching = false
    @State private var query = ""
    @State private var pending: StoredApp?
    @Environment(\.accessibilityReduceMotion) var reduce
    var matches: [StoredApp] {
        items.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) || $0.bundle.localizedCaseInsensitiveContains(query) }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading,spacing: 20) {
                HStack(spacing: 10) {
                    Image(systemName:"shippingbox.fill").font(.title).foregroundStyle(.tint)
                    Text("Loyihalar").font(.title.bold())
                    Spacer()
                    Button(action: add) { Image(systemName: "plus.circle.fill").font(.system(size: 36)) }.accessibilityLabel("IPA import qilish")
                }
                HStack(spacing:14) {
                    Image(systemName:"checkmark.seal.fill").font(.title2).foregroundStyle(.tint)
                    VStack(alignment:.leading,spacing:4) {
                        Text("Imzolash sertifikati").font(.headline)
                        Text(cert.isEmpty ? "Sozlamalarda tanlang" : cert).font(.subheadline).foregroundStyle(.secondary)
                    }
                }.card()
                Button(action: add) {
                    Label("IPA import qilish",systemImage: "square.and.arrow.down")
                        .font(.headline).frame(maxWidth: .infinity).padding(.vertical,8)
                }.buttonStyle(.borderedProminent).controlSize(.large)
                HStack {
                    Text("Ish maydoni").font(.title3.bold())
                    Spacer()
                    Button { searching.toggle(); query = "" } label: {
                        Image(systemName: searching ? "xmark" : "magnifyingglass")
                            .frame(width: 38,height: 38).background(.quaternary,in: RoundedRectangle(cornerRadius: 11))
                    }.foregroundStyle(.primary).accessibilityLabel("Qidirish")
                }
                if searching { TextField("Nomi yoki Bundle ID",text: $query).textFieldStyle(.roundedBorder) }
                if matches.isEmpty {
                    ContentUnavailableView(items.isEmpty ? "IPA tanlang" : "Ilova topilmadi",systemImage: "square.stack.3d.up",
                        description: Text(items.isEmpty ? "Import qilingan ilovalar shu yerda saqlanadi." : "Boshqa nom kiriting."))
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(matches) { app in
                            HStack(spacing: 11) {
                                AppTile(png: app.artwork ?? app.originalIcon,side: 55)
                                VStack(alignment: .leading,spacing: 4) {
                                    Text(app.title).font(.headline).lineLimit(1)
                                    Text(app.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                Spacer(minLength: 0)
                                Text("Imzolash").font(.subheadline.bold()).foregroundStyle(.white)
                                    .padding(.horizontal,10).padding(.vertical,8).background(.tint,in: RoundedRectangle(cornerRadius: 10))
                            }.padding(13).contentShape(Rectangle()).onTapGesture { select(app) }
                            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                            .accessibilityAction { select(app) }
                            .contextMenu {
                                Button("Tahrirlash",systemImage: "pencil") { select(app) }
                                ShareLink(item: app.ipa) { Label("Asl IPA’ni ulashish",systemImage: "square.and.arrow.up") }
                                Button("O‘chirish",systemImage: "trash",role: .destructive) { pending = app }
                            }
                            if app.id != matches.last?.id { Divider().padding(.leading,80) }
                        }
                    }.background(Color.panel.opacity(0.91),in: RoundedRectangle(cornerRadius: 18))
                }
            }.padding(18)
        }.background {
            Color.ink.ignoresSafeArea()
            if let image = UIImage(data:wallpaper) {
                GeometryReader { geo in
                    Image(uiImage:image).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped().opacity(0.5)
                }.allowsHitTesting(false)
            }
        }
        .animation(reduce ? nil : .snappy,value: searching)
        .animation(reduce ? nil : .spring(duration: 0.4),value: items.map(\.id))
        .alert("Asl IPA va sozlamalari o‘chirilsinmi?",isPresented: Binding(get: { pending != nil },set: { if !$0 { pending = nil } }),presenting: pending) { app in
            Button("O‘chirish",role: .destructive) { delete(app) }
            Button("Bekor qilish",role: .cancel) {}
        }
    }
}

struct AppEditor: View {
    let app: StoredApp
    @Binding var job: Job
    let cert: String
    let pick: () -> Void
    let save: (Job) -> Bool
    let sign: (Job) -> Void
    let delete: () -> Void
    @State private var photo: PhotosPickerItem?
    @State private var showOptions = false
    @State private var changing = false
    @State private var confirm = false
    @State private var imageError = ""
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                PhotosPicker(selection: $photo,matching: .images) {
                    AppTile(png: job.artwork ?? app.originalIcon,side: 96)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "camera.fill").foregroundStyle(.white).padding(10).background(.tint,in: Circle())
                        }
                }.accessibilityLabel("Logoni o‘zgartirish")
                Text(job.title).font(.title.bold()).multilineTextAlignment(.center)
                Text(app.subtitle).foregroundStyle(.secondary)
                if job.artwork != nil { Button("Asl logoni tiklash") { job.artwork = nil; photo = nil } }
                if changing { ProgressView() }
                if !imageError.isEmpty { Text(imageError).foregroundStyle(.orange) }
                Text("Ilova ma’lumotlari").font(.headline).frame(maxWidth: .infinity,alignment: .leading)
                ConfigChoices(config:$job.config).card()
                Options(job: $job,pick: pick)
                HStack {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.tint)
                    Text(cert.isEmpty ? "Sozlamalarda sertifikat tanlang" : cert)
                    Spacer()
                }.padding().background(Color.panel.opacity(0.91),in: RoundedRectangle(cornerRadius: 16))
                Text("Bundle ID o‘zgartirilmay imzoga uzatiladi. Profil bilan mos kelmasa, iOS o‘rnatishni rad qilishi mumkin.").font(.caption).foregroundStyle(.secondary)
                Label("Fayllar iPhone’da qoladi",systemImage: "lock").font(.footnote).foregroundStyle(.secondary)
                Button("Kutubxonadan o‘chirish",role: .destructive) { confirm = true }
            }.padding(18)
        }.background(Color(uiColor: .systemGroupedBackground))
        .safeAreaInset(edge:.bottom) {
            HStack {
                Button { showOptions = true } label: { Label("Sozlash",systemImage:"slider.horizontal.3").font(.headline).padding(.vertical,7) }.buttonStyle(.bordered).controlSize(.large)
                Button {
                    if save(job) {
                        var request = job
                        if request.title == app.originalTitle { request.title = "" }
                        if request.identifier == app.originalID { request.identifier = "" }
                        request.displayTitle = job.title
                        sign(request)
                    }
                } label: {
                    Label(job.config.showInstall ? "Imzolash + Install" : "Imzolash",systemImage: "hammer.fill").font(.headline).frame(maxWidth: .infinity).padding(.vertical,7)
                }.buttonStyle(.borderedProminent).controlSize(.large).disabled(cert.isEmpty || changing)
            }.lineLimit(1).minimumScaleFactor(0.68).padding(.horizontal,14).padding(.vertical,8).background(.ultraThinMaterial)
        }
        .sheet(isPresented:$showOptions) { ConfigPanel(config:$job.config) }
        .navigationTitle("Loyiha tafsilotlari").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Saqlash") { if save(job) { dismiss() } }.disabled(changing) }
        .confirmationDialog("Asl IPA ham o‘chiriladi", isPresented: $confirm,titleVisibility: .visible) {
            Button("O‘chirish",role: .destructive) { delete() }
        }
        .task(id: photo) {
            guard let photo else { return }
            changing = true
            defer { changing = false }
            do {
                guard let data = try await photo.loadTransferable(type: Data.self) else { throw Problem("Rasm tanlanmadi") }
                let png = try await Task.detached { try StoredApp.png(data,pixels: 512) }.value
                try Task.checkCancellation()
                job.artwork = png
                imageError = ""
            } catch { if !Task.isCancelled { imageError = error.localizedDescription } }
        }
    }
}
