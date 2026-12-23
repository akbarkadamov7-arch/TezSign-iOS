import SwiftUI
import Network
import Security
import ZIPFoundation

// Serve only this installation, only on the phone's loopback interface.
final class LocalInstall: ObservableObject {
    @Published var status = ""
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "uz.akbar.TezSign.install")
    private var expiry: DispatchWorkItem?
    private var background = UIBackgroundTaskIdentifier.invalid

    func stop() {
        expiry?.cancel()
        listener?.cancel()
        listener = nil
        if background != .invalid {
            UIApplication.shared.endBackgroundTask(background)
            background = .invalid
        }
        status = ""
    }

    func start(_ file: URL) throws {
        stop()
        let zip = try Archive(url: file, accessMode: .read)
        guard let entry = zip.first(where: {
            let p = $0.path.components(separatedBy: "/")
            return p.count == 3 && p[0] == "Payload" && p[1].hasSuffix(".app") && p[2] == "Info.plist"
        }), entry.uncompressedSize < 4194304 else { throw Problem("IPA ichida Info.plist topilmadi") }
        var raw = Data()
        _ = try zip.extract(entry) { raw.append($0) }
        guard let info = try PropertyListSerialization.propertyList(from: raw, format: nil) as? [String:Any],
              let bid = info["CFBundleIdentifier"] as? String,
              let version = info["CFBundleVersion"] as? String,
              bid.range(of: "^[A-Za-z0-9-][A-Za-z0-9.-]{0,254}$",options: .regularExpression) != nil,
              !bid.contains(".."),
              version.range(of: "^[A-Za-z0-9-][A-Za-z0-9.-]{0,63}$",options: .regularExpression) != nil
        else { throw Problem("Bundle ID yoki versiya mos emas") }
        let params = NWParameters.tcp
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        params.requiredInterfaceType = .loopback
        let server = try NWListener(using: params)
        let token = UUID().uuidString
        let prefix = "/\(token)/"
        let networkQueue = queue
        server.newConnectionHandler = { [weak self] c in
            c.start(queue: networkQueue)
            Self.receive(c, Data(), prefix, file) { [weak self] in
                DispatchQueue.main.async { self?.status = "iOS IPA faylini iPhone ichidan o‘qiyapti." }
            }
        }
        server.stateUpdateHandler = { [weak self, weak server] state in
            DispatchQueue.main.async {
                guard let self, let server, self.listener === server else { return }
                switch state {
                case .ready:
                    guard let port = server.port else { return }
                    let expected = "http://127.0.0.1:\(port.rawValue)\(prefix)app.ipa"
                    var generator = URLComponents()
                    generator.scheme = "https"
                    generator.host = "api.palera.in"
                    generator.path = "/genPlist"
                    generator.queryItems = [
                        URLQueryItem(name: "bundleid", value: bid),
                        URLQueryItem(name: "name", value: "TezSign"),
                        URLQueryItem(name: "version", value: version),
                        URLQueryItem(name: "fetchurl", value: expected)
                    ]
                    guard let manifest = generator.url,
                          let encoded = manifest.absoluteString.addingPercentEncoding(withAllowedCharacters: .alphanumerics)
                    else { self.stop(); self.status = "Manifest manzili noto‘g‘ri"; return }
                    Task { @MainActor in
                        do {
                            var request = URLRequest(url: manifest, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
                            request.httpMethod = "GET"
                            let config = URLSessionConfiguration.ephemeral
                            config.httpShouldSetCookies = false
                            config.urlCache = nil
                            let session = URLSession(configuration: config)
                            defer { session.finishTasksAndInvalidate() }
                            let (data,response) = try await session.data(for: request)
                            guard self.listener === server else { return }
                            guard (response as? HTTPURLResponse)?.statusCode == 200, response.url == manifest,
                                  let plist = try PropertyListSerialization.propertyList(from: data,format: nil) as? [String:Any],
                                  let items = plist["items"] as? [[String:Any]], items.count == 1,
                                  let assets = items[0]["assets"] as? [[String:String]], assets.count == 1,
                                  assets[0]["url"] == expected, assets[0]["kind"] == "software-package",
                                  let meta = items[0]["metadata"] as? [String:String],
                                  meta["bundle-identifier"] == bid, meta["bundle-version"] == version, meta["kind"] == "software",
                                  let url = URL(string: "itms-services://?action=download-manifest&url=" + encoded) else {
                                throw Problem("Manifest javobi mos emas")
                            }
                            let ok = await UIApplication.shared.open(url)
                            guard self.listener === server else { return }
                            if !ok { self.stop() }
                            if !ok { self.status = "iOS so‘rovni ochmadi." }
                            else if self.status == "Tayyorlanmoqda…" {
                                self.status = "iOS so‘rovni oldi. Tasdiqlang va TezSign’ni ochiq tuting."
                            }
                        } catch {
                            guard self.listener === server else { return }
                            self.stop()
                            self.status = "api.palera.in bilan ulanish xatosi. " + error.localizedDescription
                        }
                    }
                case .failed(let e): self.stop(); self.status = e.localizedDescription
                default: break
                }
            }
        }
        listener = server
        background = UIApplication.shared.beginBackgroundTask { [weak self] in self?.stop() }
        let end = DispatchWorkItem { [weak self] in self?.stop(); self?.status = "Vaqt tugadi. Qayta urinib ko‘ring." }
        expiry = end
        DispatchQueue.main.asyncAfter(deadline: .now()+300, execute: end)
        status = "Tayyorlanmoqda…"
        server.start(queue: queue)
    }

    private static func receive(_ c: NWConnection, _ previous: Data, _ prefix: String, _ file: URL, started: @escaping () -> Void) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, err in
            guard let data, err == nil else { c.cancel(); return }
            let all = previous + data
            guard all.count <= 16384, let text = String(data: all, encoding: .utf8) else { c.cancel(); return }
            guard text.contains("\r\n\r\n") else {
                if done { c.cancel() } else { receive(c, all, prefix, file, started: started) }
                return
            }
            let parts = text.components(separatedBy: "\r\n")[0].components(separatedBy: " ")
            guard parts.count == 3, ["GET","HEAD"].contains(parts[0]) else { c.cancel(); return }
            guard parts[1] == prefix+"app.ipa", let handle = try? FileHandle(forReadingFrom: file),
                  let count = try? handle.seekToEnd(), count > 0 else { c.cancel(); return }
            var start: UInt64 = 0
            var end = count - 1
            var code = "200 OK"
            var extra = ""
            if let line = text.lowercased().components(separatedBy: "\r\n").first(where: { $0.hasPrefix("range: bytes=") }) {
                let range = line.dropFirst(13).components(separatedBy: "-")
                guard range.count == 2, let low = UInt64(range[0]) else { c.cancel(); return }
                start = low
                end = min(end, UInt64(range[1]) ?? end)
                guard start <= end else { c.cancel(); return }
                code = "206 Partial Content"
                extra = "Content-Range: bytes \(start)-\(end)/\(count)\r\n"
            }
            do { try handle.seek(toOffset: start) } catch { c.cancel(); return }
            let length = end-start+1
            let mime = "application/octet-stream"
            let header = "HTTP/1.1 \(code)\r\nContent-Type: \(mime)\r\nContent-Length: \(length)\r\n\(extra)Accept-Ranges: bytes\r\nConnection: close\r\n\r\n"
            c.send(content: Data(header.utf8), completion: .contentProcessed { error in
                if error != nil || parts[0] == "HEAD" { c.cancel(); return }
                started()
                stream(c,handle,length)
            })
        }
    }

    private static func stream(_ c: NWConnection, _ f: FileHandle, _ left: UInt64) {
        guard left > 0, let bytes = try? f.read(upToCount: Int(min(left, 262144))), !bytes.isEmpty else {
            try? f.close(); c.cancel(); return
        }
        c.send(content: bytes, completion: .contentProcessed { error in
            if error == nil { stream(c,f,left-UInt64(bytes.count)) }
            else { try? f.close(); c.cancel() }
        })
    }
}

