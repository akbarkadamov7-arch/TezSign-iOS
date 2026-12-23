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
    var files = false
    var game = false
    var library: URL?
    var artwork: Data?

    func run() throws -> URL {
        guard let credentials = try Credentials.read() else {
            throw Problem("Sozlamalarda sertifikat qo‘shing")
        }
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true,
                               attributes: [.protectionKey: FileProtectionType.complete])
        defer { try? fm.removeItem(at: root) }
        let archive = try Archive(url: ipa, accessMode: .read)
        var size: UInt64 = 0
        let limit: UInt64 = 8 << 30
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
                guard try archive.extract(entry, to: target) == entry.checksum else { throw Problem("IPA ichidagi fayl buzilgan") }
            }
        }
        let payload = root.appendingPathComponent("Payload")
        let apps = try fm.contentsOfDirectory(at: payload, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "app" }
        guard apps.count == 1, let app = apps.first else { throw Problem("Bitta .app kerak") }
        let url = app.appendingPathComponent("Info.plist")
        guard var info = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any],
              let binary = info["CFBundleExecutable"] as? String,
              !binary.isEmpty, !binary.contains("/"), !binary.contains("\0"),
              binary != ".", binary != ".." else { throw Problem("Info.plist noto‘g‘ri") }
        let exe = app.appendingPathComponent(binary)
        guard fm.isExecutableFile(atPath: exe.path) || fm.fileExists(atPath: exe.path) else {
            throw Problem("Ilova fayli topilmadi")
        }
        if files {
            info["UIFileSharingEnabled"] = true
            info["LSSupportsOpeningDocumentsInPlace"] = true
        }
        if game { info["GCSupportsGameMode"] = true }
        if let artwork { try StoredApp.applyIcon(artwork, app: app, info: &info) }
        try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0).write(to: url)
        if let library {
            let dir = app.appendingPathComponent("Frameworks")
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let name = library.lastPathComponent
            try fm.copyItem(at: library, to: dir.appendingPathComponent(name))
            let load = "@executable_path/Frameworks/" + name
            guard Zsign.injectDyLib(appExecutable: exe.path, with: load, weak: false),
                  Zsign.listDylibs(appExecutable: exe.path).contains(load) else {
                throw Problem("Dylib ulanmadi")
            }
        }
        let key = root.appendingPathComponent("key.p12")
        let profile = root.appendingPathComponent("profile.mobileprovision")
        try credentials.key.write(to: key, options: .completeFileProtection)
        try credentials.profile.write(to: profile, options: .completeFileProtection)
        let embedded = app.appendingPathComponent("embedded.mobileprovision")
        if fm.fileExists(atPath: embedded.path) { try fm.removeItem(at: embedded) }
        guard Zsign.sign(appPath: app.path, provisionPath: profile.path, p12Path: key.path,
                         p12Password: credentials.password, customIdentifier: identifier,
                         customName: title, completion: { _ in }) else {
            throw Problem("Imzolash bajarilmadi. Parol va profilni tekshiring.")
        }
        let temp = root.appendingPathComponent("signed.ipa")
        try fm.zipItem(at: payload, to: temp, shouldKeepParent: true)
        let result = URL.documentsDirectory.appendingPathComponent("TezSign-\(UUID().uuidString.prefix(8)).ipa")
        try fm.moveItem(at: temp, to: result)
        return result
    }
}

