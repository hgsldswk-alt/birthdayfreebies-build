import Foundation

struct FriendBirthday: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var month: Int
    var day: Int

    func next(from today: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: today)
        if calendar.component(.month, from: start) == month && calendar.component(.day, from: start) == day {
            return start
        }
        return calendar.nextDate(after: start, matching: DateComponents(month: month, day: day),
                                 matchingPolicy: .nextTime) ?? start
    }

    func daysUntil(from today: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: next(from: today, calendar: calendar)).day ?? 0
    }

    var dayBefore: (month: Int, day: Int) {
        if month == 3 && day == 1 { return (2, 28) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let date = calendar.date(from: DateComponents(year: 2024, month: month, day: day)),
              let before = calendar.date(byAdding: .day, value: -1, to: date) else { return (month, day) }
        return (calendar.component(.month, from: before), calendar.component(.day, from: before))
    }
}

enum FriendBook {
    static let key = "friends.v1"

    static func load(_ defaults: UserDefaults = .standard) -> [FriendBirthday] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([FriendBirthday].self, from: data)) ?? []
    }

    static func save(_ friends: [FriendBirthday], _ defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(friends), forKey: key)
    }

    static func sorted(_ friends: [FriendBirthday], from today: Date, calendar: Calendar = .current) -> [FriendBirthday] {
        friends.sorted {
            let a = $0.daysUntil(from: today, calendar: calendar), b = $1.daysUntil(from: today, calendar: calendar)
            return a == b ? $0.name.localizedCompare($1.name) == .orderedAscending : a < b
        }
    }
}

enum OfferMaps {
    static func url(_ merchant: OfferValue) -> URL? {
        let query = [merchant.name, merchant.location].map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: " ")
        guard !query.isEmpty else { return nil }
        var parts = URLComponents(string: "maps://")
        parts?.queryItems = [URLQueryItem(name: "q", value: query)]
        return parts?.url
    }
}
