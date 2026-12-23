import Foundation
struct Problem:Error { init(_ message:String) {} }
@main struct Checks {
    static func main() throws {
        let current = ["CFBundleShortVersionString":"2.3","CFBundleVersion":"15"]
        func accepts(_ version:String,_ build:String,_ id:String="uz.akbar.TezSign",_ exe:String="TezSign") -> Bool {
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
        precondition(!accepts("2.4","16","uz.akbar.TezSign","Other"))
        precondition(UpdatePolicy.matches("TEAM.uz.akbar.*",bundle:"uz.akbar.TezSign"))
        precondition(UpdatePolicy.matches("TEAM.*",bundle:"uz.akbar.TezSign"))
        precondition(!UpdatePolicy.matches("TEAM.uz.akbar.X",bundle:"uz.akbar.TezSign"))
        print("TezSign update checks passed")
    }
}
