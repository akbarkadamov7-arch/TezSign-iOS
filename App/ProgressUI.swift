import SwiftUI
import Security
import ZIPFoundation

final class SignMeter: @unchecked Sendable {
    private let lock = NSLock()
    private var stage = "Tayyorlanmoqda"
    private var lines:[String] = []
    var log:String {
        lock.lock()
        defer { lock.unlock() }
        return lines.joined(separator:"\n")
    }
    func note(_ text:String) {
        lock.lock()
        defer { lock.unlock() }
        lines.append(text)
    }
    private var base = 0.0
    private var weight = 0.0
    private var child: Progress?

    func mark(_ text: String, _ value: Double, _ span: Double = 0, _ progress: Progress? = nil) {
        lock.lock()
        defer { lock.unlock() }
        if stage != text { lines.append("\(Int(value))%  " + text) }
        stage = text
        base = value
        weight = span
        child = progress
    }

    var snapshot: (String, Int) {
        lock.lock()
        defer { lock.unlock() }
        let amount = min(1, max(0, child?.fractionCompleted ?? 0))
        return (stage, min(100,Int(base + weight * amount)))
    }
}

struct MeterView: View {
    let label: String
    let percent: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        VStack(alignment: .leading,spacing: 12) {
            HStack {
                Text(label).font(.subheadline.weight(.medium))
                Spacer()
                Text("\(percent)%").font(.title3.bold().monospacedDigit()).foregroundStyle(.tint)
                    .contentTransition(.numericText())
            }
            ProgressView(value: Double(percent),total: 100).tint(Color.coral)
        }
        .animation(reduce ? nil : .easeOut(duration: 0.15),value: percent)
        .accessibilityElement(children: .combine)
    }
}

struct SigningOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let meter: SignMeter
    var body: some View {
        ZStack {
            Color.black.opacity(0.48).ignoresSafeArea()
            TimelineView(.periodic(from: .now, by: 0.12)) { _ in
                let state = meter.snapshot
                VStack(spacing: 18) {
                    ZStack {
                        Circle().stroke(.white.opacity(0.1),lineWidth:7)
                        Circle().trim(from:0,to:CGFloat(state.1)/100).stroke(.tint,style:StrokeStyle(lineWidth:7,lineCap:.round))
                            .rotationEffect(.degrees(-90))
                            .animation(reduce ? nil : .linear(duration:0.12),value:state.1)
                        Image(systemName:"hammer.fill").font(.largeTitle).foregroundStyle(.tint)
                    }.frame(width:94,height:94)
                    Text("Imzolash").font(.title2.bold())
                    MeterView(label: state.0, percent: state.1)
                    Text("TezSign’ni ochiq tuting").font(.footnote).foregroundStyle(.secondary)
                }.padding(24).frame(maxWidth: 360).background(.regularMaterial,in: RoundedRectangle(cornerRadius: 24)).padding(24)
            }
        }
    }
}

func explain(_ error: Error) -> String {
    if let problem = error as? Problem { return problem.localizedDescription }
    let e = error as NSError
    let code = " (\(e.domain) \(e.code))"
    if e.domain == NSCocoaErrorDomain {
        switch e.code {
        case NSFileWriteOutOfSpaceError: return "Bo‘sh joy yetmaydi. Keraksiz fayllarni o‘chirib qayta urining."
        case NSFileReadNoPermissionError, NSFileWriteNoPermissionError: return "Faylga kirish imkoni yo‘q. Uni iPhone’ga saqlab, Files orqali qayta tanlang."
        case NSFileReadNoSuchFileError, NSFileNoSuchFileError: return "Fayl topilmadi. Files’dan qayta import qiling."
        case NSFileWriteFileExistsError: return "Shu nomli fayl mavjud. Boshqa nom bilan saqlang."
        default: break
        }
    }
    if e.domain == NSURLErrorDomain {
        switch e.code {
        case NSURLErrorTimedOut: return "Manifest xizmati vaqtida javob bermadi. Internetni tekshirib qayta urining."
        case NSURLErrorNotConnectedToInternet: return "Internet yo‘q. Manifest olish uchun Wi-Fi yoki mobil internetni yoqing."
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed: return "api.palera.in manzili topilmadi. DNS va tarmoqni tekshiring."
        case NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted: return "HTTPS ulanishini tasdiqlab bo‘lmadi. Sana va vaqtni tekshiring."
        default: break
        }
    }
    if error is Archive.ArchiveError {
        return "IPA arxivini qayta ishlashda xato. Fayl to‘liq yuklanganini tekshiring. \(String(describing:error))"
    }
    return e.localizedDescription + code
}

extension Credentials {
    // These metadata checks are for diagnostics. iOS validates the actual signature and trust.
    @discardableResult func inspect() throws -> CertificateInfo {
        var result: CFArray?
        let options = [kSecImportExportPassphrase as String:password] as CFDictionary
        let status = SecPKCS12Import(key as CFData,options,&result)
        if status == errSecAuthFailed { throw Problem("P12 paroli mos emas yoki fayl buzilgan. Parolni qayta kiriting.") }
        guard status == errSecSuccess, let first = (result as? [[String:Any]])?.first,
              let value = first[kSecImportItemIdentity as String], CFGetTypeID(value as CFTypeRef) == SecIdentityGetTypeID()
        else { throw Problem("P12 ochilmadi (\(status)). Parolni va yopiq kalit bilan eksport qilingan .p12 faylini tekshiring.") }
        var cert: SecCertificate?
        guard SecIdentityCopyCertificate(value as! SecIdentity,&cert) == errSecSuccess, let cert else {
            throw Problem("P12 ichidan sertifikat topilmadi.")
        }
        guard let start = profile.range(of: Data("<plist".utf8)),
              let end = profile.range(of: Data("</plist>".utf8),in: start.lowerBound..<profile.endIndex),
              let fields = try? PropertyListSerialization.propertyList(from: profile.subdata(in: start.lowerBound..<end.upperBound),format: nil) as? [String:Any],
              let expiry = fields["ExpirationDate"] as? Date,
              let certs = fields["DeveloperCertificates"] as? [Data] else {
            throw Problem("Profil ma’lumotlari o‘qilmadi. Apple bergan .mobileprovision faylini tanlang.")
        }
        guard expiry > Date() else { throw Problem("Profil muddati \(expiry.formatted(date:.numeric,time:.omitted)) kuni tugagan. Yangi profil tanlang.") }
        guard certs.contains(SecCertificateCopyData(cert) as Data) else {
            throw Problem("P12 sertifikati ushbu profilga kiritilmagan. Shu sertifikatga mos profilni tanlang.")
        }
        let ent = fields["Entitlements"] as? [String:Any]
        let devices = fields["ProvisionedDevices"] as? [String] ?? []
        let all = fields["ProvisionsAllDevices"] as? Bool == true
        let dev = ent?["get-task-allow"] as? Bool == true
        let type = all ? "Enterprise" : dev ? "Development" : devices.isEmpty ? "App Store" : "Ad Hoc"
        return CertificateInfo(subject:(SecCertificateCopySubjectSummary(cert) as String?) ?? name,
            expiry:expiry,team:fields["TeamName"] as? String ?? "—",
            teamID:(fields["TeamIdentifier"] as? [String])?.first ?? "—",
            type:type,devices:devices,intendedID:ent?["application-identifier"] as? String ?? "—")
    }
}
