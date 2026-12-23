import Foundation

@main struct SeasonChecks {
    static func main() {
        let zone = TimeZone(identifier:"Asia/Tashkent")!
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = zone
        func winter(_ year:Int,_ month:Int,_ day:Int,_ hour:Int = 12) -> Bool {
            let date = calendar.date(from:DateComponents(year:year,month:month,day:day,hour:hour))!
            return Season.isWinter(date,in:zone)
        }
        precondition(!winter(2026,11,30,23))
        precondition(winter(2026,12,1,0))
        precondition(winter(2026,12,31))
        precondition(winter(2027,1,1,0))
        precondition(winter(2027,1,10,23))
        precondition(!winter(2027,1,11,0))
        precondition(!winter(2027,7,10))
        print("TezSign season checks passed")
    }
}
