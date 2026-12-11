import Foundation

enum CareKind: String, Codable, CaseIterable, Identifiable {
    case watering, fertilizing, pruning, moisture, photo, repotting, cleaning, rotating
    var id: String { rawValue }
    var symbol: String {
        switch self { case .watering: "drop.fill"; case .fertilizing: "leaf.fill"; case .pruning: "scissors"; case .moisture: "humidity"; case .photo: "camera"; case .repotting: "arrow.triangle.2.circlepath"; case .cleaning: "sparkles"; case .rotating: "arrow.clockwise" }
    }
    var title: String {
        switch self { case .watering: L("Watered", "Sulandı"); case .fertilizing: L("Fertilized", "Gübrelendi"); case .pruning: L("Pruned", "Budandı"); case .moisture: L("Soil still moist", "Toprak hâlâ nemli"); case .photo: L("Photo added", "Fotoğraf eklendi"); case .repotting: L("Repotted", "Saksı değişti"); case .cleaning: L("Leaves cleaned", "Yapraklar temizlendi"); case .rotating: L("Rotated", "Döndürüldü") }
    }
}
struct CareEvent: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var kind: CareKind
    var note: String = ""
    var photo: String? = nil
}
struct Plant: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var species: String = ""
    var room: String = ""
    var pot: String = ""
    var notes: String = ""
    var photo: String? = nil
    var interval: Int = 7
    var adaptive = true
    var createdAt = Date()
    var lastWatered: Date? = nil
    var nextCheck = Date()
    var events: [CareEvent] = []
    var observedIntervals: [Int] = []
    var pendingMoisture = false
    var explanation = ""

    mutating func water(on date: Date = Date(), calendar: Calendar = .current) {
        // Only learn from real watering intervals with an explicit moist-soil observation.
        // A skipped notification alone is not evidence of moisture.
        if adaptive, pendingMoisture, let previous = lastWatered {
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: previous), to: calendar.startOfDay(for: date)).day ?? 0
            if (1...90).contains(days) {
                observedIntervals.append(days)
                observedIntervals = Array(observedIntervals.suffix(5))
                let average = Double(observedIntervals.reduce(0,+)) / Double(observedIntervals.count)
                let old = interval
                // Gradual change, never more than two days per observation.
                let target = Int(average.rounded())
                interval = min(90, max(1, min(old + 2, max(old - 2, target))))
                explanation = old == interval ? "observedStable" : "observedAdjusted"
            }
        }
        lastWatered = date
        nextCheck = calendar.date(byAdding: .day, value: max(1, interval), to: calendar.startOfDay(for: date)) ?? date
        pendingMoisture = false
        events.append(CareEvent(date: date, kind: .watering))
    }
    mutating func postpone(days: Int, moist: Bool, on date: Date = Date(), calendar: Calendar = .current) {
        nextCheck = calendar.date(byAdding: .day, value: max(1, days), to: calendar.startOfDay(for: date)) ?? date
        if moist {
            pendingMoisture = true
            events.append(CareEvent(date: date, kind: .moisture, note: String(days)))
        }
    }
    mutating func changeSchedule(interval newInterval: Int, adaptive newAdaptive: Bool, calendar: Calendar = .current) {
        let newInterval = max(1, min(90, newInterval))
        if interval != newInterval || adaptive != newAdaptive {
            interval = newInterval; adaptive = newAdaptive
            pendingMoisture = false; observedIntervals = []; explanation = ""
            if let lastWatered { nextCheck = calendar.date(byAdding: .day, value: interval, to: calendar.startOfDay(for: lastWatered)) ?? lastWatered }
        }
    }
    func isDue(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: nextCheck) <= calendar.startOfDay(for: date)
    }
}
struct Species: Identifiable {
    let id: String
    let en: String
    let tr: String
    let scientific: String
    let lightEN: String
    let lightTR: String
    let checkDays: Int
    var name: String { L(en, tr) }
    var light: String { L(lightEN, lightTR) }
    static let all: [Species] = [
        .init(id: "monstera", en: "Monstera", tr: "Deve tabanı", scientific: "Monstera deliciosa", lightEN: "Bright, indirect light", lightTR: "Parlak, dolaylı ışık", checkDays: 7),
        .init(id: "snake", en: "Snake plant", tr: "Paşa kılıcı", scientific: "Dracaena trifasciata", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 14),
        .init(id: "pothos", en: "Pothos", tr: "Salon sarmaşığı", scientific: "Epipremnum aureum", lightEN: "Bright, indirect light", lightTR: "Parlak, dolaylı ışık", checkDays: 7),
        .init(id: "orchid", en: "Moth orchid", tr: "Orkide", scientific: "Phalaenopsis spp.", lightEN: "Bright, filtered light", lightTR: "Parlak, filtrelenmiş ışık", checkDays: 7),
        .init(id: "spider", en: "Spider plant", tr: "Kurdele çiçeği", scientific: "Chlorophytum comosum", lightEN: "Bright, indirect light", lightTR: "Parlak, dolaylı ışık", checkDays: 7),
        .init(id: "jade", en: "Jade plant", tr: "Para çiçeği", scientific: "Crassula ovata", lightEN: "Bright light", lightTR: "Aydınlık ortam", checkDays: 14),
        .init(id: "zz", en: "ZZ plant", tr: "Zamia", scientific: "Zamioculcas zamiifolia", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 14),
        .init(id: "peace", en: "Peace lily", tr: "Barış çiçeği", scientific: "Spathiphyllum spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 4),
        .init(id: "rubber", en: "Rubber plant", tr: "Kauçuk", scientific: "Ficus elastica", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "fiddle", en: "Fiddle-leaf fig", tr: "Keman yapraklı incir", scientific: "Ficus lyrata", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "palm", en: "Parlor palm", tr: "Dağ palmiyesi", scientific: "Chamaedorea elegans", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "peperomia", en: "Peperomia", tr: "Peperomya", scientific: "Peperomia spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "aglaonema", en: "Chinese evergreen", tr: "Aglaonema", scientific: "Aglaonema spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "syngonium", en: "Arrowhead plant", tr: "Süngonyum", scientific: "Syngonium spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "hoya", en: "Wax plant", tr: "Mum çiçeği", scientific: "Hoya spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 10),
        .init(id: "schefflera", en: "Umbrella plant", tr: "Şeflera", scientific: "Schefflera spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "kalanchoe", en: "Kalanchoe", tr: "Kalanşo", scientific: "Kalanchoe spp.", lightEN: "Bright light", lightTR: "Aydınlık ortam", checkDays: 10),
        .init(id: "castiron", en: "Cast iron plant", tr: "Aspidistra", scientific: "Aspidistra spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 10)
    ]
}
func L(_ en: String, _ tr: String) -> String {
    (Locale.preferredLanguages.first ?? "en").hasPrefix("tr") ? tr : en
}
