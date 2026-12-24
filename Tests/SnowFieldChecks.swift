import Foundation

@main struct SnowFieldChecks {
    static let bar = Ledge(id:"tabs",x:21,y:873,width:398,height:62,corner:31)
    static let round = Ledge(id:"options",x:20,y:874,width:56,height:56,corner:28)
    static let frame = 1.0/30

    static func run(_ field:inout SnowField,_ seconds:Double,_ ledges:[Ledge],watch:(SnowField) -> Void = { _ in }) {
        for _ in 0..<Int(seconds/frame) {
            field.step(frame,width:440,height:956,speed:0.28,ledges:ledges)
            watch(field)
        }
    }

    static func mass(_ field:SnowField,_ id:String) -> Double {
        guard let pile = field.piles[id] else { return 0 }
        return pile.depth.reduce(0,+)*pile.cell
    }

    static func pileGrowsAndStops() {
        var field = SnowField()
        run(&field,1,[bar])
        let early = mass(field,"tabs")
        run(&field,60,[bar])
        let full = mass(field,"tabs")
        precondition(full > early*2)
        run(&field,600,[bar])
        precondition(mass(field,"tabs") < full*1.4)
        let depth = field.piles["tabs"]!.depth
        precondition(depth.max()! < SnowField.Rule.deep*1.7 && depth.min()! >= 0)
    }

    static func bothSidesPourWithPauses() {
        var field = SnowField()
        var busy = [0,0]
        var calm = 0
        var frames = 0
        run(&field,90,[bar]) { now in
            let sliding = now.piles["tabs"]!.sliding
            for side in 0...1 where sliding[side] { busy[side] += 1 }
            if !sliding[0] && !sliding[1] { calm += 1 }
            frames += 1
        }
        precondition(busy[0] > 60 && busy[1] > 60)
        precondition(Double(calm) > Double(frames)*0.4 && Double(calm) < Double(frames)*0.9)
    }

    static func labelsStayClear() {
        var field = SnowField()
        run(&field,5,[bar])
        run(&field,120,[bar]) { now in
            for grain in now.grains where grain.y >= bar.y+20 && grain.y <= bar.y+bar.height {
                let inside = grain.side == 1 ? bar.x+bar.width-grain.x : grain.x-bar.x
                precondition(inside < 8)
            }
            for flake in now.flakes where flake.x > bar.x+6 && flake.x < bar.x+bar.width-6 {
                let surface = bar.y+bar.drop(flake.x-bar.x)
                precondition(flake.y <= surface+1 || flake.y >= bar.y+bar.height)
            }
        }
    }

    static func hiddenGlassKeepsItsSnow() {
        var field = SnowField()
        run(&field,40,[bar])
        let before = mass(field,"tabs")
        run(&field,1,[round])
        precondition(field.piles["tabs"]!.shown == 0)
        run(&field,1,[bar])
        precondition(field.piles["tabs"]!.shown == 1)
        precondition(abs(mass(field,"tabs")-before) < before*0.2)
    }

    static func pressedGlassKeepsItsSnow() {
        var field = SnowField()
        run(&field,40,[bar])
        let before = mass(field,"tabs")
        let pressed = Ledge(id:"tabs",x:15,y:871,width:410,height:66,corner:33)
        run(&field,0.2,[pressed])
        precondition(mass(field,"tabs") > before*0.8)
        precondition(abs(field.piles["tabs"]!.cell*Double(field.piles["tabs"]!.depth.count-1)-410) < 0.01)
    }

    static func oddSizesAreSafe() {
        var field = SnowField()
        let tiny = Ledge(id:"tiny",x:200,y:400,width:12,height:12,corner:6)
        let flat = Ledge(id:"flat",x:0,y:873,width:440,height:83,corner:0)
        field.step(frame,width:0,height:0,speed:1,ledges:[bar])
        for step in 0..<4000 {
            field.step(step % 50 == 0 ? 0.06 : frame,width:440,height:956,speed:1,ledges:[bar,round,tiny,flat])
        }
        precondition(field.piles.values.allSatisfy { pile in pile.depth.allSatisfy { $0.isFinite } })
        precondition(field.grains.allSatisfy { $0.x.isFinite && $0.y.isFinite })
        precondition(field.grains.count <= SnowField.Rule.maxGrains)
    }

    static func main() {
        pileGrowsAndStops()
        bothSidesPourWithPauses()
        labelsStayClear()
        hiddenGlassKeepsItsSnow()
        pressedGlassKeepsItsSnow()
        oddSizesAreSafe()
        print("TezSign snow checks passed")
    }
}
