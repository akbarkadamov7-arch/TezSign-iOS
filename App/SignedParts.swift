import Foundation

/// What iOS needs to find inside an app folder before it agrees to install the app.
enum SignedParts {
    /// Names of the parts that are not there, in words the user can read.
    static func missing(binary:String,exists:(String) -> Bool) -> [String] {
        let parts = [
            (path:"Info.plist",name:"Info.plist"),
            (path:binary,name:"asosiy fayl"),
            (path:"embedded.mobileprovision",name:"profil"),
            (path:"_CodeSignature/CodeResources",name:"imzo")
        ]
        return parts.filter { !exists($0.path) }.map { $0.name }
    }
}
