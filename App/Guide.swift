import SwiftUI

// MARK: - Qadamlar

enum GuideScene { case importing, certificate, signing, copy }

struct GuideStep: Identifiable {
    let id:Int
    let title:String
    let lead:String
    let scene:GuideScene
    let steps:[String]
    var note = ""

    static let all:[GuideStep] = [
        GuideStep(id:0,title:"IPA import qilish",lead:"Imzolash ilova faylidan boshlanadi.",scene:.importing,steps:[
            "Loyihalar bo‘limida yuqoridagi + tugmasini bosing.",
            ".ipa yoki .tipa faylni tanlang.",
            "Ilova «Ish maydoni»ga qo‘shiladi va sozlash oynasi ochiladi."]),
        GuideStep(id:1,title:"Sertifikat qo‘shish",lead:"Bir marta qo‘shasiz, keyin har safar ishlaydi.",scene:.certificate,steps:[
            "Sozlamalar → Sertifikat sahifasini oching.",
            ".p12 faylni tanlang va parolini yozing.",
            ".mobileprovision profilni tanlang.",
            "«Saqlash»ni bosing."],note:"Sertifikat va parol faqat shu iPhone’da saqlanadi."),
        GuideStep(id:2,title:"Imzolash va o‘rnatish",lead:"Loyihani oching, qolganini TezSign bajaradi.",scene:.signing,steps:[
            "Xohlasangiz, nomi va logosini o‘zgartiring.",
            "«Imzolash»ni bosing va tugashini kuting.",
            "«O‘rnatish»ni bosing va iPhone so‘roviga rozi bo‘ling."],
            note:"O‘rnatish oynasi ochilmasa, Ilovalar bo‘limida «O‘rnatish»ni bosing."),
        GuideStep(id:3,title:"Ikkinchi nusxa o‘rnatish",lead:"Telefonda bor ilovani yana bir marta o‘rnating. Eskisi joyida qoladi.",scene:.copy,steps:[
            "O‘sha ilovaning IPA faylini import qiling.",
            "Bundle ID oxiriga istalgan yozuv qo‘shing, masalan .2",
            "Adashmaslik uchun nomini ham o‘zgartiring.",
            "Imzolang va o‘rnating."],
            note:"Lotin harfi, raqam, nuqta va chiziqcha mumkin. Yangi Bundle ID profilingizga mos kelmasa, iOS o‘rnatishni rad qilishi mumkin.")
    ]
}

// MARK: - O‘rgatuvchi sahifalar

/// Birinchi kirishda ochiladi va hamjamiyat sahifasi bilan tugaydi.
/// Sozlamalardan ochilganda (`review`) faqat to‘rtta qadam ko‘rinadi.
struct Guide: View {
    var review = false
    var finish:() -> Void = {}
    @State private var page = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var last:Int { review ? GuideStep.all.count-1 : GuideStep.all.count }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                PageDots(count:last+1,current:page)
                Spacer()
                if !review && page < last { Button("O‘tkazib yuborish") { turn(to:last) } }
            }.frame(minHeight:44).padding(.horizontal,19)
            TabView(selection:$page) {
                ForEach(GuideStep.all) { step in GuidePage(step:step).tag(step.id) }
                if !review { CommunityCards().tag(last) }
            }.tabViewStyle(.page(indexDisplayMode:.never))
            HStack(spacing:12) {
                if page > 0 && page < GuideStep.all.count {
                    Button("Ortga") { turn(to:page-1) }.buttonStyle(WideButton(filled:false))
                }
                Button(page < last ? "Keyingi" : review ? "Tushunarli" : "TezSign’ni boshlash") {
                    if page < last { turn(to:page+1) } else if review { dismiss() } else { finish() }
                }.buttonStyle(WideButton())
            }.padding(.horizontal,19).padding(.vertical,12)
        }
        .background(Backdrop())
        .sensoryFeedback(.selection,trigger:page)
        .navigationTitle(review ? "Qo‘llanma" : "").navigationBarTitleDisplayMode(.inline)
        .withoutTabBar()
    }

    private func turn(to target:Int) {
        withAnimation(reduce ? nil : .snappy) { page = target }
    }
}

struct WideButton: ButtonStyle {
    var filled = true
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.headline).frame(maxWidth:.infinity,minHeight:50)
            .foregroundStyle(filled ? AnyShapeStyle(.white) : AnyShapeStyle(.tint))
            .background {
                RoundedRectangle(cornerRadius:16).fill(.tint).opacity(filled ? 1 : 0.16)
            }
            .contentShape(RoundedRectangle(cornerRadius:16))
            .opacity(configuration.isPressed ? 0.78 : 1)
    }
}

private struct PageDots: View {
    let count:Int
    let current:Int
    var body: some View {
        HStack(spacing:7) {
            ForEach(0..<count,id:\.self) { index in
                Capsule().fill(index == current ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.24)))
                    .frame(width:index == current ? 22 : 7,height:7)
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel("\(current+1)-sahifa, jami \(count)")
    }
}

private struct GuidePage: View {
    let step:GuideStep
    var body: some View {
        ScrollView {
            VStack(spacing:0) {
                GuidePicture(scene:step.scene).frame(minHeight:124).accessibilityHidden(true)
                Text(step.title).font(.title2.bold()).multilineTextAlignment(.center).padding(.top,16)
                    .accessibilityAddTraits(.isHeader)
                Text(step.lead).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top,6)
                VStack(alignment:.leading,spacing:13) {
                    ForEach(Array(step.steps.enumerated()),id:\.offset) { index,text in
                        HStack(alignment:.firstTextBaseline,spacing:12) {
                            Text(String(index+1)).font(.subheadline.bold().monospacedDigit()).foregroundStyle(.tint)
                                .frame(minWidth:27,minHeight:27).background { Circle().fill(.tint).opacity(0.2) }
                            Text(text).font(.callout).fixedSize(horizontal:false,vertical:true)
                        }.accessibilityElement(children:.combine)
                    }
                }.card([.topRightDust,.bottomRightDust]).padding(.top,18)
                if !step.note.isEmpty {
                    HStack(alignment:.firstTextBaseline,spacing:10) {
                        Image(systemName:"info.circle.fill").foregroundStyle(.tint).accessibilityHidden(true)
                        Text(step.note).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                        Spacer(minLength:0)
                    }.font(.footnote).padding(.horizontal,8).padding(.top,16)
                }
            }.padding(.horizontal,19).padding(.vertical,14)
        }.scrollBounceBehavior(.basedOnSize)
    }
}

private struct GuidePicture: View {
    let scene:GuideScene
    var body: some View {
        switch scene {
        case .importing:
            HStack(spacing:16) {
                file("FileIpa","Ilova.ipa")
                sign("arrow.right")
                VStack(spacing:13) { SampleIcon(side:72); caption("Ish maydoni") }.frame(width:100)
            }
        case .certificate:
            HStack(spacing:16) {
                file("FileKey",".p12 + parol")
                sign("plus")
                file("FileProfile",".mobileprovision")
            }
        case .signing:
            HStack(spacing:16) {
                chip("Imzolash","signature")
                sign("arrow.right")
                chip("O‘rnatish","arrow.down.circle")
            }
        case .copy:
            VStack(spacing:10) {
                app("Notes Pro",suffix:"")
                app("Notes Pro 2",suffix:".2")
            }
        }
    }

    private func caption(_ text:String) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
    }
    private func sign(_ symbol:String) -> some View {
        Image(systemName:symbol).font(.title2).foregroundStyle(.tint)
    }
    private func file(_ picture:String,_ label:String) -> some View {
        VStack(spacing:13) {
            Image(picture).resizable().frame(width:72,height:72)
            caption(label)
        }.frame(width:100)
    }
    private func chip(_ title:String,_ symbol:String) -> some View {
        Label(title,systemImage:symbol).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(.white).padding(.horizontal,16).frame(height:48).background(.tint,in:Capsule())
    }
    private func app(_ title:String,suffix:String) -> some View {
        HStack(spacing:14) {
            SampleIcon(side:44)
            VStack(alignment:.leading,spacing:3) {
                Text(title).font(.callout.weight(.semibold))
                HStack(spacing:1) {
                    Text("uz.tezstore.notes").font(.footnote).foregroundStyle(.secondary)
                    if !suffix.isEmpty {
                        Text(suffix).font(.footnote.bold()).foregroundStyle(.white).padding(.horizontal,4)
                            .background(.tint,in:RoundedRectangle(cornerRadius:5))
                    }
                }.lineLimit(1)
            }
            Spacer(minLength:0)
        }.padding(.horizontal,13).padding(.vertical,9).frame(maxWidth:280)
            .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:19))
    }
}

private struct SampleIcon: View {
    let side:CGFloat
    var body: some View {
        Image("SampleApp").resizable().frame(width:side,height:side).modifier(IconCap(side:side))
    }
}

// MARK: - Hamjamiyat

enum CommunityLinks {
    static let store = URL(string:"https://tezstore.uz")!
    /// Havola yozilmaguncha kartasi ko‘rinmaydi: ishlamaydigan tugma chiqmasin.
    static let group:URL? = nil
    static let channel:URL? = nil
    private static var hasTelegram:Bool { group != nil || channel != nil }
    static var summary:String { hasTelegram ? "Telegram va Tezstore" : "Tezstore" }
    static var lead:String { hasTelegram ? "Yangiliklar, savol-javob va sertifikatlar bir joyda" : "Sertifikat va foydali havolalar" }
}

struct CommunityCards: View {
    var body: some View {
        ScrollView {
            VStack(spacing:16) {
                VStack(spacing:6) {
                    Image(systemName:"sparkles").font(.title).foregroundStyle(.tint).frame(width:66,height:66)
                        .background { Circle().fill(.tint).opacity(0.16) }.padding(.bottom,6).accessibilityHidden(true)
                    Text("TezSign hamjamiyati").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text(CommunityLinks.lead).font(.callout).foregroundStyle(.secondary)
                }.multilineTextAlignment(.center)
                store
                if let group = CommunityLinks.group {
                    CommunityCard(url:group,symbol:"person.2.fill",over:"Hamjamiyat",title:"Telegram guruh",
                                  note:"Savolingiz bormi? Birga hal qilamiz.",action:"Guruhga qo‘shilish")
                }
                if let channel = CommunityLinks.channel {
                    CommunityCard(url:channel,symbol:"paperplane.fill",over:"Telegram",title:"Rasmiy kanal",
                                  note:"Yangi versiyalar va foydali maslahatlar.",action:"Kanalni ochish")
                }
            }.padding(.horizontal,19).padding(.vertical,14)
        }.scrollBounceBehavior(.basedOnSize)
    }

    private var store: some View {
        Link(destination:CommunityLinks.store) {
            VStack(alignment:.leading,spacing:11) {
                Text("Tezstore").font(.caption.weight(.semibold)).opacity(0.85)
                HStack(spacing:12) {
                    Image(systemName:"bag.fill").font(.title2).foregroundStyle(.tint).frame(width:45,height:45)
                        .background(.white,in:RoundedRectangle(cornerRadius:14))
                    VStack(alignment:.leading,spacing:2) {
                        Text("Sertifikat kerakmi?").font(.title3.bold())
                        Text("tezstore.uz").font(.footnote)
                    }
                }
                Text("O‘z sertifikatingiz bilan ilovalar barqarorroq ishlaydi. Tezstore’da mos variantni tanlang, P12 va profilni TezSign’ga qo‘shing.")
                    .font(.subheadline).fixedSize(horizontal:false,vertical:true)
                OpenLabel("Tezstore’ni ochish")
            }
            .foregroundStyle(.white).multilineTextAlignment(.leading).padding(17).frame(maxWidth:.infinity,alignment:.leading)
            .background {
                RoundedRectangle(cornerRadius:21).fill(.tint)
                    .overlay(LinearGradient(colors:[.white.opacity(0.16),.clear,.black.opacity(0.18)],startPoint:.top,endPoint:.bottom)
                        .clipShape(RoundedRectangle(cornerRadius:21)))
            }
        }.buttonStyle(SpringPress())
    }
}

/// Sozlamalardan ochiladigan sahifa.
struct CommunityPage: View {
    var body: some View {
        CommunityCards().background(Backdrop())
            .navigationTitle("Hamjamiyat").navigationBarTitleDisplayMode(.inline)
    }
}

private struct OpenLabel: View {
    let title:String
    init(_ title:String) { self.title = title }
    var body: some View {
        HStack(spacing:6) { Text(title); Image(systemName:"arrow.up.right").accessibilityHidden(true) }.font(.footnote.weight(.semibold))
    }
}

private struct CommunityCard: View {
    let url:URL
    let symbol:String
    let over:String
    let title:String
    let note:String
    let action:String
    var body: some View {
        Link(destination:url) {
            HStack(alignment:.top,spacing:14) {
                Image(systemName:symbol).font(.title3).foregroundStyle(.tint).frame(width:40,height:40)
                    .background { RoundedRectangle(cornerRadius:12).fill(.tint).opacity(0.18) }.accessibilityHidden(true)
                VStack(alignment:.leading,spacing:3) {
                    Text(over).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(title).font(.headline).foregroundStyle(.white)
                    Text(note).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    OpenLabel(action).foregroundStyle(.tint).padding(.top,3)
                }.multilineTextAlignment(.leading)
            }.card()
        }.buttonStyle(SpringPress())
    }
}
