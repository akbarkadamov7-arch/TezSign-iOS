import SwiftUI

/// TezSign logosi. Nomlar Assets ichidagi rasmlar bilan bir xil.
enum AppLogo: CaseIterable {
    case plain, winter

    /// iOS asosiy ikonkani nomsiz taniydi.
    var iconName:String? { self == .winter ? "AppIconWinter" : nil }
    var picture:String { self == .winter ? "LogoWinter" : "LogoPlain" }
    var title:String { self == .winter ? "Yangi yil" : "Oddiy" }
}

struct LogoPicture: View {
    let logo:AppLogo
    let side:CGFloat
    var body: some View {
        Image(logo.picture).resizable().frame(width:side,height:side)
            .clipShape(RoundedRectangle(cornerRadius:side*0.225,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:side*0.225,style:.continuous).stroke(.white.opacity(0.14)))
            .accessibilityHidden(true)
    }
}

/// iPhone bosh ekranidagi ikonkani tanlash.
struct LogoPicker: View {
    @State private var current = AppLogo.plain
    @State private var problem = ""
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Label("Ilova ikonkasi",systemImage:"app.badge").font(.headline)
            HStack(spacing:9) {
                ForEach(AppLogo.allCases,id:\.self) { logo in
                    Button { Task { await choose(logo) } } label: {
                        VStack(spacing:8) {
                            LogoPicture(logo:logo,side:72)
                            Text(logo.title).font(.caption.weight(.semibold))
                        }.frame(maxWidth:.infinity).padding(.vertical,12)
                            .background(current == logo ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.07)),in:RoundedRectangle(cornerRadius:15))
                            .foregroundStyle(.white)
                    }.buttonStyle(SpringPress()).accessibilityAddTraits(current == logo ? .isSelected : [])
                }
            }
            if !problem.isEmpty { Text(problem).font(.footnote).foregroundStyle(.orange) }
        }.card().sensoryFeedback(.selection,trigger:current)
        .onAppear { current = UIApplication.shared.alternateIconName == AppLogo.winter.iconName ? .winter : .plain }
    }

    private func choose(_ logo:AppLogo) async {
        guard logo != current else { return }
        do {
            try await UIApplication.shared.setAlternateIconName(logo.iconName)
            current = logo
            problem = ""
        } catch {
            problem = "Ikonka almashmadi: \(error.localizedDescription)"
        }
    }
}
