import Foundation
struct Problem:Error { init(_ message:String) {} }
@main struct Checks {
    static func main() throws {
        let current = ["CFBundleShortVersionString":"2.3","CFBundleVersion":"15"]
        func accepts(_ version:String,_ build:String,_ id:String="uz.tezstore.tezsign",_ exe:String="TezSign") -> Bool {
            let info = ["CFBundleShortVersionString":version,"CFBundleVersion":build,
                "CFBundleIdentifier":id,"CFBundleExecutable":exe,"CFBundlePackageType":"APPL"]
            return (try? UpdatePolicy.permits(info,current:current)) != nil
        }
        precondition(accepts("2.4","16"))
        precondition(accepts("2.10","17"))
        precondition(accepts("2.3","16"))
        precondition(!accepts("2.3","15"))
        precondition(!accepts("2.2.1","99"))
        precondition(!accepts("2..4","16"))
        precondition(!accepts("2.4","16","com.example.other"))
        precondition(!accepts("2.4","16","uz.akbar.TezSign"))
        precondition(!accepts("2.4","16","uz.tezstore.tezsign","Other"))
        precondition(UpdatePolicy.matches("TEAM.uz.tezstore.*",bundle:"uz.tezstore.tezsign"))
        precondition(UpdatePolicy.matches("TEAM.*",bundle:"uz.tezstore.tezsign"))
        precondition(!UpdatePolicy.matches("TEAM.uz.tezstore.X",bundle:"uz.tezstore.tezsign"))
        print("TezSign update checks passed")
    }
}
