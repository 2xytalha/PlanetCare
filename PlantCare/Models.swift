import Foundation

enum CareKind: String, Codable, CaseIterable, Identifiable {
    case watering, fertilizing, pruning, moisture, photo, repotting, cleaning, rotating, measurement
    var id: String { rawValue }
    var symbol: String {
        switch self { case .watering: "drop.fill"; case .fertilizing: "leaf.fill"; case .pruning: "scissors"; case .moisture: "humidity"; case .photo: "camera"; case .repotting: "arrow.triangle.2.circlepath"; case .cleaning: "sparkles"; case .rotating: "arrow.clockwise"; case .measurement: "ruler" }
    }
    var title: String {
        switch self { case .watering: L("Watered", "Sulandı"); case .fertilizing: L("Fertilized", "Gübrelendi"); case .pruning: L("Pruned", "Budandı"); case .moisture: L("Soil still moist", "Toprak hâlâ nemli"); case .photo: L("Photo added", "Fotoğraf eklendi"); case .repotting: L("Repotted", "Saksı değişti"); case .cleaning: L("Leaves cleaned", "Yapraklar temizlendi"); case .rotating: L("Rotated", "Döndürüldü"); case .measurement: L("Height measured", "Boy ölçüldü") }
    }
}
struct CareEvent: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var kind: CareKind
    var note: String = ""
    var photo: String? = nil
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
    var isActive: Bool { archivedAt == nil && wished != true }
    var isDemo: Bool { demo == true }
    mutating func activate(on date: Date = Date()) {
        archivedAt = nil; archiveReason = nil; wished = false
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
        isActive && calendar.startOfDay(for: nextCheck) <= calendar.startOfDay(for: date)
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
        .init(id: "maranta", en: "Prayer plant", tr: "Maranta", scientific: "Maranta leuconeura", lightEN: "Medium to bright indirect light", lightTR: "Orta veya parlak dolaylı ışık", checkDays: 4)
    ]
}
func L(_ en: String, _ tr: String) -> String {
    (Locale.preferredLanguages.first ?? "en").hasPrefix("tr") ? tr : en
}


enum BackupError: Error { case unsupported, invalidData, tooLarge, missingPhoto }
struct GardenBackup: Codable {
    var version = 1
    var exportedAt = Date()
    var plants: [Plant]
    var photos: [String: Data]
    static let maxBytes = 100 * 1024 * 1024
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
                  plans.allSatisfy({ CarePlan.kinds.contains($0.kind) && (1...730).contains($0.interval) })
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
            if calendar.startOfDay(for: p.nextCheck) <= end {
                items.append((max(today, calendar.startOfDay(for: p.nextCheck)), L("Check soil", "Toprağı kontrol et")))
            }
            for plan in p.carePlans ?? [] where calendar.startOfDay(for: plan.next) <= end {
                items.append((max(today, calendar.startOfDay(for: plan.next)), plan.title))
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
#if PLANTCARE_DEMO_TOOLS
enum DemoGarden {
    static func make(now: Date = Date(), calendar: Calendar = .current) -> [Plant] {
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now }
        let examples: [(String,String,String,Int,Int)] = [
            ("Monstera","monstera",L("Living room","Salon"),7,-2),
            ("Pothos","pothos",L("Office","Çalışma odası"),7,0),
            ("Zamia","zz",L("Bedroom","Yatak odası"),14,3),
            ("Orchid","orchid",L("Living room","Salon"),7,1),
            ("Snake plant","snake",L("Bedroom","Yatak odası"),14,7),
            ("Boston fern","boston",L("Bathroom","Banyo"),4,0),
            ("Aloe","aloe",L("Balcony","Balkon"),14,5),
            ("Peace lily","peace",L("Office","Çalışma odası"),4,-1)
        ]
        var plants: [Plant] = []
        for (index, example) in examples.enumerated() {
            let species = Species.all.first { $0.id == example.1 }
            var plant = Plant(name: "TEST · " + (species?.name ?? example.0))
            plant.demo = true
            plant.species = species?.scientific ?? ""
            plant.room = example.2
            plant.pot = L("Pot with drainage", "Drenajlı saksı")
            plant.notes = L("Synthetic demo record. Not actual plant care advice.", "Yapay test kaydı. Gerçek bitki bakım önerisi değildir.")
            plant.interval = example.3
            plant.createdAt = day(-180)
            for offset in stride(from: -175 + index, through: -example.3, by: example.3) {
                plant.water(on: day(offset), calendar: calendar, milliliters: Double(100 + index * 25))
            }
            for step in 0..<6 {
                plant.recordCare(.measurement, on: day(-150 + step * 30), note: String(18.0 + Double(index * 3 + step * 2)), calendar: calendar)
            }
            for offset in [-90,-60,-30] {
                plant.recordCare(.fertilizing, on: day(offset), calendar: calendar)
            }
            plant.nextCheck = day(example.4)
            plant.carePlans = [
                CarePlan(kind: .fertilizing, interval: 30, next: day(index - 2)),
                CarePlan(kind: .cleaning, interval: 14, next: day(index + 2)),
                CarePlan(kind: .repotting, interval: 365, next: day(40 + index))
            ]
            plant.lightObservation = index % 3 == 0 ? "brightIndirect" : "moderate"
            plants.append(plant)
        }
        var wish = Plant(name: "TEST · " + L("Wishlist Calathea","İstek listesi Dua çiçeği"))
        wish.species = "Goeppertia spp."; wish.wished = true; wish.demo = true; plants.append(wish)
        var archived = Plant(name: "TEST · " + L("Archived cactus","Arşivlenen kaktüs"))
        archived.demo = true; archived.archivedAt = day(-10); archived.createdAt = day(-180)
        archived.archiveReason = L("Synthetic memorial record","Yapay anı kaydı"); plants.append(archived)
        return plants
    }
}
#endif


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
                } else if CarePlan.kinds.contains(event.kind) { otherCare += 1 }
                if event.kind == .measurement { measurements += 1 }
                if event.photo != nil { photos += 1 }
                if event.kind == .watering || CarePlan.kinds.contains(event.kind) {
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
        plant.isActive && !plant.isDemo && plant.nextCheck == expected && plant.isDue(on: now, calendar: calendar)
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
