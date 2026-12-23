import SwiftUI

struct GlyphTile: View {
    let icon:String
    var body: some View {
        Image(systemName:icon)
            .symbolRenderingMode(.hierarchical)
            .font(.title2.weight(.medium))
            .foregroundStyle(.tint)
            .frame(width:32,height:36)
            .accessibilityHidden(true)
    }
    static func file(_ url: URL) -> Self {
        if url.hasDirectoryPath { return Self(icon:"folder.fill") }
        switch url.pathExtension.lowercased() {
        case "ipa","tipa": return Self(icon:"shippingbox")
        case "p12": return Self(icon:"key")
        case "mobileprovision": return Self(icon:"checkmark.seal")
        case "dylib": return Self(icon:"puzzlepiece.extension")
        case "png","jpg","jpeg","heic": return Self(icon:"photo")
        case "plist","json": return Self(icon:"list.bullet.rectangle")
        case "txt","log","md": return Self(icon:"doc.text")
        case "zip": return Self(icon:"doc.zipper")
        default: return Self(icon:"doc")
        }
    }
}

struct MenuLine: View {
    let title:String
    let note:String
    let icon:String
    init(_ title:String,_ note:String,_ icon:String) {
        self.title=title; self.note=note; self.icon=icon
    }
    var body: some View {
        HStack(spacing:13) {
            GlyphTile(icon:icon)
            VStack(alignment:.leading,spacing:3) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(.white)
                if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.white.opacity(0.64)) }
            }
            Spacer(minLength:2)
            Image(systemName:"chevron.right").font(.caption.bold()).foregroundStyle(.white.opacity(0.42))
        }.multilineTextAlignment(.leading).padding(.vertical,12).contentShape(Rectangle())
    }
}

struct MenuBlock<Content: View>: View {
    let title:String
    var pieces:[Frost] = []
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            Text(title.uppercased()).font(.caption.bold()).tracking(1.7).foregroundStyle(.secondary).padding(.leading,9)
            VStack(spacing:0) { content() }.padding(.horizontal,15).padding(.vertical,3)
                .frost(pieces)
                .background {
                    RoundedRectangle(cornerRadius:23).fill(Color.panel)
                        .overlay(RoundedRectangle(cornerRadius:23).stroke(.white.opacity(0.08)))
                }
        }
    }
}

struct TypePicker: View {
    @AppStorage("type19") var type = 1
    static let styles:[Font.Design] = [.rounded,.default,.serif]
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Label("Shrift",systemImage:"textformat.size").font(.headline)
            HStack(spacing:9) {
                ForEach(0..<3,id:\.self) { i in
                    Button { type = i } label: {
                        VStack(spacing:5) {
                            Text("Aa").font(.system(.title,design:Self.styles[i],weight:.bold))
                            Text(["Yumaloq","Tizim","Serif"][i]).font(.caption.weight(.semibold))
                        }.frame(maxWidth:.infinity).padding(.vertical,12)
                            .background(type == i ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.07)),in:RoundedRectangle(cornerRadius:15))
                            .foregroundStyle(.white)
                    }.buttonStyle(SpringPress()).accessibilityAddTraits(type == i ? .isSelected : [])
                }
            }
        }.card().sensoryFeedback(.selection,trigger:type)
    }
}
