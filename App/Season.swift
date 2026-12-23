import Foundation

/// Qishki bezak 1-dekabrdan 10-yanvargacha ko‘rinadi, keyin o‘zi yashirinadi.
enum Season {
    static func isWinter(_ date:Date,in zone:TimeZone = .current) -> Bool {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = zone
        let day = calendar.dateComponents([.month,.day],from:date)
        guard let month = day.month, let number = day.day else { return false }
        return month == 12 || (month == 1 && number <= 10)
    }
}
