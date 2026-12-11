import SwiftUI
import UIKit
import UserNotifications

@MainActor final class PlantStore: ObservableObject {
    @Published private(set) var plants: [Plant] = []
    @Published var errorMessage: String?
    private let folder: URL
    private var file: URL { folder.appendingPathComponent("plants.json") }
    private var loadFailed = false
    init() {
        folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PlantCare", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                plants = try JSONDecoder().decode([Plant].self, from: Data(contentsOf: file))
            }
        } catch { loadFailed = true; errorMessage = L("Could not load your plants. Original data has been preserved.", "Bitkiler yüklenemedi. Orijinal veriler korundu.") }
    }
    var due: [Plant] { plants.filter { $0.isDue() }.sorted { $0.nextCheck < $1.nextCheck } }
    func plant(_ id: UUID) -> Plant? { plants.first { $0.id == id } }
    @discardableResult private func commit(_ updated: [Plant]) -> Bool {
        guard !loadFailed else { errorMessage = L("Storage is unavailable.", "Depolama kullanılamıyor."); return false }
        do {
            try JSONEncoder().encode(updated).write(to: file, options: .atomic)
            plants = updated
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            refreshNotifications()
            return true
        } catch { errorMessage = L("Changes could not be saved.", "Değişiklikler kaydedilemedi."); return false }
    }
    @discardableResult func save(_ plant: Plant) -> Bool {
        var updated = plants
        if let i = updated.firstIndex(where: { $0.id == plant.id }) { updated[i] = plant } else { updated.append(plant) }
        return commit(updated)
    }
    func waterSelected(_ ids: Set<UUID>) -> Bool {
        var updated = plants; let now = Date()
        for i in updated.indices where ids.contains(updated[i].id) { updated[i].water(on: now) }
        return commit(updated)
    }
    func remove(_ id: UUID) {
        guard let old = plant(id), commit(plants.filter { $0.id != id }) else { return }
        let files = Set(([old.photo] + old.events.map(\.photo)).compactMap { $0 })
        for name in files { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
    }
    func water(_ id: UUID) { guard var p = plant(id) else { return }; p.water(); save(p) }
    func postpone(_ id: UUID, days: Int, moist: Bool) { guard var p = plant(id) else { return }; p.postpone(days: days, moist: moist); save(p) }
    func care(_ id: UUID, kind: CareKind) { guard var p = plant(id) else { return }; p.events.append(.init(date: Date(), kind: kind)); save(p) }
    func move(from: IndexSet, to: Int) { var updated = plants; updated.move(fromOffsets: from, toOffset: to); commit(updated) }
    func storePhoto(_ data: Data) -> String? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let factor = min(1, 1200 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let result = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpg = result.jpegData(compressionQuality: 0.82) else { return nil }
        let name = UUID().uuidString + ".jpg"
        do { try jpg.write(to: folder.appendingPathComponent(name), options: .atomic); return name }
        catch { errorMessage = L("Photo could not be saved.", "Fotoğraf kaydedilemedi."); return nil }
    }
    func image(_ name: String?) -> UIImage? { guard let name else { return nil }; return UIImage(contentsOfFile: folder.appendingPathComponent(name).path) }
    func addJournalPhoto(_ id: UUID, data: Data) {
        guard var p = plant(id), let name = storePhoto(data) else { return }
        p.events.append(.init(date: Date(), kind: .photo, photo: name)); save(p)
    }
    private var notificationTask: Task<Void, Never>?
    func refreshNotifications() {
        notificationTask?.cancel()
        let snapshot = plants
        notificationTask = Task { await Reminders.refresh(plants: snapshot) }
    }
}

@MainActor enum Reminders {
    static func enable() async -> Bool { (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false }
    static func refresh(plants: [Plant]) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard !Task.isCancelled else { return }
        let requests = await center.pendingNotificationRequests()
        guard !Task.isCancelled else { return }
        center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier).filter { $0.hasPrefix("plantcare.") })
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional || settings.authorizationStatus == .ephemeral else { return }
        guard UserDefaults.standard.bool(forKey: "remindersEnabled") else { return }
        let cal = Calendar.current, now = Date()
        let hour = UserDefaults.standard.object(forKey: "reminderHour") as? Int ?? 9
        let today = cal.startOfDay(for: now)
        let todayReminder = cal.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? today
        let firstDay = todayReminder > now ? today : (cal.date(byAdding: .day, value: 1, to: today) ?? today)
        let groups = Dictionary(grouping: plants) { max(cal.startOfDay(for: $0.nextCheck), firstDay) }
        for day in groups.keys.sorted().prefix(60) {
            guard !Task.isCancelled, let group = groups[day] else { return }
            var parts = cal.dateComponents([.year,.month,.day], from: day); parts.hour = hour; parts.minute = 0
            let content = UNMutableNotificationContent()
            content.title = L("Time to check your plants", "Bitkilerini kontrol etme zamanı")
            content.body = group.count == 1 ? L("Check the soil of \(group[0].name) before watering.", "Sulamadan önce \(group[0].name) bitkisinin toprağını kontrol et.") : L("\(group.count) plants need a soil check. Water only if needed.", "\(group.count) bitkinin toprağını kontrol et. Yalnızca ihtiyaç varsa sula.")
            content.sound = .default
            let request = UNNotificationRequest(identifier: "plantcare.\(Int(day.timeIntervalSince1970))", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            do { try await center.add(request) } catch { /* iOS may deny or limit delivery. */ }
        }
    }
}
