import SwiftUI
import ZIPFoundation
import CryptoKit

private final class UpdateFile: @unchecked Sendable {
    init(url:URL,version:String,digest:String) {
        self.url = url
        self.version = version
        self.digest = digest
    }
    deinit { try? FileManager.default.removeItem(at:url) }
    let url: URL
    let version: String
    let digest: String

    static func prepare(_ source:URL) throws -> UpdateFile {
        let access = source.startAccessingSecurityScopedResource()
        defer { if access { source.stopAccessingSecurityScopedResource() } }
        let values = try source.resourceValues(forKeys:[.isRegularFileKey,.fileSizeKey])
        guard source.pathExtension.lowercased() == "ipa", values.isRegularFile == true,
              let size = values.fileSize, (1...134217728).contains(size) else {
            throw Problem("TezSign uchun 128 MB gacha bo‘lgan .ipa faylini tanlang.")
        }
        let fm = FileManager.default
        let local = fm.temporaryDirectory.appendingPathComponent("Update-\(UUID().uuidString).ipa")
        do {
            try fm.copyItem(at:source,to:local)
            let zip = try Archive(url:local,accessMode:.read)
            let base = "Payload/TezSign.app/"
            let entries = zip.filter { $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist") }
            guard entries.count == 1, let entry = entries.first, entry.path == base+"Info.plist",
                  entry.type == .file, entry.uncompressedSize < 1048576,
                  zip[base+"TezSign"]?.type == .file else {
                throw Problem("TezSign ilovasi topilmadi. Asl yangilanish paketini tanlang.")
            }
            var data = Data()
            let crc = try zip.extract(entry) { chunk in
                guard data.count + chunk.count <= 1048576 else { throw Problem("Info.plist juda katta.") }
                data.append(chunk)
            }
            guard entry.checksum == crc,
                  let info = try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any] else {
                throw Problem("Yangilanish fayli buzilgan.")
            }
            let version = try UpdatePolicy.permits(info,current:Bundle.main.infoDictionary ?? [:])
            if let minimum = info["MinimumOSVersion"] as? String {
                let v = ProcessInfo.processInfo.operatingSystemVersion
                if minimum.compare("\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)",options:.numeric) == .orderedDescending {
                    throw Problem("Bu versiya uchun iOS \(minimum) yoki yangiroq tizim kerak.")
                }
            }
            let digest = SHA256.hash(data:try Data(contentsOf:local,options:.mappedIfSafe))
                .map { String(format:"%02x",$0) }.joined()
            return UpdateFile(url:local,version:version,digest:digest)
        } catch {
            try? fm.removeItem(at:local)
            throw error
        }
    }
}

struct SelfUpdate: View {
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var candidate:UpdateFile?
    @State private var issue = ""
    @State private var working = false
    @State private var approved = false
    @State private var meter:SignMeter?
    @State private var output:SelectionKind?
    @StateObject private var service = LocalInstall()
    @AppStorage("lastLog17") private var log = ""
    private var version:String {
        let fields = Bundle.main.infoDictionary ?? [:]
        let number = fields["CFBundleShortVersionString"] as? String ?? "—"
        let build = fields["CFBundleVersion"] as? String ?? "—"
        return number + " · " + build
    }

    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:18) {
                    Image(systemName:"arrow.triangle.2.circlepath.circle.fill")
                        .font(.system(size:66)).foregroundStyle(.tint).accessibilityHidden(true)
                    Text("TezSign").font(.title.bold())
                    Text("Joriy versiya \(version)")
                        .foregroundStyle(.secondary)
                    Text("Yangi TezSign IPA faylini tanlang. Saqlangan sertifikat bilan avtomatik imzolanadi.").font(.subheadline).card()
                    Button { picking = true } label: {
                        Label(candidate == nil ? "TezSign IPA tanlash" : "Boshqa fayl tanlash",systemImage:"folder")
                            .frame(maxWidth:.infinity)
                    }.buttonStyle(.bordered).controlSize(.large)
                    if let candidate {
                        VStack(alignment:.leading,spacing:12) {
                            LabeledContent("Yangi versiya",value:candidate.version)
                            DisclosureGroup("SHA-256") {
                                Text(candidate.digest).font(.caption.monospaced()).textSelection(.enabled)
                            }
                            Text("Fayl manbasi avtomatik tasdiqlanmaydi. Faqat ishonchli manbadan olingan IPA’ni ishlating.").font(.footnote).foregroundStyle(.secondary)
                            Toggle("Fayl manbasiga ishonaman",isOn:$approved)
                        }.card()
                        Button { update(candidate) } label: {
                            Label("Yangilash",systemImage:"arrow.down.circle").frame(maxWidth:.infinity)
                        }.buttonStyle(.borderedProminent).controlSize(.large).disabled(!approved)
                    }
                    if !issue.isEmpty { Text(issue).foregroundStyle(.orange).card() }
                }.padding(18)
            }.background(Color.ink).navigationTitle("TezSign’ni yangilash")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Yopish") { dismiss() } }
        }.disabled(working).interactiveDismissDisabled(working)
        .overlay {
            if let meter { SigningOverlay(meter:meter) }
            else if working { ProgressView("Fayl tekshirilmoqda").padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:18)) }
        }
        .sheet(isPresented:$picking) {
            ImportPanel(kind:"ipa") { source in
                picking = false
                if let source { prepare(source) }
            }
        }
        .sheet(item:$output) { result in
            InstallPanel(file:URL(fileURLWithPath:result.id),service:service)
        }

    }

    private func prepare(_ source:URL) {
        candidate = nil
        working = true
        approved = false
        issue = ""
        Task { @MainActor in
            defer { working = false }
            do { candidate = try await Task.detached { try UpdateFile.prepare(source) }.value }
            catch { issue = explain(error) }
        }
    }

    private func update(_ file:UpdateFile) {
        guard approved, !working, let bundle = Bundle.main.bundleIdentifier else { return }
        working = true
        issue = ""
        let tracker = SignMeter()
        meter = tracker
        Task { @MainActor in
            let previous = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
            defer {
                UIApplication.shared.isIdleTimerDisabled = previous
                working = false
                meter = nil
            }
            do {
                let result = try await Task.detached { () throws -> URL in
                    var job = Job(ipa:file.url)
                    job.config = ProjectSettings()
                    job.displayTitle = "TezSign"
                    job.identifier = bundle
                    job.selfUpdate = true
                    return try job.run(meter:tracker)
                }.value
                log = tracker.log
                output = SelectionKind(id:result.path)
            } catch { issue = explain(error); log = tracker.log + "\n" + issue }
        }
    }
}
