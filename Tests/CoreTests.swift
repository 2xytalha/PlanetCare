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
        precondition(Set(Species.all.map(\.id)).count == Species.all.count && Species.all.count == 68)
        let old = try JSONDecoder().decode(Plant.self, from: JSONEncoder().encode(p))
        precondition(old.carePlans == nil && old.seasonalMode == nil)
        p.carePlans = [CarePlan(kind: .fertilizing, interval: 30, next: day(35))]
        precondition(p.carePlans![0].isDue(on: day(35), calendar: calendar))
        p.deferCare(.fertilizing, days: 7, on: day(35), calendar: calendar)
        precondition(p.carePlans![0].isDue(on: day(42), calendar: calendar) && !p.carePlans![0].isDue(on: day(41), calendar: calendar))
        p.recordCare(.fertilizing, on: day(42), calendar: calendar)
        precondition(p.carePlans![0].isDue(on: day(72), calendar: calendar) && !p.carePlans![0].isDue(on: day(71), calendar: calendar))
        let winter = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1))!
        p.seasonalMode = "north"
        precondition(p.effectiveInterval(on: winter, calendar: calendar) == 7)
        p.seasonalMode = "south"
        precondition(p.effectiveInterval(on: winter, calendar: calendar) == 5)
        p.recordCare(.measurement, on: day(43), note: "24.5", calendar: calendar)
        let decoded = try JSONDecoder().decode(Plant.self, from: JSONEncoder().encode(p))
        precondition(decoded == p)
        print("PASS: due dates, moisture delay, bounded adaptation, ordinary postponement, manual schedule, JSON round trip")
    }
}
