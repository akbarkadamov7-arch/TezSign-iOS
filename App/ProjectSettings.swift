import SwiftUI
import ZIPFoundation

struct ProjectSettings: Codable, Hashable {
    var format = 0
    var level = 0
    var repairIcon = false
    var autoIcon = false
    var documentImport = false
    var removeWatch = false
    var suffix = true
    var minimum = ""
    var files = false
    var game = false
    var removeURLs = false
    var showInstall = true

    static var defaults: Self {
        if let data = UserDefaults.standard.data(forKey: "defaultConfig17"),
           let settings = try? JSONDecoder().decode(Self.self,from:data) { return settings }
        let old = UserDefaults.standard
        var cfg = Self()
        cfg.level = old.bool(forKey:"compress16") ? 1 : 0
        cfg.files = old.bool(forKey:"files")
        cfg.game = old.bool(forKey:"game")
        cfg.showInstall = old.object(forKey:"install16") as? Bool ?? true
        cfg.removeURLs = old.bool(forKey:"urls16")
        return cfg
    }

    func apply(_ info: inout [String:Any], app:URL) throws {
        if !minimum.isEmpty {
            guard minimum.range(of:"^[0-9]{1,2}([.][0-9]{1,2}){1,2}$",options:.regularExpression) != nil else {
                throw Problem("Minimal iOS qiymatini 16.0 kabi kiriting.")
            }
            info["MinimumOSVersion"] = minimum
        }
        if documentImport {
            info["LSSupportsOpeningDocumentsInPlace"] = true
            var types = info["CFBundleDocumentTypes"] as? [[String:Any]] ?? []
            if !types.contains(where:{ ($0["LSItemContentTypes"] as? [String])?.contains("public.data") == true }) {
                types.append(["CFBundleTypeName":"Files","CFBundleTypeRole":"Viewer","LSHandlerRank":"Alternate","LSItemContentTypes":["public.data"]])
            }
            info["CFBundleDocumentTypes"] = types
        }
        if removeWatch {
            for name in ["Watch","com.apple.WatchPlaceholder"] {
                let local = app.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath:local.path) { try FileManager.default.removeItem(at:local) }
            }
        }
        if autoIcon { info.removeValue(forKey:"UIPrerenderedIcon") }
    }

    func pack(_ payload:URL, to target:URL, progress:Progress) throws {
        if level != 1 {
            try FileManager.default.zipItem(at:payload,to:target,shouldKeepParent:true,compressionMethod:level == 2 ? .deflate : .none,progress:progress)
            return
        }
        let zip = try Archive(url:target,accessMode:.create)
        let paths = try FileManager.default.subpathsOfDirectory(atPath:payload.path)
        let media = Set(["jpg","jpeg","png","gif","webp","mp3","m4a","mp4","mov","zip","heic"])
        progress.totalUnitCount = Int64(paths.count)
        for path in paths {
            let method:CompressionMethod = media.contains((path as NSString).pathExtension.lowercased()) ? .none : .deflate
            try zip.addEntry(with:"Payload/"+path,relativeTo:payload.deletingLastPathComponent(),compressionMethod:method)
            progress.completedUnitCount += 1
        }
    }
}

struct ConfigChoices: View {
    @Binding var config: ProjectSettings
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            Label("Eksport formati",systemImage:"square.and.arrow.up.fill").font(.headline)
            Picker("Eksport",selection:$config.format) {
                Text("Asl").tag(0); Text("IPA").tag(1); Text("TIPA").tag(2)
            }.pickerStyle(.segmented)
            Label("Siqish darajasi",systemImage:"archivebox.fill").font(.headline)
            Picker("Siqish",selection:$config.level) {
                Text("Tez").tag(0); Text("Standart").tag(1); Text("Maksimal").tag(2)
            }.pickerStyle(.segmented)
            Text(["Siqilmaydi.","Tayyor media fayllari qayta siqilmaydi.","Barcha fayllar Deflate bilan siqiladi."][config.level]).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct ConfigPanel: View {
    @Binding var config:ProjectSettings
    @Environment(\.dismiss) var dismiss
    var defaults = false
    var close: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduce
    func chip(_ name:String,_ symbol:String,_ on:Binding<Bool>) -> some View {
        Button { on.wrappedValue.toggle() } label: {
            HStack(spacing:6) {
                Image(systemName:symbol).font(.body.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .frame(width:24,height:24).accessibilityHidden(true)
                Text(name).lineLimit(2).minimumScaleFactor(0.78)
            }.font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:48)
                .padding(.horizontal,4).foregroundStyle(.white)
                .background(on.wrappedValue ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.09)),in:RoundedRectangle(cornerRadius:13))
        }.buttonStyle(SpringPress()).animation(reduce ? nil : .snappy,value:on.wrappedValue)
        .sensoryFeedback(.selection,trigger:on.wrappedValue).accessibilityAddTraits(on.wrappedValue ? .isSelected : []).accessibilityValue(on.wrappedValue ? "Yoqilgan" : "O‘chiq")
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:16) {
                HStack {
                    Text(defaults ? "Standart sozlamalar" : "Loyiha sozlamalari").font(.title3.bold())
                    Spacer()
                    Button("Tayyor") { if let close { close() } else { dismiss() } }
                }
                LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:10) {
                    chip("Files ruxsati","folder",$config.files)
                    chip("URL’ni olib tashlash","link",$config.removeURLs)
                    chip("Fayl importi","square.and.arrow.down",$config.documentImport)
                    chip("Game Mode","gamecontroller",$config.game)
                    chip("Oq ikonkani tiklash","sun.max",$config.repairIcon)
                    chip("Avtomatik ikonka","moon",$config.autoIcon)
                    chip("Watch’ni olib tashlash","applewatch",$config.removeWatch)
                    chip("–signed qo‘shish","tag",$config.suffix)
                }
                Toggle("Imzolangach o‘rnatish oynasini ochish",isOn:$config.showInstall)
                Divider()
                HStack {
                    Text("Minimal iOS")
                    TextField("Asl",text:$config.minimum).multilineTextAlignment(.trailing).keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                    if !config.minimum.isEmpty { Button("Tiklash") { config.minimum = "" } }
                }
                if defaults { ConfigChoices(config:$config) }
                Text("Minimal iOS qiymati ilova kodini eski tizimga moslashtirmaydi. Fayl importi Files menyusiga tur qo‘shadi, faylni ochish ilova kodiga bog‘liq. Avtomatik ikonka tizimga ko‘rinishni tanlashga imkon beradi.").font(.caption).foregroundStyle(.secondary)
                if !defaults { Button("Standart sozlamalarni tiklash") { config = .defaults } }
            }.padding(20)
        }.scrollDismissesKeyboard(.interactively)
    }
}

struct DefaultConfig: View {
    @State private var prefs = ProjectSettings.defaults
    var body: some View {
        ConfigPanel(config:$prefs,defaults:true).background(Color.ink).navigationBarTitleDisplayMode(.inline)
            .onChange(of:prefs) {
                if let data = try? JSONEncoder().encode(prefs) { UserDefaults.standard.set(data,forKey:"defaultConfig17") }
            }
    }
}

struct CertificateInfo {
    let subject:String
    let expiry:Date
    let team:String
    let teamID:String
    let type:String
    let devices:[String]
    let intendedID:String
}
struct ProfileCard:View {
    @State private var details:CertificateInfo?
    @State private var issue = ""
    @State private var udid = ""
    @State private var last:Date?
    var body:some View {
        Group {
            if let d = details {
                Section {
                    VStack(alignment:.leading,spacing:9) {
                        Label("\(max(0,Int(ceil(d.expiry.timeIntervalSinceNow/86400)))) kun qoldi",systemImage:"calendar")
                            .font(.headline).foregroundStyle(.tint)
                        Text(d.subject).font(.subheadline).fixedSize(horizontal:false,vertical:true)
                            .textSelection(.enabled)
                    }.padding(.vertical,8)
                } header: { Text("Profil muddati") }
                Section("Profil ma’lumotlari") {
                    LabeledContent("Turi",value:d.type)
                    LabeledContent("Jamoa",value:d.team)
                    LabeledContent("Team ID",value:d.teamID)
                    VStack(alignment:.leading,spacing:6) {
                        Text("Profil uchun ID").font(.caption).foregroundStyle(.secondary)
                        Text(d.intendedID).font(.footnote.monospaced()).fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
                    }.padding(.vertical,5)
                    LabeledContent("Amal qiladi",value:d.expiry.formatted(date:.numeric,time:.omitted))
                }.font(.subheadline)
                if !d.devices.isEmpty {
                    Section("Qurilma") {
                        TextField("Tekshirish uchun UDID",text:$udid).textInputAutocapitalization(.never).autocorrectionDisabled().font(.subheadline)
                        if !udid.isEmpty {
                            Text(d.devices.contains(where: { $0.caseInsensitiveCompare(udid.trimmingCharacters(in:.whitespacesAndNewlines)) == .orderedSame }) ? "UDID ro‘yxatda" : "UDID topilmadi").font(.footnote)
                        }
                    }
                }
            }
            Section {
                if !issue.isEmpty { Text(issue).foregroundStyle(.orange).font(.footnote) }
                Button("Hozir tekshirish",systemImage:"arrow.clockwise") { refresh() }
            } footer: {
                VStack(alignment:.leading,spacing:5) {
                    if let last { Text("Mahalliy tekshiruv · " + last.formatted(date:.omitted,time:.shortened)) }
                    Text("P12 va profil mosligi tekshiriladi. Sertifikat bekor qilinganini bu yerda aniqlab bo‘lmaydi.")
                }
            }
        }.onAppear { if last == nil { refresh() } }
    }
    func refresh() {
        do { details = try Credentials.read()?.inspect(); issue = "" }
        catch { details = nil; issue = explain(error) }
        last = Date()
    }
}
