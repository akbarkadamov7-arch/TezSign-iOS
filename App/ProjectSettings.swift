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
                throw Problem("Eng past iOS versiyasini 16.0 kabi kiriting.")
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
