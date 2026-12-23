import SwiftUI

struct GlyphTile: View {
    let icon:String
    let hue:Color
    var body: some View {
        Image(systemName:icon)
            .font(.system(size:18,weight:.semibold))
            .foregroundStyle(.white)
            .frame(width:38,height:38)
            .background(hue.gradient,in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(.white.opacity(0.22)))
            .shadow(color:hue.opacity(0.24),radius:6,y:3)
            .accessibilityHidden(true)
    }
    static func file(_ url: URL) -> Self {
        if url.hasDirectoryPath { return Self(icon:"folder.fill",hue:.blue) }
        switch url.pathExtension.lowercased() {
        case "ipa","tipa": return Self(icon:"shippingbox.fill",hue:.coral)
        case "p12": return Self(icon:"key.fill",hue:.orange)
        case "mobileprovision": return Self(icon:"checkmark.seal.fill",hue:.green)
        case "dylib": return Self(icon:"puzzlepiece.fill",hue:.purple)
        case "zip": return Self(icon:"doc.zipper",hue:.indigo)
        default: return Self(icon:"doc.fill",hue:.gray)
        }
    }
}

struct MenuLine: View {
    let title:String
    let note:String
    let icon:String
    let hue:Color
    init(_ title:String,_ note:String,_ icon:String,_ hue:Color) {
        self.title=title; self.note=note; self.icon=icon; self.hue=hue
    }
    var body: some View {
        HStack(spacing:13) {
            GlyphTile(icon:icon,hue:hue)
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
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            Text(title.uppercased()).font(.caption.bold()).tracking(1.7).foregroundStyle(.secondary).padding(.leading,9)
            VStack(spacing:0) { content() }.padding(.horizontal,15).padding(.vertical,3)
                .background(Color.panel,in:RoundedRectangle(cornerRadius:23))
                .overlay(RoundedRectangle(cornerRadius:23).stroke(.white.opacity(0.08)))
        }
    }
}

struct MenuShortcut: View {
    let title:String
    let subtitle:String
    let icon:String
    let hue:Color
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            HStack {
                Image(systemName:icon).font(.title2.bold()).foregroundStyle(hue)
                Spacer()
                Image(systemName:"arrow.up.right").font(.caption.bold()).foregroundStyle(.secondary)
            }.padding(.bottom,9)
            Text(title).font(.headline.bold())
            Text(subtitle).font(.caption).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
        }.padding(15).frame(maxWidth:.infinity,alignment:.leading)
            .background(LinearGradient(colors:[hue.opacity(0.27),Color.panel],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
            .overlay(RoundedRectangle(cornerRadius:22).stroke(hue.opacity(0.26)))
            .foregroundStyle(.white).multilineTextAlignment(.leading)
    }
}

struct TypePicker: View {
    @AppStorage("type19") var type = 0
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
