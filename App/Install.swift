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

    func start(_ file: URL, identity: SecIdentity, host: String) throws {
        stop()
        guard host == "localhost" || host == "127.0.0.1" else { throw Problem("Mahalliy manzil kerak") }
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
              let local = sec_identity_create(identity) else { throw Problem("IPA yoki TLS sertifikati mos emas") }
        let title = info["CFBundleDisplayName"] as? String ?? bid
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, local)
        let params = NWParameters(tls: tls)
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let server = try NWListener(using: params)
        let token = UUID().uuidString
        let prefix = "/\(token)/"
        server.newConnectionHandler = { [weak server] c in
            guard let port = server?.port else { c.cancel(); return }
            let url = "https://\(host):\(port.rawValue)\(prefix)app.ipa"
            let item: [String:Any] = ["assets":[["kind":"software-package","url":url]],
                "metadata":["bundle-identifier":bid,"bundle-version":version,"kind":"software","title":title]]
            guard let manifest = try? PropertyListSerialization.data(fromPropertyList: ["items":[item]], format: .xml, options: 0)
            else { c.cancel(); return }
            c.start(queue: self.queue)
            Self.receive(c, Data(), prefix, manifest, file)
        }
        server.stateUpdateHandler = { [weak self, weak server] state in
            DispatchQueue.main.async {
                guard let self, let server, self.listener === server else { return }
                switch state {
                case .ready:
                    guard let port = server.port else { return }
                    var link = URLComponents()
                    link.scheme = "itms-services"
                    link.host = ""
                    link.queryItems = [URLQueryItem(name: "action", value: "download-manifest"),
                        URLQueryItem(name: "url", value: "https://\(host):\(port.rawValue)\(prefix)manifest.plist")]
                    guard let url = link.url else { self.stop(); return }
                    UIApplication.shared.open(url) { ok in
                        if !ok { self.stop() }
                        self.status = ok ? "So‘rov iOS’ga yuborildi. O‘rnatishni tasdiqlang va ilovani ochiq tuting." : "iOS so‘rovni ochmadi."
                    }
                case .failed(let e): self.stop(); self.status = e.localizedDescription
                default: break
                }
            }
        }
        listener = server
        background = UIApplication.shared.beginBackgroundTask { [weak self] in self?.stop() }
        let end = DispatchWorkItem { [weak self] in self?.stop() }
        expiry = end
        DispatchQueue.main.asyncAfter(deadline: .now()+300, execute: end)
        status = "Tayyorlanmoqda…"
        server.start(queue: queue)
    }

    private static func receive(_ c: NWConnection, _ previous: Data, _ prefix: String, _ manifest: Data, _ file: URL) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, err in
            guard let data, err == nil else { c.cancel(); return }
            let all = previous + data
            guard all.count <= 16384, let text = String(data: all, encoding: .utf8) else { c.cancel(); return }
            guard text.contains("\r\n\r\n") else {
                if done { c.cancel() } else { receive(c, all, prefix, manifest, file) }
                return
            }
            let parts = text.components(separatedBy: "\r\n")[0].components(separatedBy: " ")
            guard parts.count == 3, ["GET","HEAD"].contains(parts[0]) else { c.cancel(); return }
            let plist = parts[1] == prefix+"manifest.plist"
            guard plist || parts[1] == prefix+"app.ipa" else { c.cancel(); return }
            let handle = plist ? nil : try? FileHandle(forReadingFrom: file)
            var count = UInt64(manifest.count)
            if !plist {
                guard let handle, let total = try? handle.seekToEnd() else { c.cancel(); return }
                count = total
            }
            var start: UInt64 = 0
            var end = count - 1
            var code = "200 OK"
            var extra = ""
            if !plist, let line = text.lowercased().components(separatedBy: "\r\n").first(where: { $0.hasPrefix("range: bytes=") }) {
                let range = line.dropFirst(13).components(separatedBy: "-")
                guard range.count == 2, let low = UInt64(range[0]) else { c.cancel(); return }
                start = low
                end = min(end, UInt64(range[1]) ?? end)
                guard start <= end else { c.cancel(); return }
                code = "206 Partial Content"
                extra = "Content-Range: bytes \(start)-\(end)/\(count)\r\n"
            }
            do { try handle?.seek(toOffset: start) } catch { c.cancel(); return }
            let length = end-start+1
            let mime = plist ? "text/xml" : "application/octet-stream"
            let header = "HTTP/1.1 \(code)\r\nContent-Type: \(mime)\r\nContent-Length: \(length)\r\n\(extra)Accept-Ranges: bytes\r\nConnection: close\r\n\r\n"
            c.send(content: Data(header.utf8), completion: .contentProcessed { error in
                if error != nil || parts[0] == "HEAD" { c.cancel(); return }
                if let handle { stream(c,handle,length) }
                else { c.send(content: manifest, completion: .contentProcessed { _ in c.cancel() }) }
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
