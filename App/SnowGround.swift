import SwiftUI
import UIKit

/// Qor tushadigan shishalar va qorning hozirgi holati. Chizuvchi har kadrda o‘zi o‘qiydi, sahifalar qayta chizilmaydi.
@MainActor final class SnowGround {
    private(set) var field = SnowField()
    private var buttons:[String:Ledge] = [:]
    /// Pastki panelni yashirgan ochiq sahifalar.
    private var pagesWithoutBar:Set<UUID> = []
    private let bar = TabBarFinder()
    private var last:Date?
    private static let longestStep = 0.06

    func setButton(_ id:String,_ frame:CGRect?) {
        guard let frame, frame.width > 24, frame.height > 24 else { buttons[id] = nil; return }
        buttons[id] = Ledge(id:id,x:Double(frame.minX),y:Double(frame.minY),width:Double(frame.width),height:Double(frame.height),
                            corner:Double(min(frame.width,frame.height)/2))
    }

    func setBarHidden(_ page:UUID,_ hidden:Bool) {
        if hidden { pagesWithoutBar.insert(page) } else { pagesWithoutBar.remove(page) }
    }

    func advance(to now:Date,size:CGSize,speed:Double) {
        let step = min(max(now.timeIntervalSince(last ?? now),0),Self.longestStep)
        last = now
        var ledges = Array(buttons.values)
        if pagesWithoutBar.isEmpty, let tabs = bar.ledge(at:now) { ledges.append(tabs) }
        field.step(step,width:Double(size.width),height:Double(size.height),speed:speed,ledges:ledges)
    }
}

/// Tizimning pastki paneli qayerda turganini topadi. iOS 26 da u suzuvchi shisha, undan oldin ekranning butun eni.
@MainActor private final class TabBarFinder {
    private weak var bar:UITabBar?
    private weak var glass:UIView?
    private var foundGlass = false
    private var nextSearch = Date.distantPast
    private static let pause = 0.5
    /// Shisha topilmasa ishlatiladigan o‘rin: iPhone’da o‘lchangan chekinish va balandlik.
    private static let usualInset:CGFloat = 23
    private static let usualHeight:CGFloat = 63

    func ledge(at now:Date) -> Ledge? {
        if now >= nextSearch, bar?.window == nil || glass?.window == nil { search(now) }
        guard let bar, let window = bar.window, Self.isShown(bar) else { return nil }
        guard #available(iOS 26.0, *) else {
            return Self.ledge(bar.convert(bar.bounds,to:nil),corner:0,in:window)
        }
        if let glass, glass.window != nil {
            guard Self.isShown(glass) else { return nil }
            let frame = glass.convert(glass.bounds,to:nil)
            return Self.ledge(frame,corner:frame.height/2,in:window)
        }
        guard !foundGlass else { return nil }
        let area = window.bounds
        let usual = CGRect(x:Self.usualInset,y:area.height-Self.usualInset-Self.usualHeight,
                           width:area.width-Self.usualInset*2,height:Self.usualHeight)
        return Self.ledge(usual,corner:Self.usualHeight/2,in:window)
    }

    private static func ledge(_ frame:CGRect,corner:CGFloat,in window:UIWindow) -> Ledge? {
        guard frame.width > 100, frame.minY > 0, frame.minY < window.bounds.height-20 else { return nil }
        return Ledge(id:"tabs",x:Double(frame.minX),y:Double(frame.minY),width:Double(frame.width),height:Double(frame.height),corner:Double(corner))
    }

    private func search(_ now:Date) {
        nextSearch = now.addingTimeInterval(Self.pause)
        if bar?.window == nil {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap { $0.windows }
            bar = windows.compactMap { Self.tabBar(in:$0) }.first
        }
        guard let bar, let window = bar.window else { return }
        glass = Self.widestFloating(in:bar,screen:window.bounds.width)
        if glass != nil { foundGlass = true }
    }

    private static func tabBar(in view:UIView) -> UITabBar? {
        if let bar = view as? UITabBar { return bar }
        for child in view.subviews {
            if let bar = tabBar(in:child) { return bar }
        }
        return nil
    }

    /// Ekran chetiga tegmaydigan eng keng qatlam: suzuvchi shishaning o‘zi.
    private static func widestFloating(in view:UIView,screen:CGFloat) -> UIView? {
        let size = view.bounds.size
        let floats = size.width >= screen*0.5 && size.width <= screen-16 && size.height >= 44 && size.height <= 90
        if floats { return view }
        return view.subviews.compactMap { widestFloating(in:$0,screen:screen) }.max { $0.bounds.width < $1.bounds.width }
    }

    private static func isShown(_ view:UIView) -> Bool {
        var layer:UIView? = view
        while let current = layer {
            if current.isHidden || current.alpha < 0.05 { return false }
            layer = current.superview
        }
        return true
    }
}

private struct SnowGroundKey: EnvironmentKey { static let defaultValue:SnowGround? = nil }

extension EnvironmentValues {
    var snowGround:SnowGround? {
        get { self[SnowGroundKey.self] }
        set { self[SnowGroundKey.self] = newValue }
    }
}

private struct SnowLedge: ViewModifier {
    let id:String
    @Environment(\.snowGround) private var ground
    @State private var frame:CGRect?
    @State private var visible = false
    func body(content:Content) -> some View {
        content
            .onGeometryChange(for:CGRect.self) { proxy in proxy.frame(in:.global) } action: { value in
                frame = value
                if visible { ground?.setButton(id,value) }
            }
            .onAppear {
                visible = true
                ground?.setButton(id,frame)
            }
            .onDisappear {
                visible = false
                ground?.setButton(id,nil)
            }
    }
}

private struct BarAway: ViewModifier {
    @Environment(\.snowGround) private var ground
    @State private var page = UUID()
    func body(content:Content) -> some View {
        content.toolbar(.hidden,for:.tabBar)
            .onAppear { ground?.setBarHidden(page,true) }
            .onDisappear { ground?.setBarHidden(page,false) }
    }
}

extension View {
    /// Shu shisha tugma ustida qor to‘planadi.
    func snowLedge(_ id:String) -> some View { modifier(SnowLedge(id:id)) }

    /// Pastki panel va uning ustidagi qor shu sahifada ko‘rinmaydi.
    func withoutTabBar() -> some View { modifier(BarAway()) }
}
