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
    case button = "FrostButton"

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
        case .button: return CGSize(width:89,height:19)
        }
    }

    var alignment: Alignment {
        switch self {
        case .topLeft, .topLeftBig, .topLeftDust, .button: return .topLeading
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
        case .button: return CGSize(width:0,height:-1)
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

// MARK: - Fon va yog‘ayotgan qor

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

/// Qor bosib o‘tgan yo‘l. Tezlik o‘zgarganda parchalar joyidan sakrab ketmaydi.
private final class SnowTravel {
    private var last:Date?
    private var distance = 0.0
    func advance(to now:Date,speed:Double) -> Double {
        let step = min(max(now.timeIntervalSince(last ?? now),0),0.1)
        last = now
        distance += step*speed
        return distance
    }
}

private struct Flake {
    let x:Double
    let start:Double
    let pace:Double
    let sway:Double
    let size:Double
    let opacity:Double
    let crystal:Bool
    init(_ index:Int) {
        func part(_ step:Double) -> Double { (Double(index)*step + 0.37).truncatingRemainder(dividingBy:1) }
        x = part(0.6180339)
        start = part(0.7548776)
        pace = 0.55 + part(0.5698402)*0.75
        sway = part(0.3247179)*2*Double.pi
        crystal = index % 4 == 0
        size = crystal ? 9 + part(0.8191725)*4 : 2 + part(0.8191725)*3
        opacity = crystal ? 0.5 : 0.28 + part(0.4501875)*0.4
    }
    static let all = (0..<26).map(Flake.init)
}

struct Snowfall: View {
    @Environment(\.winter) private var winter
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("snow24") private var enabled = true
    @AppStorage("snowSpeed24") private var speed = 0.28
    @State private var travel = SnowTravel()
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        ZStack {
            // Quvvat tejalayotganda qor to‘xtab qolmaydi, butunlay yo‘qoladi.
            if winter && enabled && !reduce && !lowPower {
                TimelineView(.animation(minimumInterval:1.0/30,paused:phase != .active)) { timeline in
                    Canvas { context,size in
                        draw(context,size,distance:travel.advance(to:timeline.date,speed:14+speed*70))
                    }
                }
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange).receive(on:RunLoop.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func draw(_ context:GraphicsContext,_ size:CGSize,distance:Double) {
        let height = Double(size.height) + 30
        guard size.width > 0, height > 30 else { return }
        var crystal = context.resolve(Image(systemName:"snowflake"))
        crystal.shading = .color(.white)
        for flake in Flake.all {
            let y = (flake.start*height + distance*flake.pace).truncatingRemainder(dividingBy:height) - 15
            let x = flake.x*Double(size.width) + sin(y/46+flake.sway)*9
            // Sahifa chetida birdan kesilmasin.
            let edge = min(1,max(0,min(y,Double(size.height)-y)/44))
            let rect = CGRect(x:x-flake.size/2,y:y-flake.size/2,width:flake.size,height:flake.size)
            var layer = context
            layer.opacity = flake.opacity*edge
            if flake.crystal { layer.draw(crystal,in:rect) }
            else { layer.fill(Path(ellipseIn:rect),with:.color(.white)) }
        }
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
