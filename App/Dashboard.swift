import SwiftUI
import PhotosUI

struct Dashboard: View {
    @AppStorage("wall16") private var wallpaper = Data()
    let items: [StoredApp]
    let add: () -> Void
    let select: (StoredApp) -> Void
    let delete: (StoredApp) -> Void
    @State private var pending: StoredApp?
    @Environment(\.accessibilityReduceMotion) var reduce
    @Environment(\.winter) private var winter
    var body: some View {
        ScrollView {
            VStack(alignment: .leading,spacing: 20) {
                HStack(spacing: 10) {
                    if winter {
                        Image("Wordmark").resizable().frame(width:196,height:66).padding(.leading,-7).padding(.vertical,-9)
                            .accessibilityLabel("TezSign").accessibilityAddTraits(.isHeader)
                    } else {
                        Text("Loyihalar").font(.largeTitle.bold())
                    }
                    Spacer()
                    Button(action:add) {
                        Image(systemName:"plus").font(.title2.weight(.semibold))
                            .frame(width:44,height:44).contentShape(Rectangle())
                    }.buttonStyle(SpringPress()).foregroundStyle(.tint)
                        .accessibilityLabel("IPA yoki TIPA import qilish")
                }
                if winter { ImportHero(add:add) }
                HStack {
                    Text("Ish maydoni").font(.title3.bold())
                    Text(String(items.count)).font(.caption.bold()).padding(7).background(.quaternary,in:Circle())
                }
                if items.isEmpty {
                    ContentUnavailableView("Loyihalar yo‘q",systemImage:"square.stack.3d.up",
                        description: Text("IPA tanlash uchun yuqoridagi + tugmasini bosing."))
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(items) { app in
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
                            }.padding(.horizontal,15).padding(.vertical,13).modifier(LiftIn(delay:app.id == items.first?.id ? 0 : 0.07)).contentShape(Rectangle()).onTapGesture { select(app) }
                            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
                            .accessibilityAction { select(app) }
                            .contextMenu {
                                Button("Tahrirlash",systemImage: "pencil") { select(app) }
                                ShareLink(item: app.ipa) { Label("Asl IPA’ni ulashish",systemImage: "square.and.arrow.up") }
                                Button("O‘chirish",systemImage: "trash",role: .destructive) { pending = app }
                            }
                            if app.id != items.last?.id { Divider().padding(.leading,81) }
                        }
                    }.frost([.topLeft,.topRightDust,.bottomRightDust])
                        .background(Color.panel.opacity(0.94),in:RoundedRectangle(cornerRadius:22))
                }
            }.padding(18)
        }.background {
            Backdrop()
            if let image = UIImage(data:wallpaper) {
                GeometryReader { geo in
                    Image(uiImage:image).resizable().scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped().opacity(0.5)
                }.allowsHitTesting(false)
            }
        }
        .overlay { Snowfall() }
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
    @Environment(\.winter) private var winter
    private func startSigning() {
        guard save(job) else { return }
        var request = job
        if request.title == app.originalTitle { request.title = "" }
        if request.identifier == app.originalID { request.identifier = "" }
        request.displayTitle = job.title
        sign(request)
    }

    /// Bezak o‘chiq bo‘lsa nil: tizim ro‘yxati o‘z fonida qoladi.
    private func rowBackground(first:Bool,last:Bool) -> FrostRow? {
        winter ? FrostRow(first:first,last:last,base:Color(uiColor:.secondarySystemGroupedBackground)) : nil
    }

    private var settingsButton: some View {
        Button { showOptions = true } label: {
            Image(systemName:"slider.horizontal.3").font(.title3).frame(width:34,height:36)
        }.accessibilityLabel("Qo‘shimcha sozlamalar")
    }

    private var signButton: some View {
        Button(action:startSigning) {
            Label("Imzolash",systemImage:"signature")
                .font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:36)
        }.disabled(cert.isEmpty || changing)
    }

    @ViewBuilder private var actions: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing:14) {
                HStack(spacing:14) {
                    settingsButton.buttonStyle(.glass)
                    signButton.buttonStyle(.glassProminent)
                        .overlay { FrostLayer(pieces:[.button]).padding(.leading,14) }
                }
            }
        } else {
            HStack(spacing:14) {
                settingsButton.buttonStyle(.bordered)
                signButton.buttonStyle(.borderedProminent)
            }.padding(6).background(.regularMaterial,in:RoundedRectangle(cornerRadius:20))
        }
    }
    var body: some View {
        Form {
            Section {
                PhotosPicker(selection:$photo,matching:.images) {
                    HStack(spacing:14) {
                        AppTile(png:job.artwork ?? app.originalIcon,side:56)
                        VStack(alignment:.leading,spacing:4) {
                            Text(job.title).font(.headline).foregroundStyle(.primary).lineLimit(2)
                            Text(app.subtitle).font(.caption).foregroundStyle(.secondary)
                            Text("Logoni o‘zgartirish").font(.footnote).foregroundStyle(.tint)
                        }
                        Spacer(minLength:0)
                    }.padding(.vertical,6)
                }.listRowBackground(rowBackground(first:true,last:false))
                if job.artwork != nil { Button("Asl logoni tiklash") { job.artwork = nil; photo = nil } }
                if changing { ProgressView() }
                if !imageError.isEmpty { Text(imageError).foregroundStyle(.orange) }
            }
            Options(job:$job,pick:pick)
            Section {
                Label(cert.isEmpty ? "Sozlamalarda sertifikat tanlang" : cert,systemImage:cert.isEmpty ? "exclamationmark.circle" : "checkmark.seal")
                    .font(.subheadline).fixedSize(horizontal:false,vertical:true)
                    .listRowBackground(rowBackground(first:false,last:true))
            } header: { Text("Sertifikat") } footer: {
                Text("Bundle ID profilga mos kelmasa, iOS o‘rnatishni rad qilishi mumkin.")
            }
            Section {
                Button("Kutubxonadan o‘chirish",role:.destructive) { confirm = true }
            }
        }
        .blackCanvas()
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden,for:.tabBar)
        .safeAreaInset(edge:.bottom,spacing:12) {
            actions.padding(.horizontal,20).padding(.vertical,10)
        }
        .sheet(isPresented:$showOptions) {
            ProjectConfig(config:$job.config)
                .presentationDetents([.fraction(0.73),.large])
                .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.selection,trigger:showOptions)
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
