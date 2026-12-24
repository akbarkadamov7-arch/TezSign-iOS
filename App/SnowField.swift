import Foundation

/// Qor tushadigan shisha: pastki panel yoki tugma. `corner` yumaloq chetining radiusi.
struct Ledge {
    let id:String
    let x:Double
    let y:Double
    let width:Double
    let height:Double
    let corner:Double

    /// Chapdan `at` masofada shishaning usti tepadan qancha pastda turadi.
    func drop(_ at:Double) -> Double {
        let inset = min(at,width-at)
        guard inset < corner else { return 0 }
        let reach = corner-max(0,inset)
        return corner-max(0,corner*corner-reach*reach).squareRoot()
    }
}

/// Qor fizikasi: parchalar yog‘adi, shisha ustida uyum bo‘ladi, ortig‘i ikki chetidan to‘kiladi.
/// Namunadagi js/snowfield.js bilan bir xil: biri o‘zgarsa, ikkinchisi ham o‘zgaradi. O‘lchamlar pt’da.
struct SnowField {
    enum Rule {
        static let flakes = 32
        static let cell = 4.0
        static let deep = 14.0
        static let shoulder = 46.0
        static let lip = 5.0
        static let start = 0.3
        static let fillSeconds = 36.0
        static let creep = 9.0
        static let flakeMass = 26.0
        static let slideCells = 15
        static let slideRate = 2.1
        static let pour = 350.0
        static let gravity = 300.0
        static let maxGrains = 140
        static let stretch = 24.0
    }

    struct Flake {
        let crystal:Bool
        let start:Double
        let sway:Double
        let pace:Double
        let size:Double
        let opacity:Double
        var home:Double
        var x = 0.0
        var y = 0.0
        var placed = false
    }

    /// Bitta shisha ustidagi uyum. Juft qiymatlar: [chap chet, o‘ng chet].
    struct Pile {
        var ledge:Ledge
        var cell:Double
        let limit:[Double]
        var depth:[Double]
        var shown = 0.0
        var load = [0.0,0.0]
        var budget = [0.0,0.0]
        var gate = [40.0,150.0]
        var sliding = [false,false]

        func thickness(at:Double) -> Double {
            let spot = min(Double(depth.count-1),max(0,at/cell))
            let left = min(depth.count-2,Int(spot))
            return depth[left] + (depth[left+1]-depth[left])*(spot-Double(left))
        }

        /// Chegaradan ortgan qor chetga qarab bir katak suriladi, oxirgi katakdan esa to‘kilish navbatiga o‘tadi.
        mutating func creep(from index:Int,to next:Int,side:Int,share:Double) {
            let moved = max(0,depth[index]-limit[index])*share
            depth[index] -= moved
            if depth.indices.contains(next) { depth[next] += moved } else { load[side] += moved*cell }
        }
    }

    struct Grain {
        let ledge:Ledge
        let side:Int
        let size:Double
        var x:Double
        var y:Double
        var vx:Double
        var vy:Double
        var opacity = 1.0

        /// Zarra shisha ichidan o‘tmaydi: yumaloq yonidan sirpanib tushadi.
        mutating func keepOutside() {
            let below = y-ledge.y
            guard below >= 0, below <= ledge.height else { return }
            let bend = max(0,ledge.corner-min(below,ledge.height-below))
            let curve = ledge.corner-max(0,ledge.corner*ledge.corner-bend*bend).squareRoot()
            let inset = curve-size*0.5
            x = side == 1 ? max(x,ledge.x+ledge.width-inset) : min(x,ledge.x+inset)
        }
    }

    private(set) var flakes:[Flake] = []
    private(set) var piles:[String:Pile] = [:]
    private(set) var grains:[Grain] = []
    private var seed:Int

    init(seed:Int = 7) {
        self.seed = seed
        for index in 0..<Rule.flakes {
            let crystal = index % 5 == 0
            let home = roll()
            let start = roll()
            let sway = roll()*2*Double.pi
            let pace = 0.55+roll()*0.75
            let size = crystal ? 9+roll()*4 : 2+roll()*3
            let opacity = crystal ? 0.55 : 0.3+roll()*0.4
            flakes.append(Flake(crystal:crystal,start:start,sway:sway,pace:pace,size:size,opacity:opacity,home:home))
        }
    }

    private mutating func roll() -> Double {
        seed = seed*16807 % 2147483647
        return Double(seed)/2147483647
    }

    mutating func step(_ dt:Double,width:Double,height:Double,speed:Double,ledges:[Ledge]) {
        guard dt > 0, width > 0, height > 0 else { return }
        let flow = 0.5+speed*1.8
        for ledge in ledges { place(ledge) }
        moveFlakes(dt*(14+speed*70),width:width,height:height,ledges:ledges)
        for id in Array(piles.keys) {
            guard var pile = piles.removeValue(forKey:id) else { continue }
            let present = ledges.contains { $0.id == id }
            pile.shown = min(1,max(0,pile.shown+(present ? 4.0 : -6.0)*dt))
            if present { move(&pile,dt:dt,flow:flow) }
            piles[id] = pile
        }
        moveGrains(dt,height:height)
    }

    /// Uyum qalinligi: o‘rtada baland, chetga qarab yupqalashadi, usti notekis.
    private mutating func place(_ ledge:Ledge) {
        // Shisha bosilganda biroz kattalashishi mumkin: uyum u bilan cho‘ziladi, noldan boshlanmaydi.
        if var old = piles[ledge.id], abs(old.ledge.width-ledge.width) < Rule.stretch {
            old.ledge = ledge
            old.cell = ledge.width/Double(old.depth.count-1)
            piles[ledge.id] = old
            return
        }
        let count = max(2,Int((ledge.width/Rule.cell).rounded()))+1
        let cell = ledge.width/Double(count-1)
        let deep = Rule.deep*min(1,0.35+ledge.width/300)
        let shoulder = max(1,min(Rule.shoulder,ledge.width/2-Rule.lip))
        let wave = roll()*6
        let limit:[Double] = (0..<count).map { index in
            let spot = Double(index)
            let edge = Double(min(index,count-1-index))*cell-Rule.lip
            let near = min(1,max(0,edge/shoulder))
            let broad = sin(spot*0.19+wave)*0.15
            let narrow = sin(spot*0.53+wave*2)*0.1
            let fine = sin(spot*1.7+wave)*0.04
            let profile = near*near*(3-2*near)
            return deep*profile*(0.78+broad+narrow+fine)
        }
        piles[ledge.id] = Pile(ledge:ledge,cell:cell,limit:limit,depth:limit.map { $0*Rule.start })
    }

    private mutating func moveFlakes(_ travel:Double,width:Double,height:Double,ledges:[Ledge]) {
        for index in flakes.indices {
            var flake = flakes[index]
            if !flake.placed {
                flake.placed = true
                flake.y = flake.start*height
            }
            flake.y += travel*flake.pace
            flake.x = flake.home*width+sin(flake.y/46+flake.sway)*9
            if land(flake,on:ledges) || flake.y >= height+15 {
                flake.y = -15
                flake.home = roll()
            }
            flakes[index] = flake
        }
    }

    /// Parcha uyumga tegsa, unga qo‘shiladi va `true` qaytadi.
    private mutating func land(_ flake:Flake,on ledges:[Ledge]) -> Bool {
        for ledge in ledges {
            let at = flake.x-ledge.x
            guard at > Rule.lip, at < ledge.width-Rule.lip,
                  flake.y > ledge.y-Rule.deep*2, flake.y < ledge.y+ledge.height,
                  let pile = piles[ledge.id],
                  flake.y >= ledge.y+ledge.drop(at)-pile.thickness(at:at) else { continue }
            let first = Int((at/pile.cell).rounded())-2
            for (offset,share) in [0.1,0.22,0.36,0.22,0.1].enumerated() where pile.depth.indices.contains(first+offset) {
                piles[ledge.id]?.depth[first+offset] += Rule.flakeMass*share/pile.cell
            }
            return true
        }
        return false
    }

    private mutating func move(_ pile:inout Pile,dt:Double,flow:Double) {
        let last = pile.depth.count-1
        let half = pile.depth.count/2
        let share = min(1,Rule.creep*dt)
        let fall = Rule.deep/Rule.fillSeconds*flow*dt
        for index in 0...last { pile.depth[index] += fall*(0.5+roll()) }
        for index in 0..<half { pile.creep(from:index,to:index-1,side:0,share:share) }
        for index in stride(from:last,through:half,by:-1) { pile.creep(from:index,to:index+1,side:1,share:share) }
        slide(&pile,side:0,dt:dt)
        slide(&pile,side:1,dt:dt)
    }

    /// Chetga yig‘ilgan qor yetarli bo‘lsa, yelkadagi uyum bilan birga to‘kiladi. Oraliqda ora-sira bitta zarra tushadi.
    private mutating func slide(_ pile:inout Pile,side:Int,dt:Double) {
        if !pile.sliding[side] && pile.load[side] < pile.gate[side] {
            if pile.load[side] > 8, roll() < 0.5*dt {
                let mass = shed(pile.ledge,side:side)
                pile.load[side] -= mass
            }
            return
        }
        pile.sliding[side] = true
        let cells = min(Rule.slideCells,pile.depth.count/2)
        for step in 0..<cells {
            let index = side == 1 ? pile.depth.count-1-step : step
            let lost = pile.depth[index]*min(1,Rule.slideRate*dt)*(1-Double(step)/Double(cells))
            pile.depth[index] -= lost
            pile.load[side] += lost*pile.cell
        }
        pile.budget[side] += Rule.pour*dt
        while pile.budget[side] > 0 && pile.load[side] > 0 {
            let mass = shed(pile.ledge,side:side)
            pile.budget[side] -= mass
            pile.load[side] -= mass
        }
        guard pile.load[side] <= 0 else { return }
        pile.load[side] = 0
        pile.budget[side] = 0
        pile.sliding[side] = false
        pile.gate[side] = 260+roll()*240
    }

    /// Bitta bo‘lak va uning yonidagi mayda zarra. Uyumdan ketgan qor miqdorini qaytaradi.
    private mutating func shed(_ ledge:Ledge,side:Int) -> Double {
        let chance = roll()
        let size = 1.1+chance*chance*3
        launch(ledge,side:side,size:size)
        launch(ledge,side:side,size:0.5+roll()*0.5)
        return 3.5*size*size
    }

    private mutating func launch(_ ledge:Ledge,side:Int,size:Double) {
        guard grains.count < Rule.maxGrains else { return }
        let at = Rule.lip+roll()*9
        let x = side == 1 ? ledge.x+ledge.width-at : ledge.x+at
        let y = ledge.y+ledge.drop(at)-size-roll()*3
        let push = 6+roll()*22
        grains.append(Grain(ledge:ledge,side:side,size:size,x:x,y:y,vx:side == 1 ? push : -push,vy:roll()*12))
    }

    private mutating func moveGrains(_ dt:Double,height:Double) {
        for index in grains.indices {
            var grain = grains[index]
            let drag = 5/grain.size
            grain.vy += (Rule.gravity-grain.vy*drag)*dt
            grain.vx -= grain.vx*min(1,1.2*dt)
            grain.x += grain.vx*dt
            grain.y += grain.vy*dt
            grain.keepOutside()
            grain.opacity = min(1,max(0,(height-grain.y)/24))
            grains[index] = grain
        }
        grains.removeAll { $0.y >= height }
    }
}
