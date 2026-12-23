import SwiftUI
import PhotosUI

extension Color {
    static let coral = Color(red:0.93,green:0.29,blue:0.34)
    static let ink = Color.black
    static let panel = Color(red:0.091,green:0.095,blue:0.106)
}
extension View {
    func card() -> some View {
        self.padding(17).frame(maxWidth:.infinity,alignment:.leading)
            .background(Color.panel.opacity(0.93),in:RoundedRectangle(cornerRadius:21))
            .overlay(RoundedRectangle(cornerRadius:21).stroke(LinearGradient(colors:[.white.opacity(0.17),.white.opacity(0.035)],startPoint:.topLeading,endPoint:.bottomTrailing)))
    }
}

struct Intro: View {
    @AppStorage("accepted16") var accepted = false
    @State private var network = false
    @State private var declined = false
    var review = false
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName:network ? "globe" : "hand.raised.fill").font(.title)
                .foregroundStyle(Color.coral).frame(width:68,height:68).background(Color.coral.opacity(0.13),in:Circle())
            Text(network ? "Tarmoq va maxfiylik" : "TezSign’ga xush kelibsiz").font(.title2.bold())
            Text(network ? "O‘rnatishda qanday ma’lumot uzatiladi?" : "Davom etishdan oldin shartlar bilan tanishing.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            ScrollView {
                VStack(alignment:.leading,spacing:15) {
                    if network {
                        block("lock.shield.fill","Mahalliy ma’lumotlar","IPA qurilmada imzolanadi. Saqlangan P12, parol va profil iPhone Keychain’ida turadi.")
                        block("antenna.radiowaves.left.and.right","O‘rnatish xizmati","Rozilik bersangiz, api.palera.in saytiga Bundle ID, versiya, mahalliy port va vaqtinchalik fayl yo‘li yuboriladi. Xizmat IP manzilingizni ham ko‘radi. IPA va P12 yuborilmaydi.")
                        block("exclamationmark.triangle.fill","Internet kerak bo‘ladigan holatlar","Manifest olish va tashqi havolalarni ochish uchun internet kerak. O‘rnatish so‘rovini iOS rad qilishi mumkin.")
                    } else {
                        Text("FOYDALANISH SHARTLARI").font(.caption.bold()).tracking(2).foregroundStyle(Color.coral)
                        Text("Foydalanuvchi kelishuvi").font(.title2.bold())
                        block("doc.text","1. Ilova vazifasi","TezSign IPA fayllarini ko‘rish, tahrirlash va imzolash uchun mo‘ljallangan. Faqat o‘zingizga tegishli yoki foydalanishga ruxsat berilgan fayllarni tanlang.")
                        block("checkmark.shield","2. Sertifikat va plaginlar","Kalit va parolni boshqalarga bermang. Faqat ishonchli kutubxonalarni ulang. Profil muddati tugasa yoki sertifikat bekor qilinsa, ilova ishlamay qolishi mumkin.")
                        block("folder","3. Nusxalar va maxfiylik","Import qilingan IPA kutubxonada saqlanadi. Natijalar Files orqali ko‘rinadi. O‘chirishdan oldin kerakli nusxalarni saqlang.")
                    }
                }.padding(.vertical,10)
            }
            HStack {
                Button(network ? "Ortga" : review ? "Yopish" : "Rad etish") {
                    if network { network = false } else if review { dismiss() } else { declined = true }
                }.frame(maxWidth:.infinity).padding(.vertical,14).overlay(RoundedRectangle(cornerRadius:14).stroke(.gray))
                Button(network ? (review ? "Yopish" : "Boshlash") : (review ? "Keyingi" : "Roziman")) {
                    if !network { network = true } else if review { dismiss() } else { accepted = true }
                }.frame(maxWidth:.infinity).padding(.vertical,14).background(Color.coral,in:RoundedRectangle(cornerRadius:14))
            }.font(.headline).foregroundStyle(.white)
        }.padding(19).background(Color.ink.ignoresSafeArea())
        .alert("Shartlar qabul qilinmadi",isPresented:$declined) { Button("Tushunarli") {} } message: { Text("TezSign’dan foydalanish uchun shartlarni qabul qiling yoki ilovani yoping.") }
    }
    func block(_ icon:String,_ title:String,_ description:String) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Label(title,systemImage:icon).font(.headline)
            Text(description).font(.subheadline).lineSpacing(4).foregroundStyle(.white.opacity(0.85))
        }.card()
    }
}

struct Dock: View {
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Namespace private var slide
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Binding var selection:Int
    let names = ["Loyihalar","Ilovalar","Fayllar","Sozlama"]
    let icons = ["shippingbox","square.grid.2x2","folder","gearshape"]
    let ids = [0,3,1,2]
    var body: some View {
        HStack(spacing:8) {
            HStack(spacing:0) {
                ForEach(0..<4,id:\.self) { i in
                    let on = ids[i] == selection
                    Button { selection = ids[i] } label: {
                        VStack(spacing:4) {
                            Image(systemName:icons[i])
                                .symbolVariant(on ? .fill : .none)
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size:22,weight:.medium))
                                .frame(width:30,height:26)
                                .scaleEffect(on && !reduce ? 1.06 : 1)
                                .accessibilityHidden(true)
                            Text(names[i]).font(.system(size:11,weight:.bold)).lineLimit(1).minimumScaleFactor(0.7)
                        }.frame(maxWidth:.infinity,minHeight:55)
                            .foregroundStyle(on ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.78)))
                            .background {
                                if on {
                                    Capsule().fill(.white.opacity(0.09))
                                        .overlay(Capsule().stroke(.white.opacity(0.1)))
                                        .matchedGeometryEffect(id:"tab",in:slide)
                                }
                            }.contentShape(Capsule())
                    }.buttonStyle(SpringPress()).accessibilityLabel(i == 3 ? "Sozlamalar" : names[i]).accessibilityAddTraits(on ? .isSelected : [])
                }
            }.animation(reduce ? nil : .spring(response:0.35,dampingFraction:1),value:selection)
            .sensoryFeedback(.selection,trigger:selection)
            .padding(5).background(solid ? AnyShapeStyle(Color.panel) : AnyShapeStyle(.regularMaterial),in:Capsule()).overlay(Capsule().stroke(.white.opacity(0.16)))
        }.padding(.horizontal,12).padding(.bottom,3)
    }
}

struct Flakes: View {
    @AppStorage("snowSpeed") var speed = 0.35
    @State private var origin = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval:1/24)) { tick in
            Canvas { ctx,size in
                let t = tick.date.timeIntervalSince(origin)
                for i in 0..<32 {
                    let x = CGFloat((i*73)%101)/101 * size.width + CGFloat(sin(t+Double(i)))*7
                    let y = (Double(i*137)+t*(12+speed*55)*Double(3+i%4)/4).truncatingRemainder(dividingBy:Double(size.height)+12)
                    let r = CGFloat(2+i%4)
                    if i%6 == 0 {
                        ctx.draw(Text("❄").font(.caption2).foregroundStyle(.white.opacity(0.6)),at:CGPoint(x:x,y:y))
                    } else {
                        ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:r,height:r)),with:.color(.white.opacity(0.33)))
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct Look: View {
    @AppStorage("snow") var snow = true
    @AppStorage("snowSpeed") var speed = 0.35
    @AppStorage("accent16") var color = 0
    @AppStorage("wall16") var wallpaper = Data()
    @State private var photo: PhotosPickerItem?
    @State private var problem = ""
    static let colors:[Color] = [.coral,.orange,.mint,.blue,.purple,.pink]
    var body: some View {
        ScrollView {
            VStack(spacing:16) {
                VStack(alignment:.leading,spacing:15) {
                    Label("Qishki mavzu",systemImage:"snowflake").font(.headline)
                    Toggle("Qor effekti",isOn:$snow)
                    Divider()
                    Text("Qor tezligi")
                    HStack { Image(systemName:"tortoise.fill").foregroundStyle(.tint); Slider(value:$speed); Image(systemName:"hare.fill").foregroundStyle(.tint) }.disabled(!snow)
                }.card()
                HStack {
                    if let img = UIImage(data:wallpaper) {
                        Image(uiImage:img).resizable().scaledToFill().frame(width:62,height:94).clipped().cornerRadius(10)
                    } else { Image(systemName:"photo").font(.title).frame(width:65,height:92).background(.quaternary,in:RoundedRectangle(cornerRadius:12)) }
                    VStack(alignment:.leading,spacing:8) {
                        Text("Loyiha foni").font(.headline)
                        PhotosPicker("Rasm tanlash",selection:$photo,matching:.images).buttonStyle(.borderedProminent)
                        if !wallpaper.isEmpty { Button("Olib tashlash") { wallpaper = Data(); photo = nil } }
                    }
                }.card()
                VStack(alignment:.leading,spacing:16) {
                    Label("Aksent rangi",systemImage:"paintpalette.fill").font(.headline)
                    HStack {
                        ForEach(Self.colors.indices,id:\.self) { i in
                            Button { color = i } label: {
                                Circle().fill(Self.colors[i]).frame(maxWidth:42).overlay { if color == i { Image(systemName:"checkmark").foregroundStyle(.white) } }
                            }.accessibilityLabel(["Qizil","To‘q sariq","Yashil","Ko‘k","Binafsha","Pushti"][i])
                        }
                    }.frame(height:42)
                }.card()
                TypePicker()
                Text(problem).foregroundStyle(.orange)
            }.padding(18)
        }.background(Color.ink).navigationTitle("Ilova mavzusi").navigationBarTitleDisplayMode(.inline)
        .task(id:photo) {
            guard let photo else { return }
            do {
                guard let data = try await photo.loadTransferable(type:Data.self), let img = UIImage(data:data) else { throw Problem("Rasm ochilmadi") }
                let ratio = min(1,1024/max(img.size.width,img.size.height))
                let size = CGSize(width:img.size.width*ratio,height:img.size.height*ratio)
                let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
                let jpg = UIGraphicsImageRenderer(size:size,format:fmt).jpegData(withCompressionQuality:0.7) { _ in img.draw(in:CGRect(origin:.zero,size:size)) }
                try Task.checkCancellation()
                wallpaper = jpg
                problem = ""
            } catch { if !Task.isCancelled { problem = explain(error) } }
        }
    }
}

struct SignedApps:View {
    let revision:Int
    let install:(URL)->Void
    @State private var entries:[URL] = []
    private func loadOutputs() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at:.documentsDirectory,includingPropertiesForKeys:nil)
            .filter { ["ipa","tipa"].contains($0.pathExtension.lowercased()) && $0.lastPathComponent.hasPrefix("TezSign-") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
    @State private var issue = ""
    var body: some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:13) {
                if !entries.isEmpty {
                    HStack {
                        Text("Imzolangan").font(.title3.bold())
                        Text(String(entries.count)).font(.caption.bold()).padding(7).background(.quaternary,in:Circle())
                    }
                }
                ForEach(entries,id:\.self) { url in
                    OutputCard(url:url,install:install).modifier(LiftIn(delay:url == entries.first ? 0 : 0.07))
                }
            }.padding(18)
        }.background(Color.ink).refreshable {
            entries = (try? loadOutputs()) ?? entries
        }.overlay { if entries.isEmpty { ContentUnavailableView("IPA topilmadi",systemImage:"tray",description:Text(issue.isEmpty ? "Imzolangan fayllar shu yerda ko‘rinadi." : issue)) } }
        .navigationTitle("Ilovalar")
        .toolbar { NavigationLink { ActivityLog() } label: { Label("Jurnal",systemImage:"clock.arrow.circlepath") } }
        .task(id:revision) {
            do {
                entries = try loadOutputs()
            } catch { issue = explain(error) }
        }
    }
}
