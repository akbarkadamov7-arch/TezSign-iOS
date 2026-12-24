import Foundation

struct UpdatePolicy {
    static func permits(_ info:[String:Any], current:[String:Any]) throws -> String {
        guard info["CFBundleIdentifier"] as? String == "uz.tezstore.tezsign",
              info["CFBundleExecutable"] as? String == "TezSign",
              info["CFBundlePackageType"] as? String == "APPL" else {
            throw Problem("Bu TezSign yangilanishi emas. Asl TezSign IPA faylini tanlang.")
        }
        guard let version = info["CFBundleShortVersionString"] as? String,
              let installed = current["CFBundleShortVersionString"] as? String,
              let build = info["CFBundleVersion"] as? String, let number = Int(build),
              let old = current["CFBundleVersion"] as? String, let previous = Int(old),
              let next = parts(version), let now = parts(installed) else {
            throw Problem("Versiya yoki yig‘ilma raqami noto‘g‘ri.")
        }
        guard number > previous, !next.lexicographicallyPrecedes(now) else {
            throw Problem("Tanlangan versiya (\(version) · \(build)) yangi emas.")
        }
        return "\(version) · \(build)"
    }

    private static func parts(_ version:String) -> [Int]? {
        let fields = version.split(separator:".",omittingEmptySubsequences:false)
        guard (1...3).contains(fields.count) else { return nil }
        var result = [0,0,0]
        for (index,field) in fields.enumerated() {
            guard field.allSatisfy({ $0.isASCII && $0.isNumber }), let value = Int(field) else { return nil }
            result[index] = value
        }
        return result
    }

    static func matches(_ pattern:String, bundle:String) -> Bool {
        guard !bundle.isEmpty, let dot = pattern.firstIndex(of:".") else { return false }
        let allowed = String(pattern[pattern.index(after:dot)...])
        if allowed == "*" { return true }
        if allowed.hasSuffix(".*") { return bundle.hasPrefix(String(allowed.dropLast())) }
        return allowed == bundle
    }
}
