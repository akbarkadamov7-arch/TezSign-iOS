import SwiftUI
import ZIPFoundation
import ImageIO

struct StoredApp: Codable, Identifiable, Hashable {
    let id: UUID
    let originalTitle: String
    let originalID: String
    let version: String
    let size: Int64
    let originalIcon: Data?
    var title: String
    var bundle: String
    var artwork: Data?
    var settings: ProjectSettings?
    var importedFormat: String?
    var pluginName:String?

    static var root: URL { URL.applicationSupportDirectory.appendingPathComponent("LibraryIPA") }
    var directory: URL { Self.root.appendingPathComponent(id.uuidString) }
    var ipa: URL { directory.appendingPathComponent("Original.ipa") }
    var subtitle: String { "v\(version)  ·  " + ByteCountFormatter.string(fromByteCount: size, countStyle: .file) }
    func persist() throws {
        try PropertyListEncoder().encode(self).write(to: directory.appendingPathComponent("Details.plist"), options: .atomic)
    }
    static func load() throws -> [Self] {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let dirs = try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey])
        return dirs.sorted {
            ((try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast) >
            ((try? $1.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast)
        }.compactMap { dir in
            guard let bytes = try? Data(contentsOf: dir.appendingPathComponent("Details.plist")),
                  let item = try? PropertyListDecoder().decode(Self.self, from: bytes),
                  item.id.uuidString == dir.lastPathComponent, fm.fileExists(atPath: item.ipa.path) else { return nil }
            return item
        }
    }

    static func png(_ data: Data, pixels: Int) throws -> Data {
        let opts: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:pixels*2]
        guard let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,opts as CFDictionary) else {
            throw Problem("Rasm ochilmadi")
        }
        let side = CGFloat(pixels)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side,height: side),format: format)
        return renderer.pngData { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0,y: 0,width: side,height: side))
            let w = CGFloat(image.width), h = CGFloat(image.height)
            let scale = side / min(w,h)
            UIImage(cgImage: image).draw(in: CGRect(x: (side-w*scale)/2,y: (side-h*scale)/2,width: w*scale,height: h*scale))
        }
    }

    static func inspectPackage(_ source: URL) throws -> (Self,Bool) {
        let archive = try Archive(url: source, accessMode: .read)
        let entries = archive.filter { entry in
            let p = entry.path.components(separatedBy: "/")
            return p.count == 3 && p[0] == "Payload" && p[1].hasSuffix(".app") && entry.type == .file
        }
        func contents(_ entry: Entry) throws -> Data {
            let limit = 8 * 1024 * 1024
            guard entry.uncompressedSize <= UInt64(limit) else { throw Problem("IPA ma’lumoti juda katta") }
            var bytes = Data()
            let crc = try archive.extract(entry) { chunk in
                guard bytes.count + chunk.count <= limit else { throw Problem("Fayl hajmi mos emas") }
                bytes.append(chunk)
            }
            guard crc == entry.checksum else { throw Problem("IPA buzilgan") }
            return bytes
        }
        let plists = entries.filter { $0.path.hasSuffix("/Info.plist") }
        guard plists.count == 1, let plist = plists.first,
              let info = try PropertyListSerialization.propertyList(from: contents(plist),format: nil) as? [String:Any],
              let bid = info["CFBundleIdentifier"] as? String, !bid.isEmpty else { throw Problem("IPA ichida ilova topilmadi") }
        let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? source.deletingPathExtension().lastPathComponent
        let version = info["CFBundleShortVersionString"] as? String ?? info["CFBundleVersion"] as? String ?? "?"
        let icons = info["CFBundleIcons"] as? [String:Any]
        let primary = icons?["CFBundlePrimaryIcon"] as? [String:Any]
        var names = primary?["CFBundleIconFiles"] as? [String] ?? []
        names += info["CFBundleIconFiles"] as? [String] ?? []
        names += [primary?["CFBundleIconName"] as? String,info["CFBundleIconFile"] as? String,"AppIcon","Icon"].compactMap { $0 }
        let bases = names.map { ($0 as NSString).deletingPathExtension.lowercased() }.filter { !$0.isEmpty }
        var candidates: [(Int,Entry)] = []
        for entry in entries {
            let leaf = (entry.path as NSString).lastPathComponent.lowercased()
            guard leaf.hasSuffix(".png"), !leaf.contains("ipad"), bases.contains(where: { leaf.hasPrefix($0) }) else { continue }
            let score = (leaf.contains("60x60") ? 100 : 0) + (leaf.contains("@3x") ? 30 : 0) + (leaf.contains("@2x") ? 20 : 0)
            candidates.append((score,entry))
        }
        var icon: Data?
        for (_, entry) in candidates.sorted(by: { $0.0 > $1.0 }).prefix(6) {
            if let png = try? Self.png(contents(entry),pixels: 180) { icon = png; break }
        }
        let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        var item = Self(id: UUID(),originalTitle: name,originalID: bid,version: version,size: Int64(size),
                        originalIcon: icon,title: name,bundle: bid)
        item.importedFormat = source.pathExtension.lowercased()
        let folder = String(plist.path.dropLast("Info.plist".count))
        let resources = archive[folder + "_CodeSignature/CodeResources"] != nil
        return (item,resources)
    }
    static func store(_ source:URL) throws -> Self {
        let item = try inspectPackage(source).0
        let fm = FileManager.default
        try fm.createDirectory(at: item.directory,withIntermediateDirectories: true)
        do {
            try fm.moveItem(at: source,to: item.ipa)
            try item.persist()
            return item
        } catch {
            try? fm.removeItem(at: item.directory)
            throw error
        }
    }

    static func applyIcon(_ data: Data, app: URL, info: inout [String:Any]) throws {
        for (name,side) in [("TS60x60@2x",120),("TS60x60@3x",180),("TS76x76@2x~ipad",152),("TS83.5x83.5@2x~ipad",167)] {
            try png(data,pixels: side).write(to: app.appendingPathComponent(name+".png"),options: .atomic)
        }
        info.removeValue(forKey: "CFBundleIconName")
        info.removeValue(forKey: "CFBundleIconFile")
        info["CFBundleIconFiles"] = ["TS60x60"]
        info["CFBundleIcons"] = ["CFBundlePrimaryIcon":["CFBundleIconFiles":["TS60x60"]]]
        info["CFBundleIcons~ipad"] = ["CFBundlePrimaryIcon":["CFBundleIconFiles":["TS60x60","TS76x76","TS83.5x83.5"]]]
    }
}

struct AppTile: View {
    let png: Data?
    var side: CGFloat
    var body: some View {
        Group {
            if let png, let image = UIImage(data: png) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [.blue,.indigo], startPoint: .topLeading,endPoint: .bottomTrailing)
                    Image(systemName: "app.dashed").foregroundStyle(.white).font(.system(size: side*0.5))
                }
            }
        }.frame(width: side,height: side).clipShape(RoundedRectangle(cornerRadius: side*0.225,style: .continuous))
        .modifier(IconCap(side: side))
    }
}

struct CertBanner: View {
    let cert: String
    var body: some View {
        HStack {
            VStack(alignment: .leading,spacing: 10) {
                Text("Sertifikat").foregroundStyle(.white.opacity(0.82))
                Text(cert.isEmpty ? "Tanlanmagan" : cert).font(.title2.bold()).lineLimit(2)
                HStack(spacing: 6) {
                    Circle().fill(cert.isEmpty ? Color.orange : .green).frame(width: 9,height: 9)
                    Text(cert.isEmpty ? "Sozlamalarda qo‘shing" : "Keychain’da saqlangan").font(.footnote)
                }
            }
            Spacer()
            Image(systemName: "checkmark.shield.fill").font(.system(size: 76))
                .foregroundStyle(.white, LinearGradient(colors: [.cyan,.blue,.indigo], startPoint: .top,endPoint: .bottom))
                .shadow(color: .cyan.opacity(0.7),radius: 12)
                .symbolEffect(.bounce,value: cert)
        }.padding(20).frame(minHeight: 162).foregroundStyle(.white)
        .background {
            ZStack {
                LinearGradient(colors: [Color(red: 0.02,green: 0.22,blue: 0.66),Color(red: 0.01,green: 0.03,blue: 0.15),.blue], startPoint: .topLeading,endPoint: .bottomTrailing)
                Canvas { context,size in
                    for i in 0..<40 {
                        let t = CGFloat(i) / 39
                        let w = size.width, h = size.height
                        var path = Path()
                        path.move(to: CGPoint(x: -5,y: h*(0.72+t*0.4)))
                        path.addCurve(to: CGPoint(x: w+5,y: h*t),control1: CGPoint(x: w*0.38,y: h*(1.55-t)),control2: CGPoint(x: w*0.7,y: -h*t))
                        context.stroke(path,with: .color(.cyan.opacity(0.26)),lineWidth: 0.6)
                    }
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).stroke(.blue.opacity(0.8)))
    }
}
