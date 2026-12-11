import SwiftUI
import UIKit
import PhotosUI

@main struct PlantCareApp: App {
    @StateObject private var store = PlantStore()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance = "system"
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
                .onChange(of: scenePhase, initial: true) { _, phase in if phase == .active { store.refreshNotifications() } }
        }
    }
}
let leaf = Color(red: 0.22, green: 0.40, blue: 0.28)
struct RootView: View {
    @EnvironmentObject var store: PlantStore
    var body: some View {
        TabView {
            TodayView().tabItem { Label(L("Today", "Bugün"), systemImage: "sun.max") }
            CollectionView().tabItem { Label(L("My plants", "Bitkilerim"), systemImage: "leaf") }
            ScheduleView().tabItem { Label(L("Calendar", "Takvim"), systemImage: "calendar") }
            SettingsView().tabItem { Label(L("Settings", "Ayarlar"), systemImage: "gearshape") }
        }
        .tint(leaf)
        .alert(L("Something went wrong", "Bir sorun oluştu"), isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) { Button("OK") { store.errorMessage = nil } } message: { Text(store.errorMessage ?? "") }
    }
}
struct PlantThumb: View {
    @EnvironmentObject var store: PlantStore
    let photo: String?
    var size: CGFloat = 60
    var body: some View {
        Group {
            if let img = store.image(photo) { Image(uiImage: img).resizable().scaledToFill() }
            else { ZStack { RoundedRectangle(cornerRadius: 14).fill(leaf.opacity(0.13)); Image(systemName: "leaf.fill").font(.system(size: size * 0.35)).foregroundStyle(leaf) } }
        }.frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
struct PlantRow: View {
    let plant: Plant
    var body: some View {
        HStack(spacing: 12) {
            PlantThumb(photo: plant.photo)
            VStack(alignment: .leading, spacing: 5) {
                Text(plant.name).font(.headline)
                Text(plant.room.isEmpty ? L("No room", "Oda belirtilmedi") : plant.room).font(.subheadline).foregroundStyle(.secondary)
                Text(plant.isDue() ? L("Check the soil", "Toprağını kontrol et") : plant.nextCheck.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(plant.isDue() ? Color.orange : leaf)
            }
            Spacer()
        }.padding(.vertical, 4)
    }
}
struct TodayView: View {
    @EnvironmentObject var store: PlantStore
    @State private var add = false
    @State private var selected: Plant?
    @State private var bulk = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.subheadline).foregroundStyle(.secondary)
                        Text(L("A little care goes a long way.", "Biraz ilgi, çokça yaşam.")).font(.system(.largeTitle, design: .serif, weight: .semibold))
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading) {
                                Text("\(store.due.count)").font(.system(size: 52, weight: .medium, design: .rounded)).contentTransition(.numericText())
                                Text(L("Soil checks due", "Toprak kontrolü bekliyor")).font(.subheadline)
                            }
                            Spacer()
                            Image(systemName: "drop.leaf").font(.system(size: 58, weight: .ultraLight)).accessibilityHidden(true)
                        }.padding(22).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(.white).background(leaf, in: RoundedRectangle(cornerRadius: 24))
                    }
                    Text(L("Your care round", "Bakım turun")).font(.title2.bold())
                    if store.due.isEmpty {
                        ContentUnavailableView(L("All caught up", "Her şey yolunda"), systemImage: "leaf", description: Text(store.plants.isEmpty ? L("Add your first plant to get started.", "Başlamak için ilk bitkini ekle.") : L("No soil checks due today.", "Bugün toprak kontrolü gerekmiyor.")))
                    } else {
                        Button { bulk = true } label: { Label(L("Log checked plants", "Kontrol edilenleri kaydet"), systemImage: "checklist") }.buttonStyle(.bordered)
                        ForEach(store.due) { p in
                            Button { selected = p } label: { PlantRow(plant: p).padding(12).background(.background, in: RoundedRectangle(cornerRadius: 18)) }.buttonStyle(.plain)
                        }
                    }
                    Button { add = true } label: { Label(L("Add a plant", "Bitki ekle"), systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 10) }.buttonStyle(.borderedProminent)
                }.padding(20)
            }.background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(L("Today", "Bugün")).navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $add) { PlantEditor(plant: nil) }
            .sheet(isPresented: $bulk) { BulkCareView() }
            .sheet(item: $selected) { p in NavigationStack { PlantDetail(id: p.id).toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Done", "Bitti")) { selected = nil } } } } }
        }
    }
}
struct CollectionView: View {
    @EnvironmentObject var store: PlantStore
    @State private var add = false
    @State private var query = ""
    @State private var room: String? = nil
    private var rooms: [String] { Array(Set(store.plants.map(\.room).filter { !$0.isEmpty })).sorted() }
    private var filtered: [Plant] { store.plants.filter { p in (room == nil || p.room == room) && (query.isEmpty || [p.name,p.species,p.room].contains { $0.localizedCaseInsensitiveContains(query) }) } }
    var body: some View {
        NavigationStack {
            List {
                if !rooms.isEmpty {
                    Picker(L("Room", "Oda"), selection: $room) {
                        Text(L("All rooms", "Tüm odalar")).tag(String?.none)
                        ForEach(rooms, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                }
                if filtered.isEmpty { ContentUnavailableView(L("No plants", "Bitki bulunamadı"), systemImage: "leaf", description: Text(L("Add a plant or change your filters.", "Bitki ekle veya filtreleri değiştir."))) }
                ForEach(filtered) { p in NavigationLink { PlantDetail(id: p.id) } label: { PlantRow(plant: p) } }
                    .onMove(perform: room == nil && query.isEmpty ? { store.move(from: $0, to: $1) } : nil)
            }.navigationTitle(L("My plants", "Bitkilerim"))
                .searchable(text: $query, prompt: L("Search plants", "Bitki ara"))
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { if room == nil && query.isEmpty { EditButton() } }
                    ToolbarItem(placement: .topBarTrailing) { Button { add = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.accessibilityLabel(L("Add plant", "Bitki ekle")) }
                }.sheet(isPresented: $add) { PlantEditor(plant: nil) }
        }
    }
}
struct PlantEditor: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    @State private var draft: Plant
    @State private var desiredInterval: Int
    @State private var desiredAdaptive: Bool
    @State private var item: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var loading = false
    @State private var library = false
    let editing: Bool
    init(plant: Plant?) {
        let p = plant ?? Plant(name: "")
        _draft = State(initialValue: p); _desiredInterval = State(initialValue: p.interval); _desiredAdaptive = State(initialValue: p.adaptive); editing = plant != nil
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $item, matching: .images) {
                        HStack {
                            if let photoData, let img = UIImage(data: photoData) { Image(uiImage: img).resizable().scaledToFill().frame(width: 70, height: 70).clipped().clipShape(RoundedRectangle(cornerRadius: 12)) }
                            else { PlantThumb(photo: draft.photo, size: 70) }
                            Text(L("Choose a photo", "Fotoğraf seç"))
                        }
                    }
                    TextField(L("Plant name", "Bitki adı"), text: $draft.name)
                    TextField(L("Species (optional)", "Tür (isteğe bağlı)"), text: $draft.species)
                    Button(L("Choose from library", "Kütüphaneden seç")) { library = true }
                    TextField(L("Room", "Oda"), text: $draft.room)
                    TextField(L("Pot / drainage", "Saksı / drenaj"), text: $draft.pot)
                }
                Section(L("Watering schedule", "Sulama planı")) {
                    Stepper(L("Check every \(desiredInterval) days", "Her \(desiredInterval) günde kontrol et"), value: $desiredInterval, in: 1...90)
                    Toggle(L("Learn from moisture feedback", "Nem geri bildiriminden öğren"), isOn: $desiredAdaptive)
                    if !editing { DatePicker(L("First soil check", "İlk toprak kontrolü"), selection: $draft.nextCheck, in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date) }
                    Text(L("A check date is not a watering instruction.", "Kontrol tarihi, sulama talimatı değildir.")).font(.caption).foregroundStyle(.secondary)
                }
                Section(L("Notes", "Notlar")) { TextField(L("Care notes", "Bakım notları"), text: $draft.notes, axis: .vertical).lineLimit(3...6) }
            }.navigationTitle(editing ? L("Edit plant", "Bitkiyi düzenle") : L("New plant", "Yeni bitki"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button(L("Save", "Kaydet")) {
                        if let photoData { guard let name = store.storePhoto(photoData) else { return }; draft.photo = name }
                        draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines); draft.room = draft.room.trimmingCharacters(in: .whitespacesAndNewlines)
                        draft.changeSchedule(interval: desiredInterval, adaptive: desiredAdaptive); if store.save(draft) { dismiss() }
                    }.disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loading) }
                }
                .task(id: item) { guard let item else { return }; loading = true; defer { loading = false }; if let data = try? await item.loadTransferable(type: Data.self), !Task.isCancelled { photoData = data } }
                .sheet(isPresented: $library) { NavigationStack { LibraryView { species in draft.species = species.scientific; if draft.name.isEmpty { draft.name = species.name }; desiredInterval = species.checkDays; library = false }.toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { library = false } } } } }
        }
    }
}
struct PlantDetail: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    let id: UUID
    @State private var edit = false
    @State private var wet = false
    @State private var confirmWater = false
    @State private var delete = false
    @State private var journalItem: PhotosPickerItem?
    var body: some View {
        Group {
            if let p = store.plant(id) {
                List {
                    Section {
                        HStack(spacing: 16) {
                            PlantThumb(photo: p.photo, size: 100)
                            VStack(alignment: .leading, spacing: 7) {
                                Text(p.name).font(.title2.bold())
                                if !p.species.isEmpty { Text(p.species).font(.subheadline).italic() }
                                if !p.room.isEmpty { Label(p.room, systemImage: "house") }
                                if !p.pot.isEmpty { Text(p.pot).font(.caption) }
                            }.foregroundStyle(.primary)
                        }
                        if !p.notes.isEmpty { Text(p.notes).font(.subheadline) }
                    }
                    Section(L("Watering", "Sulama")) {
                        LabeledContent(L("Next soil check", "Sonraki toprak kontrolü"), value: p.nextCheck.formatted(date: .abbreviated, time: .omitted))
                        LabeledContent(L("Last watered", "Son sulama"), value: p.lastWatered?.formatted(date: .abbreviated, time: .omitted) ?? L("Not recorded", "Kayıt yok"))
                        LabeledContent(L("Check interval", "Kontrol aralığı"), value: L("\(p.interval) days", "\(p.interval) gün"))
                        if !p.explanation.isEmpty { Text(p.explanation == "observedAdjusted" ? L("Adjusted from observed watering intervals after moist-soil feedback.", "Nem geri bildirimi sonrası ölçülen sulama aralıklarına göre güncellendi.") : L("Recent observations support your current interval.", "Son gözlemler mevcut kontrol aralığını destekliyor.")).font(.caption).foregroundStyle(.secondary) }
                        Button { confirmWater = true } label: { Label(L("I watered it", "Suladım"), systemImage: "drop.fill") }
                        Button { wet = true } label: { Label(L("Soil is still moist", "Toprak hâlâ nemli"), systemImage: "humidity") }
                        Button { store.postpone(id, days: 1, moist: false) } label: { Label(L("Remind me tomorrow", "Yarın hatırlat"), systemImage: "clock") }
                    }
                    Section(L("Other care", "Diğer bakım")) {
                        Button { store.care(id, kind: .fertilizing) } label: { Label(L("Log fertilizing", "Gübreleme kaydet"), systemImage: "leaf.fill") }
                        Button { store.care(id, kind: .pruning) } label: { Label(L("Log pruning", "Budama kaydet"), systemImage: "scissors") }
                        PhotosPicker(selection: $journalItem, matching: .images) { Label(L("Add journal photo", "Günlüğe fotoğraf ekle"), systemImage: "camera") }
                    }
                    Section(L("Care journal", "Bakım günlüğü")) {
                        if p.events.isEmpty { Text(L("No care recorded yet.", "Henüz bakım kaydı yok.")).foregroundStyle(.secondary) }
                        ForEach(p.events.sorted { $0.date > $1.date }) { event in
                            HStack(spacing: 12) {
                                if event.photo != nil { PlantThumb(photo: event.photo) } else { Image(systemName: event.kind.symbol).foregroundStyle(leaf).frame(width: 30) }
                                VStack(alignment: .leading) {
                                    Text(event.kind.title)
                                    Text(event.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                                    if event.kind == .moisture { Text(L("Check postponed by \(event.note) days", "Kontrol \(event.note) gün ertelendi")).font(.caption) }
                                }
                            }
                        }
                    }
                    Section { Button(L("Delete plant", "Bitkiyi sil"), role: .destructive) { delete = true } }
                }.navigationTitle(p.name).navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("Edit", "Düzenle")) { edit = true } } }
                    .sheet(isPresented: $edit) { PlantEditor(plant: p) }
                    .confirmationDialog(L("When should we check again?", "Ne zaman tekrar kontrol edelim?"), isPresented: $wet, titleVisibility: .visible) {
                        ForEach([2,4,7], id: \.self) { days in Button(L("In \(days) days", "\(days) gün sonra")) { store.postpone(id, days: days, moist: true) } }
                    }
                    .confirmationDialog(L("Have you already watered this plant?", "Bu bitkiyi suladın mı?"), isPresented: $confirmWater, titleVisibility: .visible) { Button(L("Yes, record watering", "Evet, sulamayı kaydet")) { store.water(id) } } message: { Text(L("Only water when the plant needs it.", "Yalnızca bitki ihtiyaç duyduğunda sula.")) }
                    .alert(L("Delete this plant and its history?", "Bitki ve bakım geçmişi silinsin mi?"), isPresented: $delete) { Button(L("Delete", "Sil"), role: .destructive) { store.remove(id); dismiss() }; Button(L("Cancel", "İptal"), role: .cancel) {} }
                    .task(id: journalItem) { if let item = journalItem, let data = try? await item.loadTransferable(type: Data.self), !Task.isCancelled { store.addJournalPhoto(id, data: data); journalItem = nil } }
            } else { ContentUnavailableView(L("Plant unavailable", "Bitki bulunamadı"), systemImage: "leaf") }
        }
    }
}
struct ScheduleView: View {
    @EnvironmentObject var store: PlantStore
    @State private var date = Date()
    private var planned: [Plant] { store.plants.filter { Calendar.current.isDate($0.nextCheck, inSameDayAs: date) || (Calendar.current.isDateInToday(date) && $0.isDue()) } }
    private struct Entry: Identifiable { let plant: Plant; let event: CareEvent; var id: UUID { event.id } }
    private var history: [Entry] { store.plants.flatMap { p in p.events.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }.map { Entry(plant: p, event: $0) } }.sorted { $0.event.date > $1.event.date } }
    var body: some View {
        NavigationStack {
            List {
                DatePicker(L("Date", "Tarih"), selection: $date, displayedComponents: .date).datePickerStyle(.graphical)
                Section(L("Scheduled soil checks", "Planlanan toprak kontrolleri")) {
                    if planned.isEmpty { Text(L("No scheduled checks", "Planlanan kontrol yok")).foregroundStyle(.secondary) }
                    ForEach(planned) { p in NavigationLink { PlantDetail(id: p.id) } label: { PlantRow(plant: p) } }
                }
                Section(L("Care history", "Bakım geçmişi")) {
                    if history.isEmpty { Text(L("No recorded care", "Bakım kaydı yok")).foregroundStyle(.secondary) }
                    ForEach(history) { entry in Label("\(entry.plant.name) · \(entry.event.kind.title)", systemImage: entry.event.kind.symbol) }
                }
            }.navigationTitle(L("Calendar", "Takvim"))
        }
    }
}
struct LibraryView: View {
    var onSelect: ((Species) -> Void)? = nil
    var body: some View {
        List(Species.all) { species in
            VStack(alignment: .leading, spacing: 6) {
                Text(species.name).font(.headline)
                Text(species.scientific).italic().font(.subheadline)
                Text(species.light).font(.caption).foregroundStyle(.secondary)
                Text(L("Starting check interval: \(species.checkDays) days", "Başlangıç kontrol aralığı: \(species.checkDays) gün")).font(.caption)
                if let onSelect { Button(L("Select", "Seç")) { onSelect(species) }.buttonStyle(.bordered) }
            }.padding(.vertical, 5)
        }.navigationTitle(L("Plant library", "Bitki kütüphanesi"))
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: PlantStore
    @AppStorage("remindersEnabled") private var reminders = false
    @AppStorage("reminderHour") private var hour = 9
    @AppStorage("appearance") private var appearance = "system"
    @State private var denied = false
    var body: some View {
        NavigationStack {
            Form {
                Section(L("Notifications", "Bildirimler")) {
                    Toggle(L("Daily care summaries", "Günlük bakım özetleri"), isOn: Binding(get: { reminders }, set: { enabled in
                        if enabled { Task { let granted = await Reminders.enable(); reminders = granted; denied = !granted; store.refreshNotifications() } }
                        else { reminders = false; store.refreshNotifications() }
                    }))
                    Picker(L("Reminder time", "Hatırlatma saati"), selection: $hour) { ForEach(0..<24) { h in Text(String(format: "%02d:00", h)).tag(h) } }.onChange(of: hour) { _, _ in store.refreshNotifications() }
                    Text(L("One reminder per scheduled day, grouped by plants due.", "Planlanan her gün için, kontrol bekleyen bitkileri birleştiren tek bildirim.")).font(.caption).foregroundStyle(.secondary)
                }
                Section(L("Appearance", "Görünüm")) {
                    Picker(L("Theme", "Tema"), selection: $appearance) {
                        Text(L("System", "Sistem")).tag("system"); Text(L("Light", "Açık")).tag("light"); Text(L("Dark", "Koyu")).tag("dark")
                    }
                }
                Section(L("Explore", "Keşfet")) { NavigationLink { LibraryView() } label: { Label(L("Plant library", "Bitki kütüphanesi"), systemImage: "books.vertical") } }
                Section(L("Privacy", "Gizlilik")) { Text(L("Your plants and photos stay on this device. No account or internet connection required.", "Bitkilerin ve fotoğrafların bu cihazda kalır. Hesap veya internet bağlantısı gerekmez.")) }
                Section { LabeledContent(L("Version", "Sürüm"), value: "0.1.0") }
            }.navigationTitle(L("Settings", "Ayarlar"))
                .alert(L("Notifications are disabled", "Bildirimler kapalı"), isPresented: $denied) { Button(L("OK", "Tamam")) {} } message: { Text(L("Allow notifications in iOS Settings.", "iOS Ayarları'ndan bildirimlere izin ver.")) }
        }
    }
}

struct BulkCareView: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    @State private var selected: Set<UUID> = []
    var body: some View {
        NavigationStack {
            List {
                Section { Text(L("Select only plants you have actually watered after checking their soil.", "Yalnızca toprağını kontrol edip gerçekten suladığın bitkileri seç.")).foregroundStyle(.secondary) }
                ForEach(store.due) { plant in
                    Button { if selected.contains(plant.id) { selected.remove(plant.id) } else { selected.insert(plant.id) } } label: {
                        HStack { PlantRow(plant: plant); Image(systemName: selected.contains(plant.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(leaf) }
                    }.buttonStyle(.plain).accessibilityAddTraits(selected.contains(plant.id) ? .isSelected : [])
                }
            }.navigationTitle(L("Log watering", "Sulamaları kaydet"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button(L("Save (\(selected.count))", "Kaydet (\(selected.count))")) { if store.waterSelected(selected) { dismiss() } }.disabled(selected.isEmpty) }
                }
        }
    }
}
