import Combine
import SwiftUI

/// Yog‘ayotgan qor, shisha ustidagi uyum va to‘kilayotgan zarralar.
struct Snowfall: View {
    let ground:SnowGround
    @Environment(\.winter) private var winter
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @AppStorage("snow24") private var enabled = true
    @AppStorage("snowSpeed24") private var speed = 0.28
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    var body: some View {
        ZStack {
            if winter && enabled && !reduce {
                // Quvvat tejalayotganda qor yo‘qolmaydi, faqat sekundiga kamroq kadr chiziladi.
                TimelineView(.animation(minimumInterval:lowPower ? 1.0/20 : 1.0/30,paused:phase != .active)) { timeline in
                    Canvas { context,size in
                        ground.advance(to:timeline.date,size:size,speed:speed)
                        drawFlakes(context,height:Double(size.height))
                        for pile in ground.field.piles.values where pile.shown > 0 { drawPile(pile,context) }
                        drawGrains(context)
                    }
                }
            }
        }
        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange).receive(on:RunLoop.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func circle(_ x:Double,_ y:Double,_ radius:Double) -> CGRect {
        CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2)
    }

    private func drawFlakes(_ context:GraphicsContext,height:Double) {
        var crystal = context.resolve(Image(systemName:"snowflake"))
        crystal.shading = .color(.white)
        for flake in ground.field.flakes {
            // Ekran chetida birdan kesilmasin.
            let edge = min(1,max(0,min(flake.y,height-flake.y)/44))
            let rect = circle(flake.x,flake.y,flake.size/2)
            var layer = context
            layer.opacity = flake.opacity*edge
            if flake.crystal { layer.draw(crystal,in:rect) }
            else { layer.fill(Path(ellipseIn:rect),with:.color(.white)) }
        }
    }

    private func drawGrains(_ context:GraphicsContext) {
        for grain in ground.field.grains {
            var layer = context
            layer.opacity = grain.opacity
            let color = grain.size > 1 ? Color(red:0.945,green:0.965,blue:1) : Color(red:0.86,green:0.9,blue:0.97)
            layer.fill(Path(ellipseIn:circle(grain.x,grain.y,grain.size)),with:.color(color))
        }
    }

    private struct Rim {
        let x:Double
        let top:Double
        let base:Double
        let thick:Double
    }

    private static let shade = Gradient(stops:[
        .init(color:.white,location:0),
        .init(color:Color(red:0.933,green:0.957,blue:1),location:0.5),
        .init(color:Color(red:0.765,green:0.827,blue:0.945),location:0.8),
        .init(color:Color(red:0.557,green:0.659,blue:0.863),location:1)
    ])

    /// Bir xil joyda doim bir xil chiqadigan tasodif: uyum har kadrda titramaydi.
    private func grit(_ index:Int,_ salt:Double) -> Double {
        let value = sin(Double(index)*12.9898+salt*78.233)*43758.5453
        return value-value.rounded(.down)
    }

    /// Tashqi chiziq va shisha labidan osilgan notekis chet. Eng chetda ikkalasi bir nuqtaga yig‘iladi.
    private func outline(_ pile:SnowField.Pile) -> [Rim] {
        let last = pile.depth.count-1
        return pile.depth.indices.map { index in
            let at = Double(index)*pile.cell
            let rim = pile.ledge.y+pile.ledge.drop(at)
            let thick = index == 0 || index == last ? 0 : pile.depth[index]
            let rough = min(1,thick*0.12)*grit(index,1)
            let sag = min(1.4,thick)+min(3.4,thick*0.32)*grit(index/2,2)
            return Rim(x:pile.ledge.x+at,top:rim-thick-rough,base:rim+sag,thick:thick)
        }
    }

    private func trace(_ path:inout Path,_ points:[CGPoint]) {
        for (from,to) in zip(points,points.dropFirst()) {
            path.addQuadCurve(to:CGPoint(x:(from.x+to.x)/2,y:(from.y+to.y)/2),control:from)
        }
        if let end = points.last { path.addLine(to:end) }
    }

    private func drawPile(_ pile:SnowField.Pile,_ context:GraphicsContext) {
        let edges = outline(pile)
        let top = edges.map { CGPoint(x:$0.x,y:$0.top) }
        let base = edges.reversed().map { CGPoint(x:$0.x,y:$0.base) }
        guard let start = top.first, let turn = base.first else { return }
        var shape = Path()
        shape.move(to:start)
        trace(&shape,top)
        shape.addLine(to:turn)
        trace(&shape,base)
        shape.closeSubpath()
        var layer = context
        layer.opacity = pile.shown
        let high = CGPoint(x:0,y:pile.ledge.y-SnowField.Rule.deep)
        let low = CGPoint(x:0,y:pile.ledge.y+5)
        layer.fill(shape,with:.linearGradient(Self.shade,startPoint:high,endPoint:low))
        drawGrit(edges,cell:pile.cell,layer)
    }

    /// Donador ko‘rinish: uyum ichida ko‘kish soya, ustida yakka zarralar.
    private func drawGrit(_ edges:[Rim],cell:Double,_ context:GraphicsContext) {
        var dark = Path()
        var light = Path()
        for (index,edge) in edges.enumerated() where edge.thick >= 1.5 {
            for salt in [3.0,4.0] {
                let x = edge.x+grit(index,salt)*cell
                let y = edge.top+1.5+edge.thick*0.95*grit(index,salt+2)
                dark.addEllipse(in:circle(x,y,0.35+grit(index,salt+4)*0.55))
            }
            guard grit(index,9) > 0.55 else { continue }
            let x = edge.x+grit(index,10)*cell
            let y = edge.top-1.6*grit(index,11)
            light.addEllipse(in:circle(x,y,0.4+grit(index,12)*0.7))
        }
        context.fill(dark,with:.color(Color(red:0.41,green:0.525,blue:0.784).opacity(0.34)))
        context.fill(light,with:.color(.white))
    }
}
