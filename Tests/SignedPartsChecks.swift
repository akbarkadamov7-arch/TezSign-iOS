import Foundation

@main struct SignedPartsChecks {
    static func main() {
        let whole:Set<String> = ["Info.plist","Demo","embedded.mobileprovision","_CodeSignature/CodeResources"]
        func missing(_ files:Set<String>) -> [String] {
            SignedParts.missing(binary:"Demo",exists:{ files.contains($0) })
        }
        precondition(missing(whole).isEmpty)
        precondition(missing(whole.subtracting(["embedded.mobileprovision"])) == ["profil"])
        precondition(missing(whole.subtracting(["_CodeSignature/CodeResources"])) == ["imzo"])
        precondition(missing(whole.subtracting(["Demo"])) == ["asosiy fayl"])
        precondition(missing([]) == ["Info.plist","asosiy fayl","profil","imzo"])
        print("TezSign signed parts checks passed")
    }
}
