import Foundation
import Security
import Zsign
import ZIPFoundation

struct Problem: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

struct Credentials: Codable {
    var key: Data
    var profile: Data
    var password: String
    var name: String

    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "TezSign",
         kSecAttrAccount as String: "active"]
    }

    func save() throws {
        var attrs: [String: Any] = [
            kSecValueData as String: try PropertyListEncoder().encode(self),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        var status = SecItemUpdate(Self.query as CFDictionary, attrs as CFDictionary)
        if status == errSecItemNotFound {
            attrs.merge(Self.query) { old, _ in old }
            status = SecItemAdd(attrs as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Problem("Keychain xatosi \(status)") }
    }

    static func read() throws -> Credentials? {
        var request = query
        request[kSecReturnData as String] = true
        var value: CFTypeRef?
        let result = SecItemCopyMatching(request as CFDictionary, &value)
        if result == errSecItemNotFound { return nil }
        guard result == errSecSuccess, let data = value as? Data else {
            throw Problem("Sertifikatni o‘qib bo‘lmadi")
        }
        return try PropertyListDecoder().decode(Self.self, from: data)
    }
}

struct Job {
    let ipa: URL
    var title = ""
    var identifier = ""
    var library: URL?
    var artwork: Data?
    var config = ProjectSettings.defaults
    var sourceFormat = "ipa"
    var restoredIcon:Data?
    var displayTitle = ""
    var selfUpdate = false
    var extensionName:String {
        config.format == 2 || (config.format == 0 && sourceFormat == "tipa") ? "tipa" : "ipa"
    }

    func run(meter: SignMeter) throws -> URL {
        meter.mark("Sertifikat va profil tekshirilmoqda",1)
        guard let credentials = try Credentials.read() else {
            throw Problem("Sozlamalarda sertifikat qo‘shing")
        }
        let details = try credentials.inspect()
        if selfUpdate {
            guard UpdatePolicy.matches(details.intendedID,bundle:identifier) else {
                throw Problem("Saqlangan profil joriy TezSign Bundle ID’siga mos emas. Sozlamalarda mos sertifikat va profilni saqlang.")
            }
            if let url = Bundle.main.url(forResource:"embedded",withExtension:"mobileprovision"),
               let raw = try? Data(contentsOf:url),
               let start = raw.range(of:Data("<plist".utf8)),
               let end = raw.range(of:Data("</plist>".utf8),in:start.lowerBound..<raw.endIndex),
               let plist = try? PropertyListSerialization.propertyList(from:raw.subdata(in:start.lowerBound..<end.upperBound),format:nil) as? [String:Any],
               let team = (plist["TeamIdentifier"] as? [String])?.first, team != details.teamID {
                throw Problem("Sertifikat jamoasi joriy TezSign jamoasidan farq qiladi. Avvalgi jamoa sertifikatini tanlang.")
            }
        }
        meter.note(details.subject + " · " + details.teamID)
        meter.mark("IPA tekshirilmoqda",5)
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true,
                               attributes: [.protectionKey: FileProtectionType.complete])
        defer { try? fm.removeItem(at: root) }
        let archive = try Archive(url: ipa, accessMode: .read)
        var size: UInt64 = 0
        let limit: UInt64 = 8 << 30
        var total: UInt64 = 0
        for entry in archive where entry.path.hasPrefix("Payload/") {
            guard entry.uncompressedSize <= limit - total else { throw Problem("Ochilgan IPA hajmi 8 GiB dan katta.") }
            total += entry.uncompressedSize
        }
        guard total > 0 else { throw Problem("IPA ichida Payload papkasi bo‘sh yoki mavjud emas.") }
        let required = Int64(total * 2)
        if let free = try? root.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity, free < required {
            throw Problem("Bo‘sh joy yetmaydi. Taxminan " + ByteCountFormatter.string(fromByteCount: required,countStyle: .file) + " bo‘sh joy kerak.")
        }
        for entry in archive {
            guard entry.path.hasPrefix("Payload/") else { continue }
            let parts = entry.path.components(separatedBy: "/")
            guard !parts.contains(".."), !parts.contains("."), !entry.path.contains("\\"),
                  !entry.path.contains("\0"), entry.type != .symlink,
                  entry.uncompressedSize <= limit - size else {
                throw Problem("IPA yo‘li yoki hajmi mos emas")
            }
            size += entry.uncompressedSize
            let target = root.appendingPathComponent(entry.path)
            guard target.standardizedFileURL.path.hasPrefix(root.path + "/Payload/") ||
                    target.path == root.path + "/Payload" else { throw Problem("IPA yo‘li xato") }
            if entry.type == .directory {
                try fm.createDirectory(at: target, withIntermediateDirectories: true)
            } else {
                try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
                let unit = Progress(totalUnitCount: Int64(entry.uncompressedSize))
                let offset = Double(size-entry.uncompressedSize) / Double(total)
                meter.mark("IPA ochilmoqda", 6 + 36 * offset, 36 * Double(entry.uncompressedSize) / Double(total), unit)
                guard try archive.extract(entry, to: target, bufferSize: 262144, progress: unit) == entry.checksum else { throw Problem("IPA ichidagi fayl buzilgan") }
            }
        }
        meter.mark("Ilova ma’lumotlari tekshirilmoqda",42)
        let payload = root.appendingPathComponent("Payload")
        let apps = try fm.contentsOfDirectory(at: payload, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "app" }
        guard apps.count == 1, let app = apps.first else { throw Problem("Bitta .app kerak") }
        let url = app.appendingPathComponent("Info.plist")
        guard var info = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any],
              let binary = info["CFBundleExecutable"] as? String,
              !binary.isEmpty, !binary.contains("/"), !binary.contains("\0"),
              binary != ".", binary != ".." else { throw Problem("Info.plist noto‘g‘ri") }
        if selfUpdate {
            _ = try UpdatePolicy.permits(info,current:Bundle.main.infoDictionary ?? [:])
        }
        let exe = app.appendingPathComponent(binary)
        guard fm.isExecutableFile(atPath: exe.path) || fm.fileExists(atPath: exe.path) else {
            throw Problem("Ilova fayli topilmadi")
        }
        guard !Zsign.isEncrypted(appExecutable: exe.path) else {
            throw Problem("Bu ilova App Store himoyasi bilan yopilgan. Imzolansa ham ochilmaydi. Himoyasi ochilgan (decrypted) IPA kerak.")
        }
        let requestedID = identifier.isEmpty ? (info["CFBundleIdentifier"] as? String ?? "") : identifier
        guard !requestedID.isEmpty else { throw Problem("Bundle ID topilmadi.") }
        meter.note("Bundle ID · " + requestedID)
        try config.apply(&info,app:app)
        meter.mark("Ilova sozlanmoqda",46)
        if config.files {
            info["UIFileSharingEnabled"] = true
            info["LSSupportsOpeningDocumentsInPlace"] = true
        }
        if config.removeURLs { info.removeValue(forKey:"CFBundleURLTypes") }
        if config.game { info["GCSupportsGameMode"] = true }
        if let icon = artwork ?? (config.repairIcon ? restoredIcon : nil) {
            try StoredApp.applyIcon(icon,app:app,info:&info)
        } else if config.repairIcon {
            throw Problem("IPA ichidan rasm topilmadi. Logoni qo‘lda tanlang.")
        }
        try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0).write(to: url)
        if let library {
            meter.mark("Dylib ulanmoqda",49)
            let dir = app.appendingPathComponent("Frameworks")
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let name = library.lastPathComponent
            try fm.copyItem(at: library, to: dir.appendingPathComponent(name))
            let load = "@executable_path/Frameworks/" + name
            guard Zsign.injectDyLib(appExecutable: exe.path, with: load, weak: false),
                  Zsign.listDylibs(appExecutable: exe.path).contains(load) else {
                throw Problem("Dylib ulanmadi. ARM64 kutubxonasini va ilovaga mosligini tekshiring.")
            }
        }
        let key = root.appendingPathComponent("key.p12")
        let profile = root.appendingPathComponent("profile.mobileprovision")
        try credentials.key.write(to: key, options: .completeFileProtection)
        try credentials.profile.write(to: profile, options: .completeFileProtection)
        // What an earlier signer left, also inside extensions and libraries, must not end up under the new signature.
        for path in try fm.subpathsOfDirectory(atPath: app.path)
        where ["embedded.mobileprovision","_CodeSignature"].contains((path as NSString).lastPathComponent) {
            try fm.removeItem(at: app.appendingPathComponent(path))
        }
        meter.mark("Kodga imzo qo‘yilmoqda",52)
        guard Zsign.sign(appPath: app.path, provisionPath: profile.path, p12Path: key.path,
                         p12Password: credentials.password, customIdentifier: identifier,
                         customName: title, completion: { _ in }) else {
            throw Problem("ZSign imzo yarata olmadi. Aniq sabab qaytarilmadi. Shifrlanmagan IPA bilan, qo‘shimcha dylibsiz sinang.")
        }
        let unsigned = SignedParts.missing(binary: binary) { fm.fileExists(atPath: app.appendingPathComponent($0).path) }
        guard unsigned.isEmpty else {
            throw Problem("Imzolash oxiriga yetmadi. Ilova ichida yo‘q: " + unsigned.joined(separator: ", ") + ".")
        }
        let temp = root.appendingPathComponent("signed.ipa")
        let packing = Progress(totalUnitCount: 0)
        meter.mark("Imzolangan IPA yig‘ilmoqda",74,24,packing)
        try config.pack(payload,to:temp,progress:packing)
        meter.mark("Natija tekshirilmoqda",98)
        let output = try Archive(url: temp,accessMode: .read)
        let base = "Payload/" + app.lastPathComponent + "/"
        let lost = SignedParts.missing(binary: binary) { output[base + $0] != nil }
        guard lost.isEmpty else {
            throw Problem("Yig‘ilgan IPA to‘liq emas. Ichida yo‘q: " + lost.joined(separator: ", ") + ".")
        }
        guard let entry = output[base + "Info.plist"], entry.uncompressedSize < 8388608 else { throw Problem("Natija Info.plist topilmadi.") }
        var data = Data()
        let checksum = try output.extract(entry) { data.append($0) }
        guard checksum == entry.checksum,
              let finalInfo = try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],
              finalInfo["CFBundleIdentifier"] as? String == requestedID else { throw Problem("Natijadagi Bundle ID so‘ralgan qiymatdan farq qiladi.") }
        let safeName = String(displayTitle.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }.prefix(36))
        let suffix = config.suffix ? "-signed" : ""
        let result = URL.documentsDirectory.appendingPathComponent("TezSign-\(safeName)-\(UUID().uuidString.prefix(6))\(suffix).\(extensionName)")
        try fm.moveItem(at: temp, to: result)
        meter.note(result.lastPathComponent)
        meter.mark("Imzolandi",100)
        return result
    }
}

