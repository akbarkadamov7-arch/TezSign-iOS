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
                    Text("Loyihalar").font(.largeTitle.bold())
                    Spacer()
                    Button { withAnimation(reduce ? nil : .snappy) { searching.toggle(); query = "" } } label: {
                        Image(systemName: searching ? "xmark" : "magnifyingglass")
                            .font(.title3.weight(.medium)).frame(width:44,height:44)
                            .contentTransition(reduce ? .identity : .symbolEffect(.replace))
                    }.foregroundStyle(.tint).accessibilityLabel(searching ? "Qidiruvni yopish" : "Qidirish")
                }
                ImportBanner(add:add)
                HStack {
                    Text("Ish maydoni").font(.title3.bold())
                    Text(String(matches.count)).font(.caption.bold()).padding(7).background(.quaternary,in:Circle())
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
                                    Text(app.bundle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                                    Text(app.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                Spacer(minLength: 0)
                                Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.tint)
                                    .frame(width:24,height:32)
                            }.padding(.horizontal,15).padding(.vertical,13).modifier(LiftIn(delay:app.id == matches.first?.id ? 0 : 0.07)).contentShape(Rectangle()).onTapGesture { select(app) }
                            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                            .accessibilityAction { select(app) }
                            .contextMenu {
                                Button("Tahrirlash",systemImage: "pencil") { select(app) }
                                ShareLink(item: app.ipa) { Label("Asl IPA’ni ulashish",systemImage: "square.and.arrow.up") }
                                Button("O‘chirish",systemImage: "trash",role: .destructive) { pending = app }
                            }
                            if app.id != matches.last?.id { Divider().padding(.leading,81) }
                        }
                    }.background(Color.panel.opacity(0.94),in:RoundedRectangle(cornerRadius:22))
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showOptions = false
    @State private var changing = false
    @State private var confirm = false
    @State private var imageError = ""
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                PhotosPicker(selection:$photo,matching:.images) {
                    HStack(spacing:15) {
                        AppTile(png:job.artwork ?? app.originalIcon,side:74)
                        VStack(alignment:.leading,spacing:5) {
                            Text(job.title).font(.title2.bold()).foregroundStyle(.white).lineLimit(2)
                            Text(app.subtitle).font(.caption).foregroundStyle(.white.opacity(0.7))
                            Label("Logo tanlash",systemImage:"camera.fill").font(.subheadline.bold())
                        }
                        Spacer(minLength:0)
                    }.multilineTextAlignment(.leading).padding(17)
                        .background(LinearGradient(colors:[Color.coral.opacity(0.24),Color.panel],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:22))
                }.buttonStyle(SpringPress()).modifier(LiftIn(delay:0))
                if job.artwork != nil { Button("Asl logoni tiklash") { job.artwork = nil; photo = nil } }
                if changing { ProgressView() }
                if !imageError.isEmpty { Text(imageError).foregroundStyle(.orange) }
                Options(job:$job,pick:pick).modifier(LiftIn(delay:0.05))
                HStack {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.tint)
                    Text(cert.isEmpty ? "Sozlamalarda sertifikat tanlang" : cert)
                    Spacer()
                }.padding().background(Color.panel.opacity(0.91),in: RoundedRectangle(cornerRadius: 16))
                Text("Bundle ID o‘zgartirilmay imzoga uzatiladi. Profil bilan mos kelmasa, iOS o‘rnatishni rad qilishi mumkin.").font(.caption).foregroundStyle(.secondary)
                Label("Fayllar iPhone’da qoladi",systemImage: "lock").font(.footnote).foregroundStyle(.secondary)
                Button("Kutubxonadan o‘chirish",role: .destructive) { confirm = true }
            }.padding(18)
        }.background(Color.ink)
        .overlay {
            if showOptions {
                ProjectPopover(config:$job.config,open:$showOptions)
                    .transition(reduceMotion ? .opacity : .scale(scale:0.77,anchor:.bottomLeading).combined(with:.opacity))
            }
        }
        .animation(reduceMotion ? .easeOut(duration:0.15) : .spring(response:0.35,dampingFraction:1),value:showOptions)
        .sensoryFeedback(.selection,trigger:showOptions)
        .safeAreaInset(edge:.bottom) {
            HStack {
                Button { showOptions.toggle() } label: { Label("Sozlash",systemImage:"slider.horizontal.3").font(.headline).padding(.vertical,7) }.buttonStyle(.bordered).controlSize(.large)
                Button {
                    if save(job) {
                        var request = job
                        if request.title == app.originalTitle { request.title = "" }
                        if request.identifier == app.originalID { request.identifier = "" }
                        request.displayTitle = job.title
                        sign(request)
                    }
                } label: {
                    Label(job.config.showInstall ? "Imzolash + Install" : "Imzolash",systemImage: "signature").font(.headline).frame(maxWidth: .infinity).padding(.vertical,7)
                }.buttonStyle(.borderedProminent).controlSize(.large).disabled(cert.isEmpty || changing || showOptions)
            }.lineLimit(1).minimumScaleFactor(0.68).padding(.horizontal,14).padding(.vertical,8).background(.ultraThinMaterial)
        }
        
        .navigationTitle("Imzolash").navigationBarTitleDisplayMode(.inline)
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
