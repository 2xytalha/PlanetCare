import Foundation
@main struct CoreTests {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let first = Date(timeIntervalSince1970: 1_800_000_000)
        func day(_ d: Int) -> Date { calendar.date(byAdding: .day, value: d, to: first)! }
        var p = Plant(name: "Test")
        p.water(on: day(0), calendar: calendar)
        precondition(p.isDue(on: day(7), calendar: calendar) && !p.isDue(on: day(6), calendar: calendar))
        p.postpone(days: 4, moist: true, on: day(7), calendar: calendar)
        precondition(!p.isDue(on: day(10), calendar: calendar) && p.isDue(on: day(11), calendar: calendar))
        p.water(on: day(11), calendar: calendar)
        precondition(p.interval == 9 && p.observedIntervals == [11] && !p.pendingMoisture)
        p.postpone(days: 1, moist: false, on: day(20), calendar: calendar)
        p.water(on: day(21), calendar: calendar)
        precondition(p.interval == 9 && p.observedIntervals == [11])
        p.changeSchedule(interval: 5, adaptive: false, calendar: calendar)
        p.postpone(days: 4, moist: true, on: day(26), calendar: calendar)
        p.water(on: day(30), calendar: calendar)
        precondition(p.interval == 5 && p.observedIntervals.isEmpty)
        precondition(p.isDue(on: day(35), calendar: calendar))
        p.events.append(CareEvent(date: day(31), kind: .repotting))
        p.events.append(CareEvent(date: day(32), kind: .cleaning))
        p.events.append(CareEvent(date: day(33), kind: .rotating))
        precondition(Set(Species.all.map(\.id)).count == Species.all.count && Species.all.count == 18)
        let decoded = try JSONDecoder().decode(Plant.self, from: JSONEncoder().encode(p))
        precondition(decoded == p)
        print("PASS: due dates, moisture delay, bounded adaptation, ordinary postponement, manual schedule, JSON round trip")
    }
}
