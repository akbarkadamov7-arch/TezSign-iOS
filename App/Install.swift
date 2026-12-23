import SwiftUI
import Network
import Security
import ZIPFoundation

// Serve only this installation, only on the phone's loopback interface.
final class LocalInstall: ObservableObject {
    @Published var status = ""
    @Published private(set) var percent = 0
    @Published private(set) var active = false
    @Published private(set) var failure = false
    private var delivered = IndexSet()
    private var connections: [NWConnection] = []
    private var previousIdle = false
    private var sessionID = UUID()

    func fail(_ reason: String) {
        let last = percent
        stop()
        percent = last
        failure = true
        status = reason
    }

    private func update(_ range: Range<Int>, total: Int) {
        guard total > 0, range.upperBound <= total else { return }
        delivered.insert(integersIn: range)
        let next = min(100, 20 + delivered.count * 80 / total)
        if percent == next && !failure && delivered.count != range.count { return }
        failure = false
        percent = next
        status = next == 100 ? "IPA iOS’ga uzatildi. Yakuniy o‘rnatishni bosh ekranda tekshiring." :
            "IPA uzatilmoqda · " + ByteCountFormatter.string(fromByteCount: Int64(delivered.count),countStyle: .file) + " / " + ByteCountFormatter.string(fromByteCount: Int64(total),countStyle: .file)
    }
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "uz.akbar.TezSign.install")
    private var expiry: DispatchWorkItem?
    private var background = UIBackgroundTaskIdentifier.invalid

    func stop() {
        sessionID = UUID()
        if active { UIApplication.shared.isIdleTimerDisabled = previousIdle }
        active = false
        percent = 0
        failure = false
        delivered.removeAll()
        connections.forEach { $0.cancel() }
        connections.removeAll()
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
        let id = sessionID
        percent = 2
        let zip = try Archive(url: file, accessMode: .read)
        guard let entry = zip.first(where: {
            let p = $0.path.components(separatedBy: "/")
            return p.count == 3 && p[0] == "Payload" && p[1].hasSuffix(".app") && p[2] == "Info.plist"
        }), entry.uncompressedSize < 4194304 else { throw Problem("IPA ichida Info.plist topilmadi") }
        var raw = Data()
        let crc = try zip.extract(entry) { chunk in
            guard raw.count + chunk.count <= 4194304 else { throw Problem("Info.plist hajmi juda katta.") }
            raw.append(chunk)
        }
        guard crc == entry.checksum else { throw Problem("Info.plist buzilgan. IPA’ni qayta import qiling.") }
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
            DispatchQueue.main.async {
                guard let self, self.sessionID == id, self.active else { c.cancel(); return }
                self.connections.append(c)
                c.stateUpdateHandler = { [weak self,weak c] state in
                    switch state {
                    case .failed, .cancelled:
                        DispatchQueue.main.async { self?.connections.removeAll { $0 === c } }
                    default: break
                    }
                }
                c.start(queue: networkQueue)
                Self.receive(c, Data(), prefix, file) { [weak self] range,total,issue in
                    DispatchQueue.main.async {
                        guard let self, self.sessionID == id else { return }
                        if let issue, self.percent < 100 {
                            self.failure = true
                            self.status = issue
                        } else if let range { self.update(range,total: total) }
                    }
                }
            }
        }
        server.stateUpdateHandler = { [weak self, weak server] state in
            DispatchQueue.main.async {
                guard let self, let server, self.listener === server else { return }
                switch state {
                case .ready:
                    guard let port = server.port else { self.fail("Mahalliy port ochilmadi. Qayta urinib ko‘ring."); return }
                    self.percent = 10
                    self.status = "Manifest olinmoqda…"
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
                    else { self.fail("Manifest manzili noto‘g‘ri"); return }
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
                            guard let http = response as? HTTPURLResponse else { throw Problem("Manifest xizmati HTTP javobini qaytarmadi.") }
                            guard http.statusCode == 200 else { throw Problem("Manifest xizmati HTTP \(http.statusCode) qaytardi. Keyinroq urinib ko‘ring.") }
                            guard response.url == manifest,
                                  let plist = try PropertyListSerialization.propertyList(from: data,format: nil) as? [String:Any],
                                  let items = plist["items"] as? [[String:Any]], items.count == 1,
                                  let assets = items[0]["assets"] as? [[String:String]], assets.count == 1,
                                  assets[0]["url"] == expected, assets[0]["kind"] == "software-package",
                                  let meta = items[0]["metadata"] as? [String:String],
                                  meta["bundle-identifier"] == bid, meta["bundle-version"] == version, meta["kind"] == "software",
                                  let url = URL(string: "itms-services://?action=download-manifest&url=" + encoded) else {
                                throw Problem("Manifest javobi mos emas")
                            }
                            self.percent = 18
                            self.status = "iOS tasdig‘i kutilmoqda…"
                            let ok = await UIApplication.shared.open(url)
                            guard self.listener === server else { return }
                            if !ok { self.fail("iOS o‘rnatish so‘rovini ochmadi. Qurilma cheklovlarini tekshiring."); return }
                            if self.percent < 20 {
                                self.percent = 20
                                self.status = "iOS oynasida Install tugmasini bosing. TezSign’ni ochiq tuting."
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now()+45) { [weak self] in
                                guard let self, self.sessionID == id, self.delivered.isEmpty else { return }
                                self.status = "iOS faylni so‘ramadi. So‘rov bekor qilingan yoki mahalliy manzil rad etilgan bo‘lishi mumkin. Tasdiqlash oynasini tekshiring."
                            }
                        } catch {
                            guard self.listener === server else { return }
                            self.fail("Manifest · " + explain(error))
                        }
                    }
                case .failed(let e): self.fail("Mahalliy ulanish · " + explain(e))
                default: break
                }
            }
        }
        listener = server
        previousIdle = UIApplication.shared.isIdleTimerDisabled
        active = true
        UIApplication.shared.isIdleTimerDisabled = true
        percent = 5
        let end = DispatchWorkItem { [weak self] in
            guard let self, self.sessionID == id else { return }
            if self.percent == 100 {
                let message = self.status
                self.stop()
                self.percent = 100
                self.status = message
            } else { self.fail("Uzatish vaqti tugadi. TezSign’ni ochiq tutib, qayta urinib ko‘ring.") }
        }
        background = UIApplication.shared.beginBackgroundTask { [weak self] in
            if self?.sessionID == id { end.perform() }
        }
        expiry = end
        DispatchQueue.main.asyncAfter(deadline: .now()+300, execute: end)
        status = "Tayyorlanmoqda…"
        server.start(queue: queue)
    }

    private typealias Report = (Range<Int>?, Int, String?) -> Void

    private static func receive(_ c: NWConnection, _ previous: Data, _ prefix: String, _ file: URL, report: @escaping Report) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, done, err in
            guard let data, err == nil else { c.cancel(); return }
            let all = previous + data
            guard all.count <= 16384, let text = String(data: all, encoding: .utf8) else { c.cancel(); return }
            guard text.contains("\r\n\r\n") else {
                if done { c.cancel() } else { receive(c, all, prefix, file, report: report) }
                return
            }
            let parts = text.components(separatedBy: "\r\n")[0].components(separatedBy: " ")
            guard parts.count == 3, ["GET","HEAD"].contains(parts[0]) else { c.cancel(); return }
            guard parts[1] == prefix+"app.ipa" else { c.cancel(); return }
            guard let handle = try? FileHandle(forReadingFrom: file),
                  let count = try? handle.seekToEnd(), count > 0 else { report(nil,0,"IPA o‘qilmadi. Fayl o‘chirilmaganini tekshiring."); c.cancel(); return }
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
            let offset = Int(start)
            c.send(content: Data(header.utf8), completion: .contentProcessed { error in
                if let error { report(nil,0,explain(error)); c.cancel(); return }
                guard parts[0] != "HEAD" else { c.cancel(); return }
                stream(c,handle,Int(length),offset,Int(count),report)
            })
        }
    }

    private static func stream(_ c: NWConnection, _ f: FileHandle, _ left: Int, _ offset: Int, _ total: Int, _ report: @escaping Report) {
        guard left > 0 else { try? f.close(); c.cancel(); return }
        guard let bytes = try? f.read(upToCount: min(left, 262144)), !bytes.isEmpty else {
            report(nil,0,"IPA o‘qish uzildi. Faylni qayta import qiling.")
            try? f.close(); c.cancel(); return
        }
        let next = offset + bytes.count
        c.send(content: bytes, completion: .contentProcessed { error in
            if let error {
                report(nil,0,"Uzatish to‘xtadi. " + explain(error))
                try? f.close(); c.cancel(); return
            }
            report(offset..<next,total,nil)
            stream(c,f,left-bytes.count,next,total,report)
        })
    }
}

