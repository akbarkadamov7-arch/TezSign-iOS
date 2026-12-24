import Combine
import SwiftUI

// MARK: - Holat

private struct WinterKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Bezak yoqilgan va mavsum ichida bo‘lsa true.
    var winter: Bool {
        get { self[WinterKey.self] }
        set { self[WinterKey.self] = newValue }
    }
}

struct WinterScope: ViewModifier {
    @AppStorage("winter24") private var enabled = true
    @State private var inSeason = Season.isWinter(Date())
    func body(content:Content) -> some View {
        content.environment(\.winter,enabled && inSeason)
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.didBecomeActiveNotification)) { _ in
                inSeason = Season.isWinter(Date())
            }
    }
}

// MARK: - Karta chetidagi qor

enum Frost: String, Identifiable {
    case topLeft = "FrostTopLeft"
    case topLeftBig = "FrostTopLeftBig"
    case topLeftDust = "FrostTopLeftDust"
    case topRight = "FrostTopRight"
    case topRightDust = "FrostTopRightDust"
    case bottomRightDust = "FrostBottomRightDust"
    case bottomLeftTree = "FrostBottomLeftTree"
    case bottomLeftDust = "FrostBottomLeftDust"

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .topLeft: return CGSize(width:146,height:79)
        case .topLeftBig: return CGSize(width:177,height:85)
        case .topLeftDust: return CGSize(width:123,height:77)
        case .topRight: return CGSize(width:157,height:65)
        case .topRightDust: return CGSize(width:152,height:76)
        case .bottomRightDust: return CGSize(width:116,height:46)
        case .bottomLeftTree: return CGSize(width:138,height:68)
        case .bottomLeftDust: return CGSize(width:109,height:42)
        }
    }

    var alignment: Alignment {
        switch self {
        case .topLeft, .topLeftBig, .topLeftDust: return .topLeading
        case .topRight, .topRightDust: return .topTrailing
        case .bottomRightDust: return .bottomTrailing
        case .bottomLeftTree, .bottomLeftDust: return .bottomLeading
        }
    }

    /// Qor karta chetidan ozgina tashqariga chiqadi.
    var offset: CGSize {
        switch self {
        case .topLeft: return CGSize(width:-1,height:-6)
        case .topLeftBig: return CGSize(width:-1,height:-7)
        case .topLeftDust: return CGSize(width:-1,height:-1)
        case .topRight: return CGSize(width:0,height:-2)
        case .topRightDust: return CGSize(width:1,height:-2)
        case .bottomRightDust: return CGSize(width:4,height:4)
        case .bottomLeftTree: return CGSize(width:-7,height:10)
        case .bottomLeftDust: return CGSize(width:-3,height:4)
        }
    }

    /// Yonma-yon kartalardagi qor bir xil ko‘rinmasin.
    static func card(_ index:Int) -> [Frost] {
        let sets:[[Frost]] = [[.topLeftDust,.topRight,.bottomRightDust],[.topLeft,.bottomRightDust],[.topRightDust,.bottomLeftDust]]
        return sets[index % sets.count]
    }
}

struct FrostLayer: View {
    let pieces:[Frost]
    var scale:CGFloat = 1
    @Environment(\.winter) private var winter
    var body: some View {
        if winter {
            ZStack {
                ForEach(pieces) { piece in
                    Image(piece.rawValue).resizable()
                        .frame(width:piece.size.width*scale,height:piece.size.height*scale)
                        .offset(piece.offset)
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:piece.alignment)
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

extension View {
    /// Qor matn ostida, karta fonining ustida turadi.
    func frost(_ pieces:[Frost]) -> some View {
        background { FrostLayer(pieces:pieces) }
    }
}

/// Tizim ro‘yxati qatorining foni: qor faqat birinchi va oxirgi qatorda.
struct FrostRow: View {
    var first = false
    var last = false
    var base:Color = .panel
    var body: some View {
        base.overlay {
            ZStack {
                if first { FrostLayer(pieces:[.topLeftDust,.topRightDust],scale:0.78) }
                if last { FrostLayer(pieces:[.bottomRightDust]) }
            }
        }.clipped()
    }
}

struct IconCap: ViewModifier {
    let side:CGFloat
    @Environment(\.winter) private var winter
    func body(content:Content) -> some View {
        content.overlay {
            if winter {
                Image("IconCap").resizable().frame(width:side*1.2,height:side*1.2).offset(y:-side*0.05)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}

// MARK: - Fon

struct Backdrop: View {
    @Environment(\.winter) private var winter
    var body: some View {
        ZStack {
            Color.ink
            if winter {
                RadialGradient(colors:[Color(red:0.075,green:0.09,blue:0.133),.clear],center:.topTrailing,startRadius:0,endRadius:460)
            }
        }.ignoresSafeArea()
    }
}

// MARK: - Bosh ekran va sozlama

struct ImportHero: View {
    let add:() -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    private let shape = RoundedRectangle(cornerRadius:22)
    /// Juda katta shriftda matnga joy yetishi uchun kub yashiriladi.
    private var showsCube:Bool { !typeSize.isAccessibilitySize }
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            Text("IPA import").font(.caption.weight(.semibold)).padding(.horizontal,9).padding(.vertical,4)
                .background(.white.opacity(0.12),in:RoundedRectangle(cornerRadius:8))
            Text("IPAlarni import qilish").font(.headline).padding(.top,9).fixedSize(horizontal:false,vertical:true)
            Text("Telefondagi IPA faylni tanlang va shu yerda imzolang.").font(.footnote).foregroundStyle(.white.opacity(0.74))
                .fixedSize(horizontal:false,vertical:true).padding(.top,4)
            Button(action:add) {
                Text("Import").font(.subheadline.weight(.semibold)).padding(.horizontal,23).frame(minHeight:44)
                    .background(.tint,in:Capsule()).contentShape(Capsule())
            }.buttonStyle(SpringPress()).padding(.top,9)
        }
        .foregroundStyle(.white).padding(.vertical,15).padding(.leading,17).padding(.trailing,showsCube ? 146 : 17)
        .frame(maxWidth:.infinity,minHeight:172,alignment:.leading)
        .frost([.topLeft,.bottomLeftTree,.topRightDust])
        .background { picture }
    }

    private var picture: some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.21,green:0.10,blue:0.12),Color(red:0.10,green:0.06,blue:0.08)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Rectangle().fill(.tint).opacity(0.32)
                .mask { RadialGradient(colors:[.black,.clear],center:.trailing,startRadius:0,endRadius:260) }
            if showsCube {
                GeometryReader { area in
                    Image("HeroCube").resizable().scaledToFill()
                        .frame(width:152,height:area.size.height).clipped()
                        .frame(maxWidth:.infinity,alignment:.trailing)
                }
            }
        }
        .clipShape(shape)
        .overlay(shape.stroke(.tint,lineWidth:1).opacity(0.5))
        .accessibilityHidden(true)
    }
}

struct WinterCard: View {
    @AppStorage("winter24") private var enabled = true
    @AppStorage("snow24") private var snow = true
    @AppStorage("snowSpeed24") private var speed = 0.28
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var inSeason: Bool { Season.isWinter(Date()) }
    var body: some View {
        VStack(alignment:.leading,spacing:13) {
            Toggle(isOn:$enabled) { Label("Qishki mavzu",systemImage:"snowflake").font(.headline) }.disabled(!inSeason)
            Text(inSeason ? "Yozuv, import kartasi, qor va rangli ikonkalar. 10-yanvardan keyin o‘zi yashirinadi." : "Dekabrda qaytadi.")
                .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            VStack(spacing:13) {
                Toggle("Qor effekti",isOn:$snow)
                HStack(spacing:12) {
                    Image(systemName:"tortoise.fill").accessibilityHidden(true)
                    Slider(value:$speed).accessibilityLabel("Qor tezligi")
                    Image(systemName:"hare.fill").accessibilityHidden(true)
                }.foregroundStyle(.secondary).disabled(!snow)
                if reduce {
                    Text("iPhone sozlamasida «Reduce Motion» yoqilgan, shuning uchun qor yog‘maydi.")
                        .font(.footnote).foregroundStyle(.orange).fixedSize(horizontal:false,vertical:true)
                }
            }.disabled(!enabled || !inSeason)
        }.card([.topLeftBig,.topRightDust,.bottomRightDust]).sensoryFeedback(.selection,trigger:enabled)
    }
}

/// Fayllar ro‘yxatidagi belgi: qishda rangli rasm, boshqa payt tizim belgisi.
struct FileIcon: View {
    let url:URL
    @Environment(\.winter) private var winter
    /// nil: bu tur uchun rangli rasm yo‘q, tizim belgisi qoladi.
    private var picture: String? {
        if url.hasDirectoryPath { return "FolderBlue" }
        switch url.pathExtension.lowercased() {
        case "ipa","tipa": return "FileIpa"
        case "p12": return "FileKey"
        case "mobileprovision": return "FileProfile"
        case "dylib": return "FileDylib"
        case "plist","json": return "FilePlist"
        case "png","jpg","jpeg","heic","txt","log","md","zip": return nil
        default: return "FileOther"
        }
    }
    var body: some View {
        if winter, let picture { Image(picture).resizable().frame(width:38,height:38).accessibilityHidden(true) }
        else { GlyphTile.file(url) }
    }
}
