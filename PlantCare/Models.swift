import Foundation

enum CareKind: String, Codable, CaseIterable, Identifiable {
    case watering, fertilizing, pruning, moisture, photo, repotting, cleaning, rotating, measurement, custom
    var id: String { rawValue }
    var symbol: String {
        switch self { case .watering: "drop.fill"; case .fertilizing: "leaf.fill"; case .pruning: "scissors"; case .moisture: "humidity"; case .photo: "camera"; case .repotting: "arrow.triangle.2.circlepath"; case .cleaning: "sparkles"; case .rotating: "arrow.clockwise"; case .measurement: "ruler"; case .custom: "checkmark.circle" }
    }
    var title: String {
        switch self { case .watering: L("Watered", "Sulandı"); case .fertilizing: L("Fertilized", "Gübrelendi"); case .pruning: L("Pruned", "Budandı"); case .moisture: L("Soil still moist", "Toprak hâlâ nemli"); case .photo: L("Photo added", "Fotoğraf eklendi"); case .repotting: L("Repotted", "Saksı değişti"); case .cleaning: L("Leaves cleaned", "Yapraklar temizlendi"); case .rotating: L("Rotated", "Döndürüldü"); case .measurement: L("Height measured", "Boy ölçüldü"); case .custom: L("Custom care", "Özel bakım") }
    }
}
struct CareEvent: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var kind: CareKind
    var note: String = ""
    var photo: String? = nil
    var userNote: String? = nil
    var customTaskID: UUID? = nil
    var customTitle: String? = nil
    var displayTitle: String { customTitle ?? kind.title }
}
struct CarePlan: Codable, Equatable, Identifiable {
    var kind: CareKind
    var interval: Int
    var next: Date
    var id: CareKind { kind }
    static let kinds: [CareKind] = [.fertilizing, .repotting, .pruning, .cleaning, .rotating]
    static func defaultInterval(_ kind: CareKind) -> Int {
        switch kind { case .fertilizing: 30; case .repotting: 365; case .pruning: 90; default: 14 }
    }
    var title: String {
        switch kind {
        case .fertilizing: L("Fertilizer check", "Gübreleme kontrolü")
        case .repotting: L("Pot check", "Saksı kontrolü")
        case .pruning: L("Pruning check", "Budama kontrolü")
        case .cleaning: L("Leaf cleaning", "Yaprak temizliği")
        case .rotating: L("Rotate plant", "Bitkiyi döndür")
        default: kind.title
        }
    }
    func isDue(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: next) <= calendar.startOfDay(for: date)
    }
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
    var carePlans: [CarePlan]? = nil
    var seasonalMode: String? = nil
    var archivedAt: Date? = nil
    var archiveReason: String? = nil
    var wished: Bool? = nil
    var demo: Bool? = nil
    var lightObservation: String? = nil
    var customTasks: [CustomCareTask]? = nil
    var favorite: Bool? = nil
    var pinned: Bool? = nil
    var healthStatus: String? = nil
    var purchasedAt: Date? = nil
    var personalTags: [String]? = nil
    var pausedUntil: Date? = nil
    var notificationsDisabled: Bool? = nil
    var sendsReminders: Bool { isActive && !isDemo && notificationsDisabled != true }
    var status: GardenHealth { GardenHealth(rawValue: healthStatus ?? "") ?? .unknown }
    func scheduled(_ date: Date, calendar: Calendar = .current) -> Date {
        guard let pausedUntil else { return date }
        return max(date, calendar.startOfDay(for: pausedUntil))
    }
    func paused(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let pausedUntil else { return false }
        return calendar.startOfDay(for: date) < calendar.startOfDay(for: pausedUntil)
    }
    func matches(_ query: String) -> Bool {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || ([name, species, room] + (personalTags ?? [])).contains { $0.localizedCaseInsensitiveContains(query) }
    }
    var isActive: Bool { archivedAt == nil && wished != true }
    var isDemo: Bool { demo == true }
    mutating func activate(on date: Date = Date()) {
        archivedAt = nil; archiveReason = nil; wished = false; pausedUntil = nil
        nextCheck = date
        pendingMoisture = false
    }
    var measuredWaterTotal: Double {
        events.filter { $0.kind == .watering }.compactMap { Double($0.note) }.filter { $0.isFinite && (0.1...100000).contains($0) }.reduce(0,+)
    }

    mutating func water(on date: Date = Date(), calendar: Calendar = .current, milliliters: Double? = nil) {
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
        nextCheck = calendar.date(byAdding: .day, value: effectiveInterval(on: date, calendar: calendar), to: calendar.startOfDay(for: date)) ?? date
        pendingMoisture = false
        let amount = milliliters.flatMap { $0.isFinite && (0.1...100000).contains($0) ? $0 : nil }
        events.append(CareEvent(date: date, kind: .watering, note: amount.map { String($0) } ?? ""))
    }
    func effectiveInterval(on date: Date = Date(), calendar: Calendar = .current) -> Int {
        let month = calendar.component(.month, from: date)
        let winter = (seasonalMode == "north" && [12,1,2].contains(month)) || (seasonalMode == "south" && [6,7,8].contains(month))
        return min(90, max(1, interval + (winter ? 2 : 0)))
    }
    mutating func recordCare(_ kind: CareKind, on date: Date = Date(), note: String = "", calendar: Calendar = .current) {
        events.append(.init(date: date, kind: kind, note: note))
        deferCare(kind, days: carePlans?.first(where: { $0.kind == kind })?.interval ?? 1, on: date, calendar: calendar)
    }
    mutating func deferCare(_ kind: CareKind, days: Int, on date: Date = Date(), calendar: Calendar = .current) {
        guard var plans = carePlans, let i = plans.firstIndex(where: { $0.kind == kind }) else { return }
        plans[i].next = calendar.date(byAdding: .day, value: max(1, days), to: calendar.startOfDay(for: date)) ?? date
        carePlans = plans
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
            if let lastWatered { nextCheck = calendar.date(byAdding: .day, value: effectiveInterval(on: lastWatered, calendar: calendar), to: calendar.startOfDay(for: lastWatered)) ?? lastWatered }
        }
    }
    func isDue(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        isActive && !paused(on: date, calendar: calendar) && calendar.startOfDay(for: nextCheck) <= calendar.startOfDay(for: date)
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
    var petWarning: Bool {
        ["monstera","snake","pothos","peace","zz","aglaonema","jade","dieffenbachia","philodendron","alocasia","caladium","anthurium","calla","colocasia"].contains(id)
    }
    var humidity: String {
        if ["boston","maidenhair","birdsnest","fittonia","calathea","maranta","alocasia","norfolk"].contains(id) {
            return L("Prefers stable humidity; avoid drying air.", "Dengeli nemi tercih eder; kurutucu havadan koru.")
        }
        return L("Observe leaf condition and indoor humidity.", "Yaprak durumunu ve ortam nemini gözlemle.")
    }
    static func match(_ scientific: String) -> Species? {
        all.first { $0.scientific.caseInsensitiveCompare(scientific) == .orderedSame }
    }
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
        .init(id: "castiron", en: "Cast iron plant", tr: "Aspidistra", scientific: "Aspidistra spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 10),
        .init(id: "ponytail", en: "Ponytail palm", tr: "Fil ayağı", scientific: "Beaucarnea recurvata", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 14),
        .init(id: "dieffenbachia", en: "Dumb cane", tr: "Difenbahya", scientific: "Dieffenbachia spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "dracaena", en: "Dragon tree", tr: "Madagaskar ejder ağacı", scientific: "Dracaena marginata", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 10),
        .init(id: "ivy", en: "English ivy", tr: "Duvar sarmaşığı", scientific: "Hedera helix", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "kentia", en: "Kentia palm", tr: "Kentya palmiyesi", scientific: "Howea forsteriana", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "homalomena", en: "Homalomena", tr: "Homalomena", scientific: "Homalomena spp.", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "philodendron", en: "Heartleaf philodendron", tr: "Kalp yapraklı filodendron", scientific: "Philodendron hederaceum", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "rhapis", en: "Lady palm", tr: "Bambu palmiyesi", scientific: "Rhapis excelsa", lightEN: "Indirect light; tolerates lower light", lightTR: "Dolaylı ışık; az ışığa dayanabilir", checkDays: 7),
        .init(id: "amaryllis", en: "Amaryllis", tr: "Amarillis", scientific: "Hippeastrum spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "alocasia", en: "Elephant ear", tr: "Fil kulağı", scientific: "Alocasia spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "norfolk", en: "Norfolk Island pine", tr: "Salon çamı", scientific: "Araucaria heterophylla", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "asparagus", en: "Asparagus fern", tr: "Kuşkonmaz eğreltisi", scientific: "Asparagus setaceus", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "boston", en: "Boston fern", tr: "Aşk merdiveni", scientific: "Nephrolepis exaltata", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "maidenhair", en: "Maidenhair fern", tr: "Baldırı kara", scientific: "Adiantum spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 3),
        .init(id: "birdsnest", en: "Bird's nest fern", tr: "Kuş yuvası eğreltisi", scientific: "Asplenium nidus", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "weepingfig", en: "Weeping fig", tr: "Benjamin", scientific: "Ficus benjamina", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "begonia", en: "Begonia", tr: "Begonya", scientific: "Begonia spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 5),
        .init(id: "rex", en: "Rex begonia", tr: "Yaprak begonya", scientific: "Begonia rex-cultorum", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 5),
        .init(id: "cissus", en: "Grape ivy", tr: "Sarmaşık üzümü", scientific: "Cissus rhombifolia", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "aucuba", en: "Japanese laurel", tr: "Japon defnesi", scientific: "Aucuba japonica", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "croton", en: "Croton", tr: "Kroton", scientific: "Codiaeum variegatum", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 5),
        .init(id: "episcia", en: "Flame violet", tr: "Alev menekşesi", scientific: "Episcia cupreata", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "rope", en: "Hindu rope plant", tr: "Kıvrımlı mum çiçeği", scientific: "Hoya carnosa 'Compacta'", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 10),
        .init(id: "aloe", en: "Aloe vera", tr: "Aloe vera", scientific: "Aloe vera", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 14),
        .init(id: "echeveria", en: "Echeveria", tr: "Ekeverya", scientific: "Echeveria spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 14),
        .init(id: "haworthia", en: "Haworthia", tr: "Havortya", scientific: "Haworthia spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 14),
        .init(id: "mammillaria", en: "Pincushion cactus", tr: "Mammillaria kaktüsü", scientific: "Mammillaria spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 14),
        .init(id: "lemon", en: "Meyer lemon", tr: "Meyer limonu", scientific: "Citrus × meyeri", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 4),
        .init(id: "kumquat", en: "Kumquat", tr: "Kamkat", scientific: "Citrus japonica", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 4),
        .init(id: "calamondin", en: "Calamondin", tr: "Süs mandalinası", scientific: "Citrus × microcarpa", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 4),
        .init(id: "hibiscus", en: "Chinese hibiscus", tr: "Japon gülü", scientific: "Hibiscus rosa-sinensis", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 4),
        .init(id: "basil", en: "Basil", tr: "Fesleğen", scientific: "Ocimum basilicum", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 2),
        .init(id: "thyme", en: "Thyme", tr: "Kekik", scientific: "Thymus vulgaris", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 5),
        .init(id: "lavender", en: "Lavender", tr: "Lavanta", scientific: "Lavandula spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 7),
        .init(id: "cordyline", en: "Ti plant", tr: "Kordilin", scientific: "Cordyline fruticosa", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 7),
        .init(id: "epiphyllum", en: "Orchid cactus", tr: "Orkide kaktüsü", scientific: "Epiphyllum spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "gardenia", en: "Gardenia", tr: "Gardenya", scientific: "Gardenia jasminoides", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 4),
        .init(id: "jasmine", en: "Jasmine", tr: "Yasemin", scientific: "Jasminum spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 5),
        .init(id: "geranium", en: "Geranium", tr: "Sardunya", scientific: "Pelargonium spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 5),
        .init(id: "poinsettia", en: "Poinsettia", tr: "Atatürk çiçeği", scientific: "Euphorbia pulcherrima", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 5),
        .init(id: "azalea", en: "Azalea", tr: "Açelya", scientific: "Rhododendron spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 3),
        .init(id: "caladium", en: "Caladium", tr: "Kaladyum", scientific: "Caladium spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "anthurium", en: "Flamingo flower", tr: "Antoryum", scientific: "Anthurium spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 5),
        .init(id: "calla", en: "Calla lily", tr: "Kala çiçeği", scientific: "Zantedeschia spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık ortam; ışığa kademeli alıştır", checkDays: 5),
        .init(id: "colocasia", en: "Taro", tr: "Gölevez", scientific: "Colocasia spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 3),
        .init(id: "africanviolet", en: "African violet", tr: "Afrika menekşesi", scientific: "Streptocarpus ionanthus", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 5),
        .init(id: "christmas", en: "Christmas cactus", tr: "Yılbaşı çiçeği", scientific: "Schlumbergera spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 7),
        .init(id: "fittonia", en: "Nerve plant", tr: "Fittonya", scientific: "Fittonia spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 3),
        .init(id: "calathea", en: "Calathea", tr: "Dua çiçeği", scientific: "Goeppertia spp.", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "maranta", en: "Prayer plant", tr: "Maranta", scientific: "Maranta leuconeura", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4),
        .init(id: "extra1", en: "Swiss cheese vine", tr: "Delikli deve tabanı", scientific: "Monstera adansonii", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra2", en: "Mini monstera", tr: "Mini deve tabanı", scientific: "Rhaphidophora tetrasperma", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra3", en: "Silver satin pothos", tr: "Gümüş sarmaşık", scientific: "Scindapsus pictus", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra4", en: "Velvet philodendron", tr: "Kadife filodendron", scientific: "Philodendron micans", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra5", en: "Pink princess", tr: "Pembe prenses", scientific: "Philodendron erubescens", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra6", en: "Split leaf philodendron", tr: "Parçalı yaprak filodendron", scientific: "Thaumatophyllum bipinnatifidum", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra7", en: "Silver sword", tr: "Gümüş kılıç", scientific: "Philodendron hastatum", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra8", en: "Chinese money plant", tr: "Çin para bitkisi", scientific: "Pilea peperomioides", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra9", en: "Aluminum plant", tr: "Alüminyum bitkisi", scientific: "Pilea cadierei", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra10", en: "Friendship plant", tr: "Dostluk çiçeği", scientific: "Pilea involucrata", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra11", en: "Watermelon peperomia", tr: "Karpuz peperomya", scientific: "Peperomia argyreia", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra12", en: "Baby rubber plant", tr: "Bebek kauçuk", scientific: "Peperomia obtusifolia", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra13", en: "Ripple peperomia", tr: "Dalgalı peperomya", scientific: "Peperomia caperata", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra14", en: "String of hearts", tr: "Kalp sarmaşığı", scientific: "Ceropegia woodii", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra15", en: "Goldfish plant", tr: "Japon balığı çiçeği", scientific: "Nematanthus gregarius", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra16", en: "Lipstick plant", tr: "Ruj çiçeği", scientific: "Aeschynanthus radicans", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra17", en: "Purple passion", tr: "Mor kadife", scientific: "Gynura aurantiaca", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra18", en: "Polka dot plant", tr: "Puantiyeli bitki", scientific: "Hypoestes phyllostachya", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra19", en: "Inch plant", tr: "Telgraf çiçeği", scientific: "Tradescantia zebrina", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra20", en: "Purple heart", tr: "Mor telgraf", scientific: "Tradescantia pallida", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra21", en: "Boat lily", tr: "Kayık çiçeği", scientific: "Tradescantia spathacea", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra22", en: "Bamboo palm", tr: "Bambu palmiyesi", scientific: "Chamaedorea seifrizii", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra23", en: "Areca palm", tr: "Areka palmiyesi", scientific: "Dypsis lutescens", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra24", en: "Fishtail palm", tr: "Balık kuyruğu palmiyesi", scientific: "Caryota mitis", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra25", en: "Lady fern", tr: "Dişi eğrelti", scientific: "Athyrium filix-femina", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra26", en: "Staghorn fern", tr: "Geyik boynuzu eğreltisi", scientific: "Platycerium bifurcatum", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra27", en: "Button fern", tr: "Düğme eğrelti", scientific: "Pellaea rotundifolia", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra28", en: "Rabbit foot fern", tr: "Tavşan ayağı eğreltisi", scientific: "Davallia fejeensis", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra29", en: "Blue star fern", tr: "Mavi yıldız eğreltisi", scientific: "Phlebodium aureum", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra30", en: "Zebra plant", tr: "Zebra çiçeği", scientific: "Aphelandra squarrosa", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra31", en: "Coffee plant", tr: "Kahve bitkisi", scientific: "Coffea arabica", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra32", en: "Money tree", tr: "Para ağacı", scientific: "Pachira aquatica", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra33", en: "Dwarf umbrella tree", tr: "Cüce şeflera", scientific: "Heptapleurum arboricola", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra34", en: "Ming aralia", tr: "Ming aralya", scientific: "Polyscias fruticosa", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra35", en: "False aralia", tr: "Yalancı aralya", scientific: "Plerandra elegantissima", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra36", en: "Corn plant", tr: "Mısır drasenası", scientific: "Dracaena fragrans", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra37", en: "Lucky bamboo", tr: "Şans bambusu", scientific: "Dracaena sanderiana", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra38", en: "Ti leaf", tr: "Ti yaprağı", scientific: "Cordyline australis", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra39", en: "Nerve orchid", tr: "Mücevher orkidesi", scientific: "Ludisia discolor", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra40", en: "Dendrobium orchid", tr: "Dendrobium orkidesi", scientific: "Dendrobium nobile", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra41", en: "Cattleya orchid", tr: "Cattleya orkidesi", scientific: "Cattleya labiata", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra42", en: "Oncidium orchid", tr: "Dans eden orkide", scientific: "Oncidium spp.", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra43", en: "Bromeliad", tr: "Bromelya", scientific: "Guzmania lingulata", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra44", en: "Silver vase plant", tr: "Gümüş vazo", scientific: "Aechmea fasciata", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra45", en: "Flaming sword", tr: "Alev kılıcı", scientific: "Vriesea splendens", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra46", en: "Earth star", tr: "Toprak yıldızı", scientific: "Cryptanthus bivittatus", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra47", en: "Bird of paradise", tr: "Cennet kuşu", scientific: "Strelitzia reginae", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra48", en: "White bird of paradise", tr: "Beyaz cennet kuşu", scientific: "Strelitzia nicolai", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra49", en: "Banana plant", tr: "Muz bitkisi", scientific: "Musa acuminata", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra50", en: "African mask", tr: "Afrika maskesi", scientific: "Alocasia × amazonica", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra51", en: "Black velvet alocasia", tr: "Siyah kadife alokasya", scientific: "Alocasia reginula", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra52", en: "Rattlesnake plant", tr: "Çıngıraklı dua çiçeği", scientific: "Goeppertia insignis", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra53", en: "Peacock plant", tr: "Tavus kuşu bitkisi", scientific: "Goeppertia makoyana", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra54", en: "Triostar", tr: "Üç renkli stromanthe", scientific: "Stromanthe thalia", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra55", en: "Never never plant", tr: "Ktenanthe", scientific: "Ctenanthe setosa", lightEN: "Bright, indirect light as a starting point", lightTR: "Başlangıç için parlak dolaylı ışık", checkDays: 7),
        .init(id: "extra56", en: "String of pearls", tr: "İnci kolyesi", scientific: "Curio rowleyanus", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra57", en: "String of bananas", tr: "Muz kolyesi", scientific: "Curio radicans", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra58", en: "Burro tail", tr: "Eşek kuyruğu", scientific: "Sedum morganianum", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra59", en: "Jelly bean plant", tr: "Jelibon sukulent", scientific: "Sedum rubrotinctum", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra60", en: "Panda plant", tr: "Panda bitkisi", scientific: "Kalanchoe tomentosa", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra61", en: "Mother of thousands", tr: "Binlerce yavru", scientific: "Kalanchoe daigremontiana", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra62", en: "Flapjack", tr: "Yassı yaprak kalanşo", scientific: "Kalanchoe luciae", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra63", en: "Zebra haworthia", tr: "Zebra havortya", scientific: "Haworthiopsis attenuata", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra64", en: "Ox tongue", tr: "Öküz dili", scientific: "Gasteria bicolor", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra65", en: "Living stones", tr: "Canlı taşlar", scientific: "Lithops spp.", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra66", en: "Split rock", tr: "Yarık taş", scientific: "Pleiospilos nelii", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra67", en: "Ghost plant", tr: "Hayalet bitki", scientific: "Graptopetalum paraguayense", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra68", en: "Black rose", tr: "Siyah gül sukulent", scientific: "Aeonium arboreum", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra69", en: "Hens and chicks", tr: "Taş gülü", scientific: "Sempervivum tectorum", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra70", en: "Elephant bush", tr: "Fil çalısı", scientific: "Portulacaria afra", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra71", en: "Bunny ears cactus", tr: "Tavşan kulağı kaktüsü", scientific: "Opuntia microdasys", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra72", en: "Golden barrel cactus", tr: "Altın fıçı kaktüsü", scientific: "Echinocactus grusonii", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra73", en: "Moon cactus", tr: "Ay kaktüsü", scientific: "Gymnocalycium mihanovichii", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra74", en: "Star cactus", tr: "Yıldız kaktüsü", scientific: "Astrophytum asterias", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra75", en: "Fairy castle cactus", tr: "Peri kalesi kaktüsü", scientific: "Acanthocereus tetragonus", lightEN: "Bright light; acclimate gradually", lightTR: "Aydınlık; kademeli alıştır", checkDays: 10),
        .init(id: "extra76", en: "Fishbone cactus", tr: "Balık kılçığı kaktüsü", scientific: "Disocactus anguliger", lightEN: "Filtered bright light", lightTR: "Filtrelenmiş parlak ışık", checkDays: 10),
        .init(id: "extra77", en: "Mistletoe cactus", tr: "Ökse otu kaktüsü", scientific: "Rhipsalis baccifera", lightEN: "Filtered bright light", lightTR: "Filtrelenmiş parlak ışık", checkDays: 10),
        .init(id: "extra78", en: "Easter cactus", tr: "Paskalya kaktüsü", scientific: "Rhipsalidopsis gaertneri", lightEN: "Filtered bright light", lightTR: "Filtrelenmiş parlak ışık", checkDays: 10),
        .init(id: "extra79", en: "Rose", tr: "Gül", scientific: "Rosa spp.", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra80", en: "Hydrangea", tr: "Ortanca", scientific: "Hydrangea macrophylla", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra81", en: "Chrysanthemum", tr: "Kasımpatı", scientific: "Chrysanthemum × morifolium", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra82", en: "Marigold", tr: "Kadife çiçeği", scientific: "Tagetes erecta", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra83", en: "Petunia", tr: "Petunya", scientific: "Petunia × atkinsiana", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra84", en: "Pansy", tr: "Hercai menekşe", scientific: "Viola × wittrockiana", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra85", en: "Dahlia", tr: "Yıldız çiçeği", scientific: "Dahlia pinnata", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra86", en: "Zinnia", tr: "Kirli hanım çiçeği", scientific: "Zinnia elegans", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra87", en: "Sunflower", tr: "Ayçiçeği", scientific: "Helianthus annuus", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra88", en: "Snapdragon", tr: "Aslanağzı", scientific: "Antirrhinum majus", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra89", en: "Rosemary", tr: "Biberiye", scientific: "Salvia rosmarinus", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra90", en: "Mint", tr: "Nane", scientific: "Mentha spicata", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra91", en: "Parsley", tr: "Maydanoz", scientific: "Petroselinum crispum", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra92", en: "Sage", tr: "Adaçayı", scientific: "Salvia officinalis", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra93", en: "Oregano", tr: "Mercanköşk", scientific: "Origanum vulgare", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra94", en: "Strawberry", tr: "Çilek", scientific: "Fragaria × ananassa", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra95", en: "Tomato", tr: "Domates", scientific: "Solanum lycopersicum", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra96", en: "Pepper", tr: "Biber", scientific: "Capsicum annuum", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra97", en: "Olive", tr: "Zeytin", scientific: "Olea europaea", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra98", en: "Fig", tr: "İncir", scientific: "Ficus carica", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra99", en: "Bougainvillea", tr: "Begonvil", scientific: "Bougainvillea glabra", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra100", en: "Camellia", tr: "Kamelya", scientific: "Camellia japonica", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra101", en: "Fuchsia", tr: "Küpe çiçeği", scientific: "Fuchsia × hybrida", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra102", en: "Cyclamen", tr: "Siklamen", scientific: "Cyclamen persicum", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra103", en: "Daffodil", tr: "Nergis", scientific: "Narcissus spp.", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3),
        .init(id: "extra104", en: "Tulip", tr: "Lale", scientific: "Tulipa spp.", lightEN: "Outdoor light; check species and climate", lightTR: "Dış mekân ışığı; tür ve iklimi kontrol et", checkDays: 3)
    ]
}
enum AppLanguage {
    static let choices = ["system","en","tr","de","fr","es","it","pt","ru","ja","ko","zh","ar"]
    static var code: String {
        let selected = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
        let raw = selected == "system" ? (Locale.preferredLanguages.first ?? "en") : selected
        let code = String(raw.prefix(2))
        return choices.contains(code) ? code : "en"
    }
    static let translated: [String: [String: String]] = [
        "Test notification": ["de": "Testbenachrichtigung", "fr": "Notification de test", "es": "Notificación de prueba", "it": "Notifica di prova", "pt": "Notificação de teste", "ru": "Тестовое уведомление", "ja": "テスト通知", "ko": "테스트 알림", "zh": "测试通知", "ar": "إشعار تجريبي"],
        "Monthly backup reminder": ["de": "Monatliche Sicherungserinnerung", "fr": "Rappel de sauvegarde mensuel", "es": "Recordatorio mensual de copia", "it": "Promemoria backup mensile", "pt": "Lembrete mensal de backup", "ru": "Ежемесячное напоминание о копии", "ja": "毎月のバックアップ通知", "ko": "월간 백업 알림", "zh": "每月备份提醒", "ar": "تذكير شهري بالنسخ الاحتياطي"],
        "Plant notifications": ["de": "Pflanzenbenachrichtigungen", "fr": "Notifications de plante", "es": "Notificaciones de planta", "it": "Notifiche della pianta", "pt": "Notificações da planta", "ru": "Уведомления растения", "ja": "植物の通知", "ko": "식물 알림", "zh": "植物通知", "ar": "إشعارات النبات"],
        "Restore an older backup": ["de": "Alte Sicherung wiederherstellen", "fr": "Restaurer une ancienne sauvegarde", "es": "Restaurar copia anterior", "it": "Ripristina backup precedente", "pt": "Restaurar backup anterior", "ru": "Восстановить старую копию", "ja": "以前のバックアップを復元", "ko": "이전 백업 복원", "zh": "恢复旧备份", "ar": "استعادة نسخة احتياطية سابقة"],
        "Export CSV": ["de": "CSV exportieren", "fr": "Exporter CSV", "es": "Exportar CSV", "it": "Esporta CSV", "pt": "Exportar CSV", "ru": "Экспорт CSV", "ja": "CSVを書き出す", "ko": "CSV 내보내기", "zh": "导出 CSV", "ar": "تصدير CSV"],
        "Privacy policy": ["de": "Datenschutzrichtlinie", "fr": "Politique de confidentialité", "es": "Política de privacidad", "it": "Informativa sulla privacy", "pt": "Política de privacidade", "ru": "Политика конфиденциальности", "ja": "プライバシーポリシー", "ko": "개인정보 처리방침", "zh": "隐私政策", "ar": "سياسة الخصوصية"],
        "Help": ["de": "Hilfe", "fr": "Aide", "es": "Ayuda", "it": "Aiuto", "pt": "Ajuda", "ru": "Помощь", "ja": "ヘルプ", "ko": "도움말", "zh": "帮助", "ar": "مساعدة"],
        "Help and FAQ": ["de": "Hilfe und FAQ", "fr": "Aide et FAQ", "es": "Ayuda y preguntas frecuentes", "it": "Aiuto e FAQ", "pt": "Ajuda e FAQ", "ru": "Помощь и вопросы", "ja": "ヘルプとFAQ", "ko": "도움말 및 FAQ", "zh": "帮助与常见问题", "ar": "المساعدة والأسئلة الشائعة"],
        "Feedback and bugs": ["de": "Feedback und Fehler", "fr": "Avis et bugs", "es": "Comentarios y errores", "it": "Feedback e bug", "pt": "Feedback e erros", "ru": "Отзывы и ошибки", "ja": "フィードバックと不具合", "ko": "피드백 및 버그", "zh": "反馈与错误", "ar": "ملاحظات وأخطاء"],
        "Erase local garden data": ["de": "Lokale Gartendaten löschen", "fr": "Effacer les données locales", "es": "Borrar datos locales", "it": "Elimina dati locali", "pt": "Apagar dados locais", "ru": "Удалить локальные данные", "ja": "庭のローカルデータを削除", "ko": "로컬 정원 데이터 삭제", "zh": "删除本地花园数据", "ar": "مسح بيانات الحديقة المحلية"],
        "Filters": ["de": "Filter", "fr": "Filtres", "es": "Filtros", "it": "Filtri", "pt": "Filtros", "ru": "Фильтры", "ja": "フィルター", "ko": "필터", "zh": "筛选", "ar": "عوامل التصفية"],
        "Care type": ["de": "Pflegeart", "fr": "Type de soin", "es": "Tipo de cuidado", "it": "Tipo di cura", "pt": "Tipo de cuidado", "ru": "Тип ухода", "ja": "ケアの種類", "ko": "관리 유형", "zh": "养护类型", "ar": "نوع العناية"],
        "Create garden summary": ["de": "Gartenübersicht erstellen", "fr": "Créer le résumé du jardin", "es": "Crear resumen del jardín", "it": "Crea riepilogo del giardino", "pt": "Criar resumo do jardim", "ru": "Создать сводку сада", "ja": "庭の概要を作成", "ko": "정원 요약 만들기", "zh": "创建花园摘要", "ar": "إنشاء ملخص الحديقة"],
        "Share garden summary": ["de": "Gartenübersicht teilen", "fr": "Partager le résumé du jardin", "es": "Compartir resumen del jardín", "it": "Condividi riepilogo", "pt": "Compartilhar resumo do jardim", "ru": "Поделиться сводкой сада", "ja": "庭の概要を共有", "ko": "정원 요약 공유", "zh": "分享花园摘要", "ar": "مشاركة ملخص الحديقة"],
        "Let's grow together.": ["de": "Lass uns gemeinsam wachsen.", "fr": "Grandissons ensemble.", "es": "Crezcamos juntos.", "it": "Cresciamo insieme.", "pt": "Vamos crescer juntos.", "ru": "Давайте расти вместе.", "ja": "一緒に育てよう。", "ko": "함께 자라요.", "zh": "一起成长吧。", "ar": "لننمُ معًا."],
        "A little care, a little joy.": ["de": "Etwas Pflege, etwas Freude.", "fr": "Un peu de soin, un peu de joie.", "es": "Un poco de cuidado, un poco de alegría.", "it": "Un po’ di cura, un po’ di gioia.", "pt": "Um pouco de cuidado, um pouco de alegria.", "ru": "Немного заботы, немного радости.", "ja": "少しのケア、少しの喜び。", "ko": "작은 돌봄, 작은 기쁨.", "zh": "一点关爱，一点快乐。", "ar": "قليل من العناية، قليل من الفرح."],
        "Start care": ["de": "Pflege starten", "fr": "Commencer les soins", "es": "Iniciar cuidados", "it": "Inizia la cura", "pt": "Iniciar cuidados", "ru": "Начать уход", "ja": "ケアを始める", "ko": "관리 시작", "zh": "开始养护", "ar": "ابدأ العناية"],
        "Photo": ["de": "Foto", "fr": "Photo", "es": "Foto", "it": "Foto", "pt": "Foto", "ru": "Фото", "ja": "写真", "ko": "사진", "zh": "照片", "ar": "صورة"],
        "Scan": ["de": "Scannen", "fr": "Scanner", "es": "Escanear", "it": "Scansiona", "pt": "Digitalizar", "ru": "Сканировать", "ja": "スキャン", "ko": "스캔", "zh": "扫描", "ar": "مسح"],
        "Guide": ["de": "Ratgeber", "fr": "Guide", "es": "Guía", "it": "Guida", "pt": "Guia", "ru": "Руководство", "ja": "ガイド", "ko": "가이드", "zh": "指南", "ar": "دليل"],
        "Paused": ["de": "Pausiert", "fr": "En pause", "es": "En pausa", "it": "In pausa", "pt": "Em pausa", "ru": "Приостановлено", "ja": "一時停止中", "ko": "일시 중지됨", "zh": "已暂停", "ar": "متوقف مؤقتًا"],
        "No results": ["de": "Keine Ergebnisse", "fr": "Aucun résultat", "es": "Sin resultados", "it": "Nessun risultato", "pt": "Sem resultados", "ru": "Нет результатов", "ja": "結果なし", "ko": "검색 결과 없음", "zh": "无结果", "ar": "لا نتائج"],
        "No records yet": ["de": "Noch keine Einträge", "fr": "Aucun enregistrement", "es": "Sin registros", "it": "Nessun registro", "pt": "Sem registros", "ru": "Нет записей", "ja": "記録なし", "ko": "기록 없음", "zh": "暂无记录", "ar": "لا سجلات بعد"],
        "Plant statistics": ["de": "Pflanzenstatistik", "fr": "Statistiques de la plante", "es": "Estadísticas de planta", "it": "Statistiche della pianta", "pt": "Estatísticas da planta", "ru": "Статистика растения", "ja": "植物の統計", "ko": "식물 통계", "zh": "植物统计", "ar": "إحصاءات النبات"],
        "Health status": ["de": "Gesundheitszustand", "fr": "État de santé", "es": "Estado de salud", "it": "Stato di salute", "pt": "Estado de saúde", "ru": "Состояние здоровья", "ja": "健康状態", "ko": "건강 상태", "zh": "健康状态", "ar": "الحالة الصحية"],
        "Resume on": ["de": "Fortsetzen am", "fr": "Reprendre le", "es": "Reanudar el", "it": "Riprendi il", "pt": "Retomar em", "ru": "Возобновить", "ja": "再開日", "ko": "재개일", "zh": "恢复日期", "ar": "تاريخ الاستئناف"],
        "Last exported backup": ["de": "Letzte exportierte Sicherung", "fr": "Dernière sauvegarde exportée", "es": "Última copia exportada", "it": "Ultimo backup esportato", "pt": "Último backup exportado", "ru": "Последняя экспортированная копия", "ja": "最終バックアップ出力", "ko": "마지막 백업 내보내기", "zh": "上次导出备份", "ar": "آخر نسخة احتياطية مصدّرة"],
        "Care reference (RHS)": ["de": "Pflegequelle (RHS)", "fr": "Référence (RHS)", "es": "Referencia (RHS)", "it": "Fonte (RHS)", "pt": "Referência (RHS)", "ru": "Источник (RHS)", "ja": "ケア資料 (RHS)", "ko": "관리 자료 (RHS)", "zh": "养护参考 (RHS)", "ar": "مرجع العناية (RHS)"],
        "Erase garden": ["de": "Garten löschen", "fr": "Effacer le jardin", "es": "Borrar jardín", "it": "Elimina giardino", "pt": "Apagar jardim", "ru": "Удалить сад", "ja": "庭を削除", "ko": "정원 삭제", "zh": "删除花园", "ar": "مسح الحديقة"],
        "Your garden at a glance": ["de": "Dein Garten im Überblick", "fr": "Votre jardin en un coup d’œil", "es": "Tu jardín de un vistazo", "it": "Il tuo giardino in breve", "pt": "Seu jardim em resumo", "ru": "Ваш сад в цифрах", "ja": "庭の概要", "ko": "정원 한눈에 보기", "zh": "花园概览", "ar": "حديقتك في لمحة"],
        "Quick actions": ["de": "Schnellaktionen", "fr": "Actions rapides", "es": "Acciones rápidas", "it": "Azioni rapide", "pt": "Ações rápidas", "ru": "Быстрые действия", "ja": "クイック操作", "ko": "빠른 작업", "zh": "快捷操作", "ar": "إجراءات سريعة"],
        "Search": ["de": "Suche", "fr": "Recherche", "es": "Buscar", "it": "Cerca", "pt": "Pesquisar", "ru": "Поиск", "ja": "検索", "ko": "검색", "zh": "搜索", "ar": "بحث"],
        "Pinned plants": ["de": "Angeheftete Pflanzen", "fr": "Plantes épinglées", "es": "Plantas fijadas", "it": "Piante fissate", "pt": "Plantas fixadas", "ru": "Закреплённые растения", "ja": "固定した植物", "ko": "고정한 식물", "zh": "置顶植物", "ar": "النباتات المثبتة"],
        "Recent activity": ["de": "Letzte Aktivitäten", "fr": "Activité récente", "es": "Actividad reciente", "it": "Attività recente", "pt": "Atividade recente", "ru": "Недавняя активность", "ja": "最近の活動", "ko": "최근 활동", "zh": "最近活动", "ar": "النشاط الأخير"],
        "Healthy": ["de": "Gesund", "fr": "En bonne santé", "es": "Saludable", "it": "Sana", "pt": "Saudável", "ru": "Здоровое", "ja": "健康", "ko": "건강함", "zh": "健康", "ar": "صحي"],
        "Watching": ["de": "Beobachten", "fr": "À surveiller", "es": "En observación", "it": "Da osservare", "pt": "Em observação", "ru": "Наблюдение", "ja": "経過観察", "ko": "관찰 중", "zh": "观察中", "ar": "تحت المراقبة"],
        "Needs care": ["de": "Pflege nötig", "fr": "Soins nécessaires", "es": "Necesita cuidados", "it": "Richiede cure", "pt": "Precisa de cuidados", "ru": "Нужен уход", "ja": "ケアが必要", "ko": "관리 필요", "zh": "需要养护", "ar": "يحتاج عناية"],
        "Not assessed": ["de": "Nicht bewertet", "fr": "Non évalué", "es": "Sin evaluar", "it": "Non valutato", "pt": "Não avaliado", "ru": "Не оценено", "ja": "未評価", "ko": "평가 안 됨", "zh": "未评估", "ar": "لم يتم التقييم"],
        "Plant profile": ["de": "Pflanzenprofil", "fr": "Profil de plante", "es": "Perfil de planta", "it": "Profilo pianta", "pt": "Perfil da planta", "ru": "Профиль растения", "ja": "植物プロフィール", "ko": "식물 프로필", "zh": "植物档案", "ar": "ملف النبات"],
        "Pause reminders": ["de": "Erinnerungen pausieren", "fr": "Suspendre les rappels", "es": "Pausar recordatorios", "it": "Sospendi promemoria", "pt": "Pausar lembretes", "ru": "Приостановить напоминания", "ja": "通知を一時停止", "ko": "알림 일시 중지", "zh": "暂停提醒", "ar": "إيقاف التذكيرات مؤقتًا"],
        "Resume reminders": ["de": "Erinnerungen fortsetzen", "fr": "Reprendre les rappels", "es": "Reanudar recordatorios", "it": "Riprendi promemoria", "pt": "Retomar lembretes", "ru": "Возобновить напоминания", "ja": "通知を再開", "ko": "알림 재개", "zh": "恢复提醒", "ar": "استئناف التذكيرات"],
        "All time": ["de": "Gesamter Zeitraum", "fr": "Depuis le début", "es": "Todo el tiempo", "it": "Da sempre", "pt": "Todo o período", "ru": "За всё время", "ja": "全期間", "ko": "전체 기간", "zh": "全部时间", "ar": "كل الوقت"],
        "This month": ["de": "Diesen Monat", "fr": "Ce mois-ci", "es": "Este mes", "it": "Questo mese", "pt": "Este mês", "ru": "В этом месяце", "ja": "今月", "ko": "이번 달", "zh": "本月", "ar": "هذا الشهر"],
        "Water usage": ["de": "Wasserverbrauch", "fr": "Consommation d’eau", "es": "Consumo de agua", "it": "Consumo d’acqua", "pt": "Consumo de água", "ru": "Расход воды", "ja": "水の使用量", "ko": "물 사용량", "zh": "用水量", "ar": "استهلاك المياه"],
        "Care activity": ["de": "Pflegeaktivität", "fr": "Activité de soins", "es": "Actividad de cuidados", "it": "Attività di cura", "pt": "Atividade de cuidados", "ru": "Активность ухода", "ja": "ケア活動", "ko": "관리 활동", "zh": "养护活动", "ar": "نشاط العناية"],
        "Care types": ["de": "Pflegearten", "fr": "Types de soins", "es": "Tipos de cuidado", "it": "Tipi di cura", "pt": "Tipos de cuidado", "ru": "Виды ухода", "ja": "ケアの種類", "ko": "관리 유형", "zh": "养护类型", "ar": "أنواع العناية"],
        "Rooms": ["de": "Räume", "fr": "Pièces", "es": "Habitaciones", "it": "Stanze", "pt": "Cômodos", "ru": "Комнаты", "ja": "部屋", "ko": "방", "zh": "房间", "ar": "الغرف"],
        "Favorite": ["de": "Favorit", "fr": "Favori", "es": "Favorita", "it": "Preferita", "pt": "Favorita", "ru": "Избранное", "ja": "お気に入り", "ko": "즐겨찾기", "zh": "收藏", "ar": "مفضلة"],
        "Pin to home": ["de": "An Startseite anheften", "fr": "Épingler à l’accueil", "es": "Fijar al inicio", "it": "Fissa alla home", "pt": "Fixar no início", "ru": "Закрепить на главной", "ja": "ホームに固定", "ko": "홈에 고정", "zh": "置顶到首页", "ar": "تثبيت في الرئيسية"],
        "Purchase date": ["de": "Kaufdatum", "fr": "Date d’achat", "es": "Fecha de compra", "it": "Data di acquisto", "pt": "Data de compra", "ru": "Дата покупки", "ja": "購入日", "ko": "구매일", "zh": "购买日期", "ar": "تاريخ الشراء"],
        "Tags": ["de": "Tags", "fr": "Étiquettes", "es": "Etiquetas", "it": "Tag", "pt": "Etiquetas", "ru": "Метки", "ja": "タグ", "ko": "태그", "zh": "标签", "ar": "الوسوم"],
        "Share plant card": ["de": "Pflanzenkarte teilen", "fr": "Partager la fiche", "es": "Compartir tarjeta", "it": "Condividi scheda", "pt": "Compartilhar cartão", "ru": "Поделиться карточкой", "ja": "植物カードを共有", "ko": "식물 카드 공유", "zh": "分享植物卡片", "ar": "مشاركة بطاقة النبات"],
        "Monthly photos": ["de": "Monatsfotos", "fr": "Photos du mois", "es": "Fotos del mes", "it": "Foto del mese", "pt": "Fotos do mês", "ru": "Фото за месяц", "ja": "月別写真", "ko": "월별 사진", "zh": "月度照片", "ar": "صور الشهر"],
        "Bulk schedule": ["de": "Mehrere Pläne ändern", "fr": "Modifier plusieurs plans", "es": "Cambiar varios planes", "it": "Modifica più piani", "pt": "Alterar vários planos", "ru": "Массовое изменение", "ja": "一括スケジュール", "ko": "일괄 일정 변경", "zh": "批量计划", "ar": "تعديل الجداول دفعة واحدة"],
        "Today": ["de": "Heute", "fr": "Aujourd’hui", "es": "Hoy", "it": "Oggi", "pt": "Hoje", "ru": "Сегодня", "ja": "今日", "ko": "오늘", "zh": "今天", "ar": "اليوم"],
        "My plants": ["de": "Meine Pflanzen", "fr": "Mes plantes", "es": "Mis plantas", "it": "Le mie piante", "pt": "Minhas plantas", "ru": "Мои растения", "ja": "植物一覧", "ko": "내 식물", "zh": "我的植物", "ar": "نباتاتي"],
        "Calendar": ["de": "Kalender", "fr": "Calendrier", "es": "Calendario", "it": "Calendario", "pt": "Calendário", "ru": "Календарь", "ja": "カレンダー", "ko": "달력", "zh": "日历", "ar": "التقويم"],
        "Settings": ["de": "Einstellungen", "fr": "Réglages", "es": "Ajustes", "it": "Impostazioni", "pt": "Configurações", "ru": "Настройки", "ja": "設定", "ko": "설정", "zh": "设置", "ar": "الإعدادات"],
        "Language": ["de": "Sprache", "fr": "Langue", "es": "Idioma", "it": "Lingua", "pt": "Idioma", "ru": "Язык", "ja": "言語", "ko": "언어", "zh": "语言", "ar": "اللغة"],
        "System": ["de": "System", "fr": "Système", "es": "Sistema", "it": "Sistema", "pt": "Sistema", "ru": "Система", "ja": "システム", "ko": "시스템", "zh": "系统", "ar": "النظام"],
        "Save": ["de": "Speichern", "fr": "Enregistrer", "es": "Guardar", "it": "Salva", "pt": "Salvar", "ru": "Сохранить", "ja": "保存", "ko": "저장", "zh": "保存", "ar": "حفظ"],
        "Cancel": ["de": "Abbrechen", "fr": "Annuler", "es": "Cancelar", "it": "Annulla", "pt": "Cancelar", "ru": "Отмена", "ja": "キャンセル", "ko": "취소", "zh": "取消", "ar": "إلغاء"],
        "Done": ["de": "Fertig", "fr": "Terminé", "es": "Listo", "it": "Fine", "pt": "Concluído", "ru": "Готово", "ja": "完了", "ko": "완료", "zh": "完成", "ar": "تم"],
        "Delete": ["de": "Löschen", "fr": "Supprimer", "es": "Eliminar", "it": "Elimina", "pt": "Excluir", "ru": "Удалить", "ja": "削除", "ko": "삭제", "zh": "删除", "ar": "حذف"],
        "Edit": ["de": "Bearbeiten", "fr": "Modifier", "es": "Editar", "it": "Modifica", "pt": "Editar", "ru": "Изменить", "ja": "編集", "ko": "편집", "zh": "编辑", "ar": "تعديل"],
        "Add plant": ["de": "Pflanze hinzufügen", "fr": "Ajouter une plante", "es": "Añadir planta", "it": "Aggiungi pianta", "pt": "Adicionar planta", "ru": "Добавить растение", "ja": "植物を追加", "ko": "식물 추가", "zh": "添加植物", "ar": "إضافة نبات"],
        "Plant library": ["de": "Pflanzenbibliothek", "fr": "Bibliothèque de plantes", "es": "Biblioteca de plantas", "it": "Libreria delle piante", "pt": "Biblioteca de plantas", "ru": "Каталог растений", "ja": "植物図鑑", "ko": "식물 도감", "zh": "植物图鉴", "ar": "مكتبة النباتات"],
        "Garden statistics": ["de": "Gartenstatistik", "fr": "Statistiques du jardin", "es": "Estadísticas del jardín", "it": "Statistiche del giardino", "pt": "Estatísticas do jardim", "ru": "Статистика сада", "ja": "庭の統計", "ko": "정원 통계", "zh": "花园统计", "ar": "إحصاءات الحديقة"],
        "Care journal": ["de": "Pflegetagebuch", "fr": "Journal de soins", "es": "Diario de cuidados", "it": "Diario di cura", "pt": "Diário de cuidados", "ru": "Журнал ухода", "ja": "ケア日記", "ko": "관리 일지", "zh": "养护日志", "ar": "سجل العناية"],
        "Watering": ["de": "Gießen", "fr": "Arrosage", "es": "Riego", "it": "Irrigazione", "pt": "Rega", "ru": "Полив", "ja": "水やり", "ko": "물주기", "zh": "浇水", "ar": "الري"],
        "I watered it": ["de": "Ich habe gegossen", "fr": "J’ai arrosé", "es": "He regado", "it": "Ho annaffiato", "pt": "Reguei", "ru": "Я полил", "ja": "水やり済み", "ko": "물을 줬어요", "zh": "已浇水", "ar": "سقيت النبات"],
        "Soil is still moist": ["de": "Erde noch feucht", "fr": "Terre encore humide", "es": "Tierra aún húmeda", "it": "Terreno ancora umido", "pt": "Solo ainda úmido", "ru": "Почва ещё влажная", "ja": "土がまだ湿っている", "ko": "흙이 아직 촉촉해요", "zh": "土壤仍湿润", "ar": "التربة ما زالت رطبة"],
        "Care plans": ["de": "Pflegepläne", "fr": "Plans de soins", "es": "Planes de cuidado", "it": "Piani di cura", "pt": "Planos de cuidados", "ru": "Планы ухода", "ja": "ケア計画", "ko": "관리 계획", "zh": "养护计划", "ar": "خطط العناية"],
        "Notifications": ["de": "Mitteilungen", "fr": "Notifications", "es": "Notificaciones", "it": "Notifiche", "pt": "Notificações", "ru": "Уведомления", "ja": "通知", "ko": "알림", "zh": "通知", "ar": "الإشعارات"],
        "Appearance": ["de": "Darstellung", "fr": "Apparence", "es": "Apariencia", "it": "Aspetto", "pt": "Aparência", "ru": "Внешний вид", "ja": "外観", "ko": "모양", "zh": "外观", "ar": "المظهر"],
        "Theme": ["de": "Design", "fr": "Thème", "es": "Tema", "it": "Tema", "pt": "Tema", "ru": "Тема", "ja": "テーマ", "ko": "테마", "zh": "主题", "ar": "السمة"],
        "Light": ["de": "Hell", "fr": "Clair", "es": "Claro", "it": "Chiaro", "pt": "Claro", "ru": "Светлая", "ja": "ライト", "ko": "라이트", "zh": "浅色", "ar": "فاتح"],
        "Dark": ["de": "Dunkel", "fr": "Sombre", "es": "Oscuro", "it": "Scuro", "pt": "Escuro", "ru": "Тёмная", "ja": "ダーク", "ko": "다크", "zh": "深色", "ar": "داكن"],
        "About": ["de": "Über", "fr": "À propos", "es": "Acerca de", "it": "Informazioni", "pt": "Sobre", "ru": "О приложении", "ja": "情報", "ko": "정보", "zh": "关于", "ar": "حول"],
        "Developer": ["de": "Entwickler", "fr": "Développeur", "es": "Desarrollador", "it": "Sviluppatore", "pt": "Desenvolvedor", "ru": "Разработчик", "ja": "開発者", "ko": "개발자", "zh": "开发者", "ar": "المطور"],
        "Version": ["de": "Version", "fr": "Version", "es": "Versión", "it": "Versione", "pt": "Versão", "ru": "Версия", "ja": "バージョン", "ko": "버전", "zh": "版本", "ar": "الإصدار"],
        "Notes": ["de": "Notizen", "fr": "Notes", "es": "Notas", "it": "Note", "pt": "Notas", "ru": "Заметки", "ja": "メモ", "ko": "메모", "zh": "备注", "ar": "ملاحظات"],
        "Favorites": ["de": "Favoriten", "fr": "Favoris", "es": "Favoritos", "it": "Preferiti", "pt": "Favoritos", "ru": "Избранное", "ja": "お気に入り", "ko": "즐겨찾기", "zh": "收藏", "ar": "المفضلة"],
        "Indoor": ["de": "Innen", "fr": "Intérieur", "es": "Interior", "it": "Interno", "pt": "Interior", "ru": "Комнатные", "ja": "室内", "ko": "실내", "zh": "室内", "ar": "داخلية"],
        "Outdoor": ["de": "Außen", "fr": "Extérieur", "es": "Exterior", "it": "Esterno", "pt": "Exterior", "ru": "Уличные", "ja": "屋外", "ko": "실외", "zh": "室外", "ar": "خارجية"],
        "Succulents": ["de": "Sukkulenten", "fr": "Succulentes", "es": "Suculentas", "it": "Succulente", "pt": "Suculentas", "ru": "Суккуленты", "ja": "多肉植物", "ko": "다육식물", "zh": "多肉植物", "ar": "عصاريات"],
        "Cacti": ["de": "Kakteen", "fr": "Cactus", "es": "Cactus", "it": "Cactus", "pt": "Cactos", "ru": "Кактусы", "ja": "サボテン", "ko": "선인장", "zh": "仙人掌", "ar": "صبار"],
        "All": ["de": "Alle", "fr": "Tous", "es": "Todos", "it": "Tutti", "pt": "Todos", "ru": "Все", "ja": "すべて", "ko": "전체", "zh": "全部", "ar": "الكل"],
        "Search plants": ["de": "Pflanzen suchen", "fr": "Rechercher des plantes", "es": "Buscar plantas", "it": "Cerca piante", "pt": "Buscar plantas", "ru": "Поиск растений", "ja": "植物を検索", "ko": "식물 검색", "zh": "搜索植物", "ar": "البحث عن نباتات"],
        "Watered": ["de": "Gegossen", "fr": "Arrosée", "es": "Regada", "it": "Annaffiata", "pt": "Regada", "ru": "Полито", "ja": "水やり済み", "ko": "물주기 완료", "zh": "已浇水", "ar": "تم الري"],
        "Growth": ["de": "Wachstum", "fr": "Croissance", "es": "Crecimiento", "it": "Crescita", "pt": "Crescimento", "ru": "Рост", "ja": "成長", "ko": "성장", "zh": "生长", "ar": "النمو"],
        "Photo timeline": ["de": "Fotoverlauf", "fr": "Chronologie photo", "es": "Cronología de fotos", "it": "Cronologia foto", "pt": "Linha do tempo de fotos", "ru": "История фото", "ja": "写真の履歴", "ko": "사진 타임라인", "zh": "照片时间线", "ar": "الجدول الزمني للصور"],
        "Backup": ["de": "Sicherung", "fr": "Sauvegarde", "es": "Copia de seguridad", "it": "Backup", "pt": "Backup", "ru": "Резервная копия", "ja": "バックアップ", "ko": "백업", "zh": "备份", "ar": "النسخ الاحتياطي"],
        "Health checklist": ["de": "Gesundheitscheck", "fr": "Bilan de santé", "es": "Control de salud", "it": "Controllo salute", "pt": "Verificação de saúde", "ru": "Проверка здоровья", "ja": "健康チェック", "ko": "건강 확인", "zh": "健康检查", "ar": "فحص الصحة"],
        "QR plant label": ["de": "QR-Pflanzenetikett", "fr": "Étiquette QR", "es": "Etiqueta QR", "it": "Etichetta QR", "pt": "Etiqueta QR", "ru": "QR-этикетка", "ja": "QRラベル", "ko": "QR 라벨", "zh": "二维码标签", "ar": "ملصق QR"],
        "Room": ["de": "Raum", "fr": "Pièce", "es": "Habitación", "it": "Stanza", "pt": "Cômodo", "ru": "Комната", "ja": "部屋", "ko": "방", "zh": "房间", "ar": "الغرفة"],
        "Plant name": ["de": "Pflanzenname", "fr": "Nom de la plante", "es": "Nombre de planta", "it": "Nome pianta", "pt": "Nome da planta", "ru": "Название растения", "ja": "植物名", "ko": "식물 이름", "zh": "植物名称", "ar": "اسم النبات"],
        "New plant": ["de": "Neue Pflanze", "fr": "Nouvelle plante", "es": "Nueva planta", "it": "Nuova pianta", "pt": "Nova planta", "ru": "Новое растение", "ja": "新しい植物", "ko": "새 식물", "zh": "新植物", "ar": "نبات جديد"],
        "Edit plant": ["de": "Pflanze bearbeiten", "fr": "Modifier la plante", "es": "Editar planta", "it": "Modifica pianta", "pt": "Editar planta", "ru": "Изменить растение", "ja": "植物を編集", "ko": "식물 편집", "zh": "编辑植物", "ar": "تعديل النبات"],
        "Care history": ["de": "Pflegeverlauf", "fr": "Historique des soins", "es": "Historial de cuidados", "it": "Cronologia cure", "pt": "Histórico de cuidados", "ru": "История ухода", "ja": "ケア履歴", "ko": "관리 기록", "zh": "养护历史", "ar": "سجل العناية"],
        "Other care": ["de": "Andere Pflege", "fr": "Autres soins", "es": "Otros cuidados", "it": "Altre cure", "pt": "Outros cuidados", "ru": "Другой уход", "ja": "その他のケア", "ko": "기타 관리", "zh": "其他养护", "ar": "عناية أخرى"],
        "Wishlist": ["de": "Wunschliste", "fr": "Liste de souhaits", "es": "Lista de deseos", "it": "Lista desideri", "pt": "Lista de desejos", "ru": "Список желаний", "ja": "欲しい植物", "ko": "위시리스트", "zh": "心愿单", "ar": "قائمة الرغبات"],
        "Plant archive": ["de": "Pflanzenarchiv", "fr": "Archives des plantes", "es": "Archivo de plantas", "it": "Archivio piante", "pt": "Arquivo de plantas", "ru": "Архив растений", "ja": "植物アーカイブ", "ko": "식물 보관함", "zh": "植物档案", "ar": "أرشيف النباتات"],
        "Shortcuts": ["de": "Kurzbefehle", "fr": "Raccourcis", "es": "Atajos", "it": "Comandi rapidi", "pt": "Atalhos", "ru": "Команды", "ja": "ショートカット", "ko": "단축어", "zh": "快捷指令", "ar": "الاختصارات"],
        "Explore": ["de": "Entdecken", "fr": "Explorer", "es": "Explorar", "it": "Esplora", "pt": "Explorar", "ru": "Обзор", "ja": "探索", "ko": "탐색", "zh": "探索", "ar": "استكشف"],
        "Privacy": ["de": "Datenschutz", "fr": "Confidentialité", "es": "Privacidad", "it": "Privacy", "pt": "Privacidade", "ru": "Конфиденциальность", "ja": "プライバシー", "ko": "개인정보", "zh": "隐私", "ar": "الخصوصية"],
        "Show less": ["de": "Weniger anzeigen", "fr": "Voir moins", "es": "Ver menos", "it": "Mostra meno", "pt": "Mostrar menos", "ru": "Свернуть", "ja": "閉じる", "ko": "접기", "zh": "收起", "ar": "عرض أقل"],
        "Select": ["de": "Auswählen", "fr": "Choisir", "es": "Seleccionar", "it": "Seleziona", "pt": "Selecionar", "ru": "Выбрать", "ja": "選択", "ko": "선택", "zh": "选择", "ar": "اختيار"]
    ]
    static func text(_ en: String, _ tr: String, language: String) -> String {
        if language == "tr" { return tr }
        return translated[en]?[language] ?? en
    }
}
func L(_ en: String, _ tr: String) -> String { AppLanguage.text(en, tr, language: AppLanguage.code) }


enum BackupError: Error { case unsupported, invalidData, tooLarge, missingPhoto }
struct GardenBackup: Codable {
    var version = 1
    var exportedAt = Date()
    var plants: [Plant]
    var photos: [String: Data]
    static let maxBytes = 100 * 1024 * 1024
    static func decodePortable(_ bytes: Data) throws -> GardenBackup {
        guard bytes.count <= maxBytes else { throw BackupError.tooLarge }
        let json = bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? Data(bytes.dropFirst(3)) : bytes
        let backup = try JSONDecoder().decode(GardenBackup.self, from: json)
        try backup.validate()
        return backup
    }
    func removingDemoRecords() -> GardenBackup {
        var result = self
        result.plants = plants.filter { !$0.isDemo }
        let referenced = Self.photoNames(result.plants)
        result.photos = photos.filter { referenced.contains($0.key) }
        return result
    }
    static func validPhotoName(_ name: String) -> Bool {
        name.hasSuffix(".jpg") && UUID(uuidString: String(name.dropLast(4))) != nil
    }
    static func photoNames(_ plants: [Plant]) -> Set<String> {
        Set(plants.flatMap { p in ([p.photo] + p.events.map(\.photo)).compactMap { $0 } })
    }
    func validate() throws {
        guard version == 1 else { throw BackupError.unsupported }
        guard plants.count <= 10000, Set(plants.map(\.id)).count == plants.count else { throw BackupError.invalidData }
        let names = Self.photoNames(plants)
        guard names == Set(photos.keys), names.allSatisfy(Self.validPhotoName) else { throw BackupError.invalidData }
        var total = 0
        for bytes in photos.values {
            guard !bytes.isEmpty, bytes.count <= 10 * 1024 * 1024 else { throw BackupError.invalidData }
            total += bytes.count
            guard total <= Self.maxBytes else { throw BackupError.tooLarge }
        }
        for plant in plants {
            let plans = plant.carePlans ?? []
            guard !plant.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  (1...90).contains(plant.interval),
                  Set(plant.events.map(\.id)).count == plant.events.count,
                  Set(plans.map(\.kind)).count == plans.count,
                  plans.allSatisfy({ CarePlan.kinds.contains($0.kind) && (1...730).contains($0.interval) }),
                  Set((plant.customTasks ?? []).map(\.id)).count == (plant.customTasks ?? []).count,
                  (plant.customTasks ?? []).allSatisfy({ !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (1...730).contains($0.interval) })
            else { throw BackupError.invalidData }
        }
    }
    func newPlants(excluding existing: [Plant]) -> [Plant] {
        let ids = Set(existing.map(\.id))
        return plants.filter { !ids.contains($0.id) }
    }
    static func remap(_ plant: Plant, names: [String: String]) -> Plant {
        var result = plant
        result.photo = plant.photo.flatMap { names[$0] }
        for i in result.events.indices {
            result.events[i].photo = result.events[i].photo.flatMap { names[$0] }
        }
        return result
    }
}

enum Vacation {
    // The selected return day is the first day notifications resume.
    static func active(until: Date?, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let until else { return false }
        return calendar.startOfDay(for: until) > calendar.startOfDay(for: now)
    }
    static func notificationDay(_ original: Date, earliest: Date, until: Date?, calendar: Calendar = .current) -> Date {
        let day = max(calendar.startOfDay(for: original), calendar.startOfDay(for: earliest))
        return until.map { max(day, calendar.startOfDay(for: $0)) } ?? day
    }
    static func handoff(plants: [Plant], through: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let end = calendar.startOfDay(for: through)
        let today = calendar.startOfDay(for: now)
        var lines = [L("Plant care checklist", "Bitki bakım listesi"), L("Through ", "Dönüş tarihi: ") + through.formatted(date: .abbreviated, time: .omitted), L("Inspect before acting; only water or perform care when needed. These are current scheduled checks, not forecasts of later care.", "Bakım öncesi kontrol et; yalnızca gerektiğinde sula veya bakım yap. Bunlar mevcut kontrol tarihleri, sonraki bakımların tahmini değildir."), ""]
        for p in plants where p.isActive {
            var items: [(Date, String)] = []
            if calendar.startOfDay(for: p.scheduled(p.nextCheck, calendar: calendar)) <= end {
                items.append((max(today, calendar.startOfDay(for: p.scheduled(p.nextCheck, calendar: calendar))), L("Check soil", "Toprağı kontrol et")))
            }
            for plan in p.carePlans ?? [] where calendar.startOfDay(for: p.scheduled(plan.next, calendar: calendar)) <= end {
                items.append((max(today, calendar.startOfDay(for: p.scheduled(plan.next, calendar: calendar))), plan.title))
            }
            for task in p.customTasks ?? [] where calendar.startOfDay(for: p.scheduled(task.next, calendar: calendar)) <= end {
                items.append((max(today, calendar.startOfDay(for: p.scheduled(task.next, calendar: calendar))), task.title))
            }
            if !items.isEmpty {
                lines.append(p.name + (p.room.isEmpty ? "" : " · " + p.room))
                for item in items.sorted(by: { $0.0 < $1.0 }) {
                    lines.append("• " + item.0.formatted(date: .abbreviated, time: .omitted) + " — " + item.1)
                }
                lines.append("")
            }
        }
        if lines.count == 4 { lines.append(L("No currently scheduled checks in this period.", "Bu dönemde şu an planlanmış kontrol yok.")) }
        return lines.joined(separator: "\n")
    }
}


enum LightObservation: String, CaseIterable, Identifiable {
    case direct, brightIndirect, moderate, low
    var id: String { rawValue }
    var title: String {
        switch self {
        case .direct: L("Direct sun", "Doğrudan güneş")
        case .brightIndirect: L("Bright indirect", "Parlak dolaylı ışık")
        case .moderate: L("Moderate indirect", "Orta dolaylı ışık")
        case .low: L("Low light", "Az ışık")
        }
    }
    var explanation: String {
        switch self {
        case .direct: L("Sunbeams reach the leaves. Check the species' needs and introduce stronger light gradually.", "Güneş ışınları yapraklara ulaşıyor. Türün ihtiyacını kontrol et; daha güçlü ışığa kademeli alıştır.")
        case .brightIndirect: L("A bright spot without direct rays on the leaves. Compare with the species guide.", "Yapraklara doğrudan güneş gelmeyen aydınlık bir yer. Tür rehberiyle karşılaştır.")
        case .moderate: L("Daylight is present but less intense. Observe new growth and compare with species needs.", "Gün ışığı var ancak daha zayıf. Yeni büyümeyi gözlemle ve türün ihtiyaçlarıyla karşılaştır.")
        case .low: L("Very little daylight. Check whether the species can tolerate this location; a brighter spot may be needed.", "Gün ışığı çok az. Türün bu ortamı tolere edip edemediğini kontrol et; daha aydınlık bir yer gerekebilir.")
        }
    }
}


struct GardenStatistics {
    struct Day: Identifiable {
        let date: Date
        var total: Int
        var id: Date { date }
    }
    var days: [Day]
    var waterings = 0
    var otherCare = 0
    var measuredCount = 0
    var liters: Double = 0
    var photos = 0
    var measurements = 0
    var activeCount: Int
    init(plants: [Plant], days count: Int, now: Date = Date(), calendar: Calendar = .current) {
        let count = max(1, min(366, count))
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -(count - 1), to: today) ?? today
        activeCount = plants.filter(\.isActive).count
        var daily: [Date: Int] = [:]
        for plant in plants {
            for event in plant.events where event.date >= start && event.date <= now {
                if event.kind == .watering {
                    waterings += 1
                    if let ml = Double(event.note), ml.isFinite, (0.1...100000).contains(ml) {
                        measuredCount += 1; liters += ml / 1000
                    }
                } else if event.kind == .custom || CarePlan.kinds.contains(event.kind) { otherCare += 1 }
                if event.kind == .measurement { measurements += 1 }
                if event.photo != nil { photos += 1 }
                if event.kind == .watering || event.kind == .custom || CarePlan.kinds.contains(event.kind) {
                    daily[calendar.startOfDay(for: event.date), default: 0] += 1
                }
            }
        }
        days = (0..<count).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            return Day(date: day, total: daily[day, default: 0])
        }
    }
}


enum PlantLabel {
    static func payload(_ id: UUID) -> String { "plantcare://plant/" + id.uuidString }
    static func parse(_ value: String) -> UUID? {
        let prefix = "plantcare://plant/"
        guard value.hasPrefix(prefix) else { return nil }
        let raw = String(value.dropFirst(prefix.count))
        guard raw.count == 36 else { return nil }
        return UUID(uuidString: raw)
    }
}

enum QuickCare {
    static let category = "plantcare.single"
    static let watered = "plantcare.watered"
    static let tomorrow = "plantcare.tomorrow"
    static func eligible(_ plant: Plant, expected: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        plant.sendsReminders && plant.nextCheck == expected && plant.isDue(on: now, calendar: calendar)
    }
}

enum PlantSymptom: String, CaseIterable, Identifiable {
    case yellow, wilt, brownTips, spots, pests, weakGrowth, leafDrop
    var id: String { rawValue }
    var title: String {
        switch self {
        case .yellow: L("Yellow leaves", "Sararan yapraklar")
        case .wilt: L("Wilting", "Solma")
        case .brownTips: L("Brown leaf tips", "Kahverengi yaprak uçları")
        case .spots: L("Leaf spots", "Yaprak lekeleri")
        case .pests: L("Visible pests or webbing", "Görünen zararlılar veya ağlar")
        case .weakGrowth: L("Weak or stretched growth", "Zayıf veya uzayan büyüme")
        case .leafDrop: L("Leaf drop", "Yaprak dökülmesi")
        }
    }
    var symbol: String {
        switch self {
        case .yellow: "leaf.fill"
        case .wilt: "arrow.down"
        case .brownTips: "leaf"
        case .spots: "circle.dotted"
        case .pests: "ladybug"
        case .weakGrowth: "arrow.up.right"
        case .leafDrop: "wind"
        }
    }
    var causes: String {
        switch self {
        case .yellow: L("Excess moisture, inadequate light, nutrient stress or normal aging.", "Fazla nem, yetersiz ışık, besin stresi veya doğal yaşlanma.")
        case .wilt: L("Dry soil, excessive moisture or damaged roots.", "Kuru toprak, aşırı nem veya hasarlı kökler.")
        case .brownTips: L("Dry conditions, accumulated salts or restricted roots.", "Kuru koşullar, birikmiş tuzlar veya sıkışmış kökler.")
        case .spots: L("Sun injury, physical damage, pests or leaf disease.", "Güneş yanığı, fiziksel hasar, zararlılar veya yaprak hastalığı.")
        case .pests: L("Mites, aphids, scale or other insects may be present.", "Akarlar, yaprak bitleri, kabuklu bitler veya başka böcekler olabilir.")
        case .weakGrowth: L("Insufficient light, unsuitable temperature or root stress.", "Yetersiz ışık, uygun olmayan sıcaklık veya kök stresi.")
        case .leafDrop: L("Environmental change, moisture stress or pests.", "Ortam değişikliği, nem stresi veya zararlılar.")
        }
    }
    var checks: [String] {
        switch self {
        case .yellow, .wilt:
            [L("Check moisture below the surface before watering.", "Sulamadan önce yüzeyin altındaki nemi kontrol et."), L("Check drainage and look for soft or dark roots if the problem persists.", "Drenajı kontrol et; sorun sürerse yumuşak veya koyu renkli köklere bak.")]
        case .brownTips:
            [L("Review humidity, watering consistency and fertilizer use.", "Nem, sulama düzeni ve gübre kullanımını gözden geçir."), L("Check whether roots have outgrown the pot.", "Köklerin saksıya sığıp sığmadığını kontrol et.")]
        case .spots, .pests:
            [L("Inspect leaf undersides and stems closely; separate affected plants when pests or spreading spots are suspected.", "Yaprak altlarını ve gövdeleri incele; zararlı veya yayılan leke şüphesinde bitkiyi ayır."), L("Avoid applying pesticides or fertilizers until the cause is clearer.", "Neden netleşmeden ilaç veya gübre uygulama.")]
        case .weakGrowth, .leafDrop:
            [L("Compare the location with the species' light preference.", "Konumu türün ışık tercihiyle karşılaştır."), L("Review recent moves, temperature changes and watering habits.", "Son yer değişikliklerini, sıcaklığı ve sulama alışkanlıklarını gözden geçir.")]
        }
    }
}


struct CustomCareTask: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var interval: Int
    var next: Date
    func isDue(on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: next) <= calendar.startOfDay(for: date)
    }
}
extension Plant {
    mutating func completeCustom(_ id: UUID, on date: Date = Date(), note: String = "", calendar: Calendar = .current) {
        guard var tasks = customTasks, let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        let task = tasks[index]
        events.append(CareEvent(date: date, kind: .custom, userNote: note, customTaskID: id, customTitle: task.title))
        tasks[index].next = calendar.date(byAdding: .day, value: task.interval, to: calendar.startOfDay(for: date)) ?? date
        customTasks = tasks
    }
    mutating func correctEvent(_ event: CareEvent, remove: Bool = false, calendar: Calendar = .current) {
        let previous = events.first(where: { $0.id == event.id })
        let oldLatestWater = events.filter { $0.kind == .watering }.max { $0.date < $1.date }
        if remove { events.removeAll { $0.id == event.id } }
        else if let index = events.firstIndex(where: { $0.id == event.id }) { events[index] = event }
        else { events.append(event) }
        let newLatestWater = events.filter { $0.kind == .watering }.max { $0.date < $1.date }
        if event.kind == .watering || previous?.kind == .watering {
            if oldLatestWater?.id != newLatestWater?.id || oldLatestWater?.date != newLatestWater?.date {
                lastWatered = newLatestWater?.date
                let base = newLatestWater?.date ?? Date()
                nextCheck = calendar.date(byAdding: .day, value: newLatestWater == nil ? 0 : effectiveInterval(on: base, calendar: calendar), to: calendar.startOfDay(for: base)) ?? base
                observedIntervals = []; pendingMoisture = false; explanation = ""
            }
        }
        // Other reminder dates are intentional settings and are not rewritten by journal corrections.
    }
}
enum CareUnits {
    static var american: Bool { UserDefaults.standard.string(forKey: "careUnits") == "us" }
    static func water(_ ml: Double) -> String {
        (american ? ml / 29.5735295625 : ml).formatted(.number.precision(.fractionLength(0...1))) + (american ? " fl oz" : " mL")
    }
    static func height(_ cm: Double) -> String {
        (american ? cm / 2.54 : cm).formatted(.number.precision(.fractionLength(0...1))) + (american ? " in" : " cm")
    }
    static func toML(_ amount: Double, american: Bool) -> Double { american ? amount * 29.5735295625 : amount }
    static func toCM(_ amount: Double, american: Bool) -> Double { american ? amount * 2.54 : amount }
}


enum PlantCategory: String, CaseIterable, Identifiable {
    case indoor, outdoor, succulent, cactus
    var id: String { rawValue }
    var title: String {
        switch self { case .indoor: L("Indoor", "İç mekân"); case .outdoor: L("Outdoor", "Dış mekân"); case .succulent: L("Succulents", "Sukulent"); case .cactus: L("Cacti", "Kaktüs") }
    }
}
extension Species {
    var category: PlantCategory {
        if let value = Self.extraCategories[id], let category = PlantCategory(rawValue: value) { return category }
        if ["mammillaria","epiphyllum","christmas"].contains(id) { return .cactus }
        if ["jade","aloe","echeveria","haworthia","kalanchoe","ponytail"].contains(id) { return .succulent }
        if ["lemon","kumquat","calamondin","hibiscus","basil","thyme","lavender","gardenia","jasmine","geranium","azalea"].contains(id) { return .outdoor }
        return .indoor
    }
    var difficulty: String {
        if ["snake","zz","pothos","spider","castiron","jade"].contains(id) { return L("Generally forgiving", "Genellikle dayanıklı") }
        if ["maidenhair","calathea","maranta","gardenia","alocasia","orchid"].contains(id) { return L("More attentive care", "Daha dikkatli bakım") }
        return L("Variable by conditions", "Koşullara göre değişir")
    }
    var soil: String {
        switch category {
        case .succulent: L("Fast-draining mix; check dryness before watering.", "Hızlı drene olan karışım; sulamadan önce kuruluğu kontrol et.")
        case .cactus: L("Use a species-appropriate draining mix; desert and forest cacti differ.", "Türe uygun geçirgen karışım; çöl ve orman kaktüsleri farklıdır.")
        case .outdoor: L("Choose soil for the species and local climate; ensure drainage.", "Türe ve yerel iklime uygun toprak seç; drenaj sağla.")
        case .indoor: L("Use species-appropriate potting medium and drainage; epiphytes may need specialized mix.", "Türe uygun saksı harcı ve drenaj; epifitler özel karışım isteyebilir.")
        }
    }
    var temperature: String {
        category == .outdoor ? L("Check local frost and heat tolerance for this species.", "Türün yerel don ve sıcaklık dayanımını kontrol et.") : L("Avoid abrupt temperature changes; check species-specific limits.", "Ani sıcaklık değişimlerinden kaçın; türe özel sınırları kontrol et.")
    }
    private static let extraCategories: [String: String] = [
        "extra1": "indoor",
        "extra2": "indoor",
        "extra3": "indoor",
        "extra4": "indoor",
        "extra5": "indoor",
        "extra6": "indoor",
        "extra7": "indoor",
        "extra8": "indoor",
        "extra9": "indoor",
        "extra10": "indoor",
        "extra11": "indoor",
        "extra12": "indoor",
        "extra13": "indoor",
        "extra14": "indoor",
        "extra15": "indoor",
        "extra16": "indoor",
        "extra17": "indoor",
        "extra18": "indoor",
        "extra19": "indoor",
        "extra20": "indoor",
        "extra21": "indoor",
        "extra22": "indoor",
        "extra23": "indoor",
        "extra24": "indoor",
        "extra25": "indoor",
        "extra26": "indoor",
        "extra27": "indoor",
        "extra28": "indoor",
        "extra29": "indoor",
        "extra30": "indoor",
        "extra31": "indoor",
        "extra32": "indoor",
        "extra33": "indoor",
        "extra34": "indoor",
        "extra35": "indoor",
        "extra36": "indoor",
        "extra37": "indoor",
        "extra38": "indoor",
        "extra39": "indoor",
        "extra40": "indoor",
        "extra41": "indoor",
        "extra42": "indoor",
        "extra43": "indoor",
        "extra44": "indoor",
        "extra45": "indoor",
        "extra46": "indoor",
        "extra47": "indoor",
        "extra48": "indoor",
        "extra49": "indoor",
        "extra50": "indoor",
        "extra51": "indoor",
        "extra52": "indoor",
        "extra53": "indoor",
        "extra54": "indoor",
        "extra55": "indoor",
        "extra56": "succulent",
        "extra57": "succulent",
        "extra58": "succulent",
        "extra59": "succulent",
        "extra60": "succulent",
        "extra61": "succulent",
        "extra62": "succulent",
        "extra63": "succulent",
        "extra64": "succulent",
        "extra65": "succulent",
        "extra66": "succulent",
        "extra67": "succulent",
        "extra68": "succulent",
        "extra69": "succulent",
        "extra70": "succulent",
        "extra71": "cactus",
        "extra72": "cactus",
        "extra73": "cactus",
        "extra74": "cactus",
        "extra75": "cactus",
        "extra76": "cactus",
        "extra77": "cactus",
        "extra78": "cactus",
        "extra79": "outdoor",
        "extra80": "outdoor",
        "extra81": "outdoor",
        "extra82": "outdoor",
        "extra83": "outdoor",
        "extra84": "outdoor",
        "extra85": "outdoor",
        "extra86": "outdoor",
        "extra87": "outdoor",
        "extra88": "outdoor",
        "extra89": "outdoor",
        "extra90": "outdoor",
        "extra91": "outdoor",
        "extra92": "outdoor",
        "extra93": "outdoor",
        "extra94": "outdoor",
        "extra95": "outdoor",
        "extra96": "outdoor",
        "extra97": "outdoor",
        "extra98": "outdoor",
        "extra99": "outdoor",
        "extra100": "outdoor",
        "extra101": "outdoor",
        "extra102": "outdoor",
        "extra103": "outdoor",
        "extra104": "outdoor"
    ]
}


enum GardenHealth: String, CaseIterable, Identifiable {
    case unknown, healthy, watching, needsCare
    var id: String { rawValue }
    var title: String {
        switch self {
        case .unknown: L("Not assessed", "Değerlendirilmedi")
        case .healthy: L("Healthy", "Sağlıklı")
        case .watching: L("Watching", "Gözlem altında")
        case .needsCare: L("Needs care", "Bakım gerekli")
        }
    }
    var symbol: String {
        switch self { case .unknown: "questionmark.circle"; case .healthy: "heart.fill"; case .watching: "eye"; case .needsCare: "exclamationmark.circle" }
    }
}
struct GardenActivity: Identifiable {
    let plant: Plant
    let event: CareEvent
    var id: UUID { event.id }
}
struct GardenInsights {
    struct Bucket: Identifiable {
        let date: Date
        var count: Int = 0
        var ml: Double = 0
        var id: Date { date }
    }
    struct Group: Identifiable {
        let title: String
        let count: Int
        var id: String { title }
    }
    let activities: [GardenActivity]
    let buckets: [Bucket]
    let groups: [Group]
    let rooms: [Group]
    let waterings: Int
    let waterML: Double
    let measured: Int
    let photos: Int
    let active: Int
    let monthly: Int
    init(plants: [Plant], period: Int, now: Date = Date(), calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let month = calendar.dateInterval(of: .month, for: now)?.start ?? today
        let start = period > 0 ? (calendar.date(byAdding: .day, value: -(period - 1), to: today) ?? today) : Date.distantPast
        let all = plants.flatMap { p in p.events.filter { $0.date <= now }.map { GardenActivity(plant: p, event: $0) } }
        func isCare(_ event: CareEvent) -> Bool { event.kind == .watering || event.kind == .custom || CarePlan.kinds.contains(event.kind) }
        func ml(_ event: CareEvent) -> Double? {
            guard event.kind == .watering, let amount = Double(event.note), amount.isFinite, (0.1...100000).contains(amount) else { return nil }
            return amount
        }
        let scoped = all.filter { $0.event.date >= start }
        let care = scoped.filter { isCare($0.event) }
        activities = scoped.sorted { $0.event.date > $1.event.date }
        waterings = care.filter { $0.event.kind == .watering }.count
        let amounts = care.compactMap { ml($0.event) }
        measured = amounts.count; waterML = amounts.reduce(0,+)
        photos = scoped.filter { $0.event.photo != nil }.count
        let live = plants.filter(\.isActive)
        active = live.count
        monthly = all.filter { $0.event.date >= month && isCare($0.event) }.count
        groups = Dictionary(grouping: care, by: { $0.event.kind }).map { Group(title: $0.key.title, count: $0.value.count) }.sorted { $0.count > $1.count }
        rooms = Dictionary(grouping: live, by: { $0.room.isEmpty ? L("No room", "Oda belirtilmedi") : $0.room }).map { Group(title: $0.key, count: $0.value.count) }.sorted { $0.count > $1.count }
        var byDate: [Date: Bucket] = [:]
        if period > 0 {
            for i in 0..<period {
                if let d = calendar.date(byAdding: .day, value: i, to: start) { byDate[d] = Bucket(date: d) }
            }
        }
        for entry in care {
            let day = period == 0 ? (calendar.dateInterval(of: .month, for: entry.event.date)?.start ?? calendar.startOfDay(for: entry.event.date)) : calendar.startOfDay(for: entry.event.date)
            var bucket = byDate[day] ?? Bucket(date: day)
            bucket.count += 1; bucket.ml += ml(entry.event) ?? 0
            byDate[day] = bucket
        }
        buckets = byDate.values.sorted { $0.date < $1.date }
    }
}
extension CareUnits {
    static func volume(_ ml: Double) -> String {
        american ? (ml / 3785.411784).formatted(.number.precision(.fractionLength(0...2))) + " gal" : (ml / 1000).formatted(.number.precision(.fractionLength(0...2))) + " L"
    }
    static func temperature(_ c: Double) -> String {
        (american ? c * 1.8 + 32 : c).formatted(.number.precision(.fractionLength(0...0))) + (american ? " °F" : " °C")
    }
}
extension Species {
    // RHS sources are documented in docs/CARE-SOURCES.md. Only these entries have a specific source.
    var verifiedSoil: String? {
        switch id {
        case "monstera": L("A draining, mildly acidic to neutral potting mix; let it approach dryness before watering.", "Geçirgen, hafif asidik veya nötr saksı harcı; sulamadan önce kuruluğa yaklaşmasını bekle.")
        case "orchid": L("Open orchid bark mix rather than ordinary potting soil.", "Normal saksı toprağı yerine havadar orkide kabuğu karışımı.")
        default: nil
        }
    }
    var verifiedTemperature: String? {
        let minimum: Double
        switch id {
        case "peace","philodendron","snake","rex": minimum = 13
        case "calathea","maranta": minimum = 15
        case "orchid": minimum = 18
        default: return nil
        }
        return L("Outdoor summer nights: keep above ", "Yazın dış mekânda gece sıcaklığı şu değerin üzerinde olsun: ") + CareUnits.temperature(minimum)
    }
}


enum GardenExport {
    static func field(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let safe = ["=", "+", "-", "@", "\t", "\r", "\n"].contains(where: { trimmed.hasPrefix($0) || value.hasPrefix($0) }) ? "'" + value : value
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
    static func csv(_ plants: [Plant]) -> String {
        let iso = ISO8601DateFormatter()
        var rows = [["plant_id","plant","species","room","state","care_date","care_type","water_ml","height_cm","note"].map(field).joined(separator: ",")]
        for p in plants where !p.isDemo {
            let base = [p.id.uuidString,p.name,p.species,p.room,p.isActive ? "active" : p.wished == true ? "wishlist" : "archived"]
            if p.events.isEmpty { rows.append((base + ["","","","",""]).map(field).joined(separator: ",")) }
            for e in p.events.sorted(by: { $0.date > $1.date }) {
                rows.append((base + [iso.string(from: e.date),e.customTitle ?? e.kind.rawValue,e.kind == .watering ? e.note : "",e.kind == .measurement ? e.note : "",e.userNote ?? ""]).map(field).joined(separator: ","))
            }
        }
        return "\u{FEFF}" + rows.joined(separator: "\r\n")
    }
}
enum GardenHistoryFilter {
    static func events(_ events: [CareEvent], kind: CareKind?, period: Int, now: Date = Date(), calendar: Calendar = .current) -> [CareEvent] {
        let start = period > 0 ? calendar.date(byAdding: .day, value: -(period - 1), to: calendar.startOfDay(for: now)) ?? now : Date.distantPast
        return events.filter { $0.date >= start && $0.date <= now && (kind == nil || $0.kind == kind) }.sorted { $0.date > $1.date }
    }
}
extension Species {
    var careProfile: String {
        if ["epiphyllum","christmas","extra76","extra77","extra78"].contains(id) { return "forestCactus" }
        if ["orchid","extra40","extra41","extra42"].contains(id) { return "epiphyticOrchid" }
        if id == "extra39" { return "terrestrialOrchid" }
        if ["extra26","extra28","extra29","birdsnest"].contains(id) { return "epiphyticFern" }
        if ["boston","maidenhair","extra25","extra27"].contains(id) { return "fern" }
        if ["calathea","maranta","extra52","extra53","extra54","extra55","fittonia"].contains(id) { return "humidity" }
        if ["extra43","extra44","extra45","extra46"].contains(id) { return "bromeliad" }
        if scientific.hasPrefix("Tillandsia") { return "airPlant" }
        if ["extra65","extra66"].contains(id) { return "livingStone" }
        if category == .cactus || category == .succulent { return "dry" }
        if category == .outdoor { return "outdoor" }
        return "foliage"
    }
    var sourceURL: String {
        switch careProfile {
        case "forestCactus","dry","livingStone": "https://www.rhs.org.uk/plants/types/cacti-succulents/houseplants/growing-guide"
        case "epiphyticFern": "https://www.rhs.org.uk/plants/epiphytic-ferns/how-to-grow-epiphytic-ferns"
        case "airPlant": "https://www.rhs.org.uk/plants/types/houseplants/air-plants"
        case "outdoor": "https://www.rhs.org.uk/plants/search-form"
        default: "https://www.rhs.org.uk/plants/types/houseplants/growing-guide"
        }
    }
    var refinedSoil: String {
        switch careProfile {
        case "forestCactus": L("Open, draining organic mix; avoid prolonged complete dryness.", "Havadar, geçirgen organik harç; uzun süre tamamen kuru bırakma.")
        case "epiphyticOrchid": L("Airy orchid bark mix; do not pack roots in ordinary soil.", "Havadar orkide kabuğu harcı; kökleri normal toprakta sıkıştırma.")
        case "terrestrialOrchid": L("Airy organic mix with drainage.", "Havadar, organik ve geçirgen karışım.")
        case "epiphyticFern": L("Open organic growing medium with excellent drainage.", "Havadar, organik ve iyi drene olan yetiştirme ortamı.")
        case "fern","humidity": L("Moisture-retentive but airy mix; avoid standing water.", "Nem tutan ama havadar harç; su birikmesinden kaçın.")
        case "airPlant": L("No potting soil. Allow airflow and dry after watering.", "Saksı toprağı gerekmez. Hava akımı sağlayıp sulama sonrası kurut.")
        case "livingStone": L("Gritty mineral-rich medium; seasonal watering needs differ.", "Geçirgen, mineral ağırlıklı harç; mevsimsel sulama ihtiyacı değişir.")
        case "bromeliad": L("Airy, free-draining medium appropriate to the growth habit.", "Büyüme biçimine uygun, havadar ve geçirgen ortam.")
        default: verifiedSoil ?? soil
        }
    }
    var refinedLight: String { careProfile == "forestCactus" ? L("Filtered light; avoid strong midday sun.", "Filtreli ışık; güçlü öğle güneşinden kaçın.") : light }
    var refinedHumidity: String {
        switch careProfile {
        case "forestCactus","fern","epiphyticFern","humidity","epiphyticOrchid","terrestrialOrchid": L("Maintain humidity with ventilation; avoid stagnant wet foliage.", "Havalandırmayla birlikte nemi koru; yaprakların sürekli ıslak kalmasını önle.")
        case "dry","livingStone": L("Good airflow; avoid persistently humid, stagnant conditions.", "İyi hava akımı; sürekli nemli ve havasız ortamdan kaçın.")
        default: humidity
        }
    }
    var refinedTemperature: String {
        if careProfile == "airPlant" { return L("Keep above ", "Şu sıcaklığın üzerinde tut: ") + CareUnits.temperature(12) }
        return verifiedTemperature ?? temperature
    }
}


// One shared plan drives both the visible preview and the actual storage transaction.
struct GardenRestorePlan {
    let incoming: [Plant]
    let retained: [Plant]
    let newCount: Int
    let matchingCount: Int
    init(backup: GardenBackup, existing: [Plant], replace: Bool = false, updateExisting: Bool = false) {
        let real = backup.removingDemoRecords().plants
        let oldIDs = Set(existing.map(\.id))
        let incomingIDs = Set(real.map(\.id))
        newCount = real.filter { !oldIDs.contains($0.id) }.count
        matchingCount = real.count - newCount
        incoming = replace || updateExisting ? real : real.filter { !oldIDs.contains($0.id) }
        if replace { retained = [] }
        else if updateExisting { retained = existing.filter { !incomingIDs.contains($0.id) } }
        else { retained = existing }
    }
}
