import SwiftUI
import UIKit
import PhotosUI
import Charts
import UniformTypeIdentifiers
import AppIntents
import CoreImage.CIFilterBuiltins
import VisionKit
import Vision
import AVFoundation

@main struct PlantCareApp: App {
    @UIApplicationDelegateAdaptor(PlantAppDelegate.self) private var appDelegate
    @StateObject private var store = PlantStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("appLanguage") private var language = "system"
    @AppStorage("accentTheme") private var accentTheme = "forest"
    @AppStorage("careUnits") private var units = "metric"
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
                .id(language + accentTheme + units)
                .environment(\.locale, Locale(identifier: AppLanguage.code))
                .environment(\.layoutDirection, AppLanguage.code == "ar" ? .rightToLeft : .leftToRight)
                .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
                .onChange(of: scenePhase, initial: true) { _, phase in if phase == .active { store.refreshNotifications(); if UserDefaults.standard.bool(forKey: "automaticLocalBackup") { _ = store.snapshot() } } }
        }
    }
}
let forest = Color(red: 0.10, green: 0.27, blue: 0.20)
var leaf: Color {
    let selected = UserDefaults.standard.string(forKey: "accentTheme") ?? "forest"
    return Color(uiColor: UIColor { traits in
        let dark = traits.userInterfaceStyle == .dark
        switch selected {
        case "ocean": return dark ? UIColor(red: 0.52, green: 0.81, blue: 0.91, alpha: 1) : UIColor(red: 0.11, green: 0.36, blue: 0.52, alpha: 1)
        case "terracotta": return dark ? UIColor(red: 0.96, green: 0.67, blue: 0.51, alpha: 1) : UIColor(red: 0.58, green: 0.26, blue: 0.15, alpha: 1)
        case "plum": return dark ? UIColor(red: 0.85, green: 0.68, blue: 0.91, alpha: 1) : UIColor(red: 0.43, green: 0.26, blue: 0.51, alpha: 1)
        default: return dark ? UIColor(red: 0.64, green: 0.81, blue: 0.66, alpha: 1) : UIColor(red: 0.18, green: 0.39, blue: 0.27, alpha: 1)
        }
    })
}
let cream = Color(red: 0.96, green: 0.95, blue: 0.89)
struct RootView: View {
    @EnvironmentObject var store: PlantStore
    @AppStorage("hasOnboardedV2") private var hasOnboarded = false
    var body: some View {
        TabView {
            TodayView().tabItem { Label(L("Today", "Bugün"), systemImage: "sun.max") }
            CollectionView().tabItem { Label(L("My plants", "Bitkilerim"), systemImage: "leaf") }
            ScheduleView().tabItem { Label(L("Calendar", "Takvim"), systemImage: "calendar") }
            SettingsView().tabItem { Label(L("Settings", "Ayarlar"), systemImage: "gearshape") }
        }
        .tint(leaf)
        .fullScreenCover(isPresented: Binding(get: { !hasOnboarded }, set: { if !$0 { hasOnboarded = true } })) { OnboardingView() }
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
    @AppStorage("dashboardStats") private var dashboardStats = true
    @AppStorage("dashboardUpcoming") private var dashboardUpcoming = true
    @AppStorage("dashboardStreak") private var dashboardStreak = true
    private var otherDue: [PlannedCare] {
        store.activePlants.flatMap { plant in
            (plant.carePlans ?? []).filter { $0.isDue() }.map { PlannedCare(plant: plant, plan: $0) }
        }.sorted { $0.plan.next < $1.plan.next }
    }
    private var upcoming: [Plant] { Array(store.activePlants.filter { !$0.isDue() }.sorted { $0.nextCheck < $1.nextCheck }.prefix(4)) }
    private var wateredToday: Int {
        store.activePlants.filter { p in p.events.contains { $0.kind == .watering && Calendar.current.isDateInToday($0.date) } }.count
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                        Text(L("Make room for growth.", "Büyümeye yer aç.")).font(.system(.largeTitle, design: .serif, weight: .semibold))
                        Text(L("A little care, every day.", "Her gün biraz ilgi.")).font(.subheadline).foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(L("YOUR CARE ROUND", "BUGÜNKÜ BAKIM")).font(.caption.weight(.semibold)).tracking(1.4).foregroundStyle(cream.opacity(0.8))
                                Text("\(store.due.count)").font(.system(size: 56, weight: .medium, design: .rounded)).contentTransition(.numericText())
                                Text(L("Soil checks due", "Toprak kontrolü bekliyor")).font(.subheadline)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: store.due.isEmpty ? "leaf.circle" : "drop.fill").font(.system(size: 52, weight: .ultraLight)).foregroundStyle(cream).accessibilityHidden(true)
                        }
                        Divider().overlay(.white.opacity(0.15))
                        Text(store.due.isEmpty ? L("Enjoy a quiet moment with your plants.", "Bitkilerinle sakin bir anın tadını çıkar.") : L("Check the soil first. Water only when needed.", "Önce toprağı kontrol et. Yalnızca ihtiyaç varsa sula.")).font(.subheadline).foregroundStyle(cream)
                    }
                    .padding(24).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(.white)
                    .background { RoundedRectangle(cornerRadius: 28).fill(LinearGradient(colors: [forest, Color(red: 0.20, green: 0.39, blue: 0.27)], startPoint: .topLeading, endPoint: .bottomTrailing)) }
                    .accessibilityElement(children: .combine)
                    if store.vacationActive, let until = store.vacationUntil {
                        NavigationLink { VacationView() } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "suitcase.rolling.fill").font(.title2).foregroundStyle(leaf)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(L("Vacation mode", "Tatil modu")).font(.headline)
                                    Text(L("Reminders resume ", "Bildirimler şu tarihte başlar: ") + until.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                            }.padding(15).background(.background, in: RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain)
                    }
                    HStack(spacing: 12) {
                        metric(L("My plants", "Bitkilerim"), value: store.activePlants.count, symbol: "leaf")
                        metric(L("Watered today", "Bugün sulanan"), value: wateredToday, symbol: "checkmark.circle")
                    }
                    if dashboardStreak && !store.activePlants.isEmpty {
                        NavigationLink { StreakView() } label: { Label(L("Care streak and milestones", "Bakım serisi ve başarılar"), systemImage: "flame").font(.headline).foregroundStyle(leaf).padding(15).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 18)) }
                    }
                    if dashboardStats && !store.plants.isEmpty {
                        NavigationLink { GardenStatsView() } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "chart.bar.xaxis").font(.title2).foregroundStyle(leaf)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(L("Garden statistics", "Bahçe istatistikleri")).font(.headline).foregroundStyle(.primary)
                                    Text(L("See your care over time", "Bakım geçmişini analiz et")).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                            }.padding(15).background(.background, in: RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain)
                    }
                    let customDue = store.activePlants.filter { ($0.customTasks ?? []).contains { $0.isDue() } }
                    if !customDue.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("Custom care due", "Bekleyen özel bakımlar")).font(.title2.bold())
                            ForEach(customDue) { plant in
                                Button { selected = plant } label: { Label(plant.name, systemImage: "checklist").padding(12).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 18)) }.buttonStyle(.plain)
                            }
                        }
                    }
                    if !otherDue.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("Other care due", "Diğer bakım kontrolleri")).font(.title2.bold())
                            ForEach(otherDue) { item in
                                Button { selected = item.plant } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: item.plan.kind.symbol).font(.title3).foregroundStyle(leaf).frame(width: 36)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(item.plan.title).font(.headline)
                                            Text(item.plant.name).font(.subheadline).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                    }.padding(14).background(.background, in: RoundedRectangle(cornerRadius: 18))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                    if store.activePlants.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(L("Your garden starts here", "Bahçen burada başlıyor")).font(.title2.bold())
                            Text(L("Add your first plant and build a care routine that suits it.", "İlk bitkini ekle ve ona uygun bir bakım düzeni oluştur.")).font(.subheadline).foregroundStyle(.secondary)
                            Button { add = true } label: { Label(L("Add my first plant", "İlk bitkimi ekle"), systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8) }.buttonStyle(.borderedProminent)
                        }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 22))
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(L("Needs attention", "İlgi bekleyenler")).font(.title2.bold())
                                Spacer()
                                if !store.due.isEmpty { Button { bulk = true } label: { Image(systemName: "checklist").font(.title3) }.accessibilityLabel(L("Log multiple waterings", "Toplu sulama kaydet")) }
                            }
                            if store.due.isEmpty {
                                Label(L("All caught up for today", "Bugün tüm kontroller tamam"), systemImage: "checkmark.seal.fill").font(.subheadline.weight(.medium)).foregroundStyle(leaf).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 18))
                            } else {
                                ForEach(store.due) { p in plantCard(p) }
                            }
                        }
                        if dashboardUpcoming && !upcoming.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(L("Coming up", "Yaklaşan kontroller")).font(.title2.bold())
                                ForEach(upcoming) { p in plantCard(p) }
                            }
                        }
                        Button { add = true } label: { Label(L("Add a plant", "Bitki ekle"), systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8) }.buttonStyle(.bordered)
                    }
                }.padding(20)
            }.background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(L("Today", "Bugün")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { add = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.accessibilityLabel(L("Add plant", "Bitki ekle")) } }
            .sheet(isPresented: $add) { PlantEditor(plant: nil) }
            .sheet(isPresented: $bulk) { BulkCareView() }
            .sheet(item: $selected) { p in NavigationStack { PlantDetail(id: p.id).toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Done", "Bitti")) { selected = nil } } } } }
            .animation(.easeInOut(duration: 0.22), value: store.due.count)
        }
    }
    private func metric(_ label: String, value: Int, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).font(.title3).foregroundStyle(leaf)
            Text("\(value)").font(.system(.title, design: .rounded, weight: .semibold)).contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }.padding(15).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 19)).accessibilityElement(children: .combine)
    }
    private func plantCard(_ p: Plant) -> some View {
        Button { selected = p } label: {
            HStack { PlantRow(plant: p); Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                .padding(12).background(.background, in: RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain)
    }
}
struct CollectionView: View {
    @EnvironmentObject var store: PlantStore
    @State private var scanLabel = false
    @State private var add = false
    @State private var query = ""
    @State private var room: String? = nil
    @AppStorage("collectionGrid") private var grid = true
    @AppStorage("collectionSort") private var sort = "manual"
    @State private var dueOnly = false
    private var rooms: [String] { Array(Set(store.activePlants.map(\.room).filter { !$0.isEmpty })).sorted() }
    private var filtered: [Plant] {
        let values = store.activePlants.filter { p in (!dueOnly || p.isDue()) && (room == nil || p.room == room) && (query.isEmpty || [p.name,p.species,p.room].contains { $0.localizedCaseInsensitiveContains(query) }) }
        switch sort {
        case "name": return values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case "due": return values.sorted { $0.nextCheck < $1.nextCheck }
        case "new": return values.sorted { $0.createdAt > $1.createdAt }
        default: return values
        }
    }
    var body: some View {
        NavigationStack {
            Group {
                if grid {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            if !rooms.isEmpty { roomPicker }
                            if filtered.isEmpty { empty }
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 14)], spacing: 14) {
                                ForEach(filtered) { p in
                                    NavigationLink { PlantDetail(id: p.id) } label: { PlantTile(plant: p) }.buttonStyle(.plain)
                                }
                            }
                        }.padding(16)
                    }.background(Color(uiColor: .systemGroupedBackground))
                } else {
                    List {
                        if !rooms.isEmpty { roomPicker }
                        if filtered.isEmpty { empty }
                        ForEach(filtered) { p in NavigationLink { PlantDetail(id: p.id) } label: { PlantRow(plant: p) } }
                            .onMove(perform: room == nil && query.isEmpty && sort == "manual" && !dueOnly ? { store.moveActive(from: $0, to: $1) } : nil)
                    }
                }
            }.navigationTitle(L("My plants", "Bitkilerim"))
                .searchable(text: $query, prompt: L("Search plants", "Bitki ara"))
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { if !grid && room == nil && query.isEmpty && sort == "manual" && !dueOnly { EditButton() } }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Menu {
                            Picker(L("Sort", "Sırala"), selection: $sort) {
                                Text(L("Manual", "Manuel")).tag("manual")
                                Text(L("Name", "İsim")).tag("name")
                                Text(L("Next check", "Sonraki kontrol")).tag("due")
                                Text(L("Newest", "En yeni")).tag("new")
                            }
                            Toggle(L("Due only", "Yalnızca bekleyenler"), isOn: $dueOnly)
                        } label: { Image(systemName: "line.3.horizontal.decrease.circle") }.accessibilityLabel(L("Sort and filter", "Sırala ve filtrele"))
                        Button { scanLabel = true } label: { Image(systemName: "qrcode.viewfinder").font(.title3) }.accessibilityLabel(L("Scan plant label", "Bitki etiketi tara"))
                        Button { grid.toggle() } label: { Image(systemName: grid ? "list.bullet" : "square.grid.2x2") }.accessibilityLabel(grid ? L("List view", "Liste görünümü") : L("Grid view", "Kart görünümü"))
                        Button { add = true } label: { Image(systemName: "plus.circle.fill").font(.title2) }.accessibilityLabel(L("Add plant", "Bitki ekle"))
                    }
                }.sheet(isPresented: $add) { PlantEditor(plant: nil) }
                .sheet(isPresented: $scanLabel) { NavigationStack { PlantLabelScanner() } }
        }
    }
    private var roomPicker: some View {
        Picker(L("Room", "Oda"), selection: $room) {
            Text(L("All rooms", "Tüm odalar")).tag(String?.none)
            ForEach(rooms, id: \.self) { Text($0).tag(Optional($0)) }
        }.pickerStyle(.menu)
    }
    private var empty: some View {
        ContentUnavailableView(L("No plants", "Bitki bulunamadı"), systemImage: "leaf", description: Text(L("Add a plant or change your filters.", "Bitki ekle veya filtreleri değiştir.")))
    }
}
struct PlantTile: View {
    @EnvironmentObject var store: PlantStore
    let plant: Plant
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .bottomLeading) {
                GeometryReader { geo in
                    if let photo = store.image(plant.photo) { Image(uiImage: photo).resizable().scaledToFill().frame(width: geo.size.width, height: geo.size.height).clipped() }
                    else { ZStack { Rectangle().fill(leaf.opacity(0.13)); Image(systemName: "leaf.fill").font(.system(size: 46, weight: .light)).foregroundStyle(leaf) } }
                }.frame(height: 130)
                if plant.isDue() { Label(L("Check", "Kontrol et"), systemImage: "drop").font(.caption2.weight(.semibold)).padding(7).background(.regularMaterial, in: Capsule()).padding(8) }
            }.clipShape(RoundedRectangle(cornerRadius: 15))
            Text(plant.name).font(.headline).lineLimit(2)
            Text(plant.room.isEmpty ? (plant.species.isEmpty ? L("My plant", "Bitkim") : plant.species) : plant.room).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Text(plant.nextCheck.formatted(date: .abbreviated, time: .omitted)).font(.caption2.weight(.medium)).foregroundStyle(leaf)
        }.padding(10).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 21)).accessibilityElement(children: .combine)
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
    @State private var camera = false
    let editing: Bool
    init(plant: Plant?, wishlist: Bool = false) {
        var p = plant ?? Plant(name: "")
        if plant == nil && wishlist { p.wished = true }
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
                    if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { camera = true } label: { Label(L("Take photo", "Fotoğraf çek"), systemImage: "camera") } }
                    if draft.wished == true { Label(L("Wishlist entry", "İstek listesi kaydı"), systemImage: "heart").foregroundStyle(leaf) }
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
                .sheet(isPresented: $camera) { GardenCamera { image in photoData = image.jpegData(compressionQuality: 0.9); camera = false } }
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
    @State private var waterAmount = false
    @State private var amount = ""
    @State private var archiveSheet = false
    @State private var reason = ""
    @State private var delete = false
    @State private var journalItem: PhotosPickerItem?
    @State private var editingPlan = false
    @State private var measuring = false
    @State private var height = ""
    @State private var historyEditor = false
    @State private var customEditor = false
    @State private var journalCamera = false
    @State private var postponeEditor = false
    @State private var postponeDays = 1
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
                    if !p.isActive {
                        Section {
                            Label(p.wished == true ? L("Wishlist", "İstek listesi") : L("Archived plant", "Arşivlenen bitki"), systemImage: p.wished == true ? "heart" : "archivebox").foregroundStyle(.secondary)
                            if let reason = p.archiveReason, !reason.isEmpty { Text(reason).font(.subheadline) }
                            Button(L("Move to my plants", "Bitkilerime taşı")) { store.activate(id) }
                        }
                    }
                    if let species = Species.match(p.species) {
                        Section(L("Plant guide", "Bitki rehberi")) { SpeciesGuide(species: species) }
                    }
                    if p.isActive {
                    Section(L("Watering", "Sulama")) {
                        LabeledContent(L("Next soil check", "Sonraki toprak kontrolü"), value: p.nextCheck.formatted(date: .abbreviated, time: .omitted))
                        LabeledContent(L("Last watered", "Son sulama"), value: p.lastWatered?.formatted(date: .abbreviated, time: .omitted) ?? L("Not recorded", "Kayıt yok"))
                        LabeledContent(L("Check interval", "Kontrol aralığı"), value: L("\(p.interval) days", "\(p.interval) gün"))
                        if p.seasonalMode == "north" || p.seasonalMode == "south" {
                            LabeledContent(L("Seasonal interval", "Mevsimsel aralık"), value: L("\(p.effectiveInterval()) days", "\(p.effectiveInterval()) gün"))
                        }
                        if !p.explanation.isEmpty { Text(p.explanation == "observedAdjusted" ? L("Adjusted from observed watering intervals after moist-soil feedback.", "Nem geri bildirimi sonrası ölçülen sulama aralıklarına göre güncellendi.") : L("Recent observations support your current interval.", "Son gözlemler mevcut kontrol aralığını destekliyor.")).font(.caption).foregroundStyle(.secondary) }
                        Button { confirmWater = true } label: { Label(L("I watered it", "Suladım"), systemImage: "drop.fill") }
                        Button { amount = ""; waterAmount = true } label: { Label(L("Log measured water amount", "Ölçülen sulama miktarını kaydet"), systemImage: "drop.circle") }
                        if p.measuredWaterTotal > 0 {
                            LabeledContent(L("Total recorded water", "Toplam kayıtlı su"), value: CareUnits.water(p.measuredWaterTotal))
                        }
                        Button { wet = true } label: { Label(L("Soil is still moist", "Toprak hâlâ nemli"), systemImage: "humidity") }
                        Button { store.postpone(id, days: 1, moist: false) } label: { Label(L("Remind me tomorrow", "Yarın hatırlat"), systemImage: "clock") }
                        Button { postponeDays = 1; postponeEditor = true } label: { Label(L("Choose delay", "Erteleme süresi seç"), systemImage: "clock.badge") }
                    }
                    Section(L("Care plans", "Bakım planları")) {
                        ForEach(p.carePlans ?? []) { plan in
                            VStack(alignment: .leading, spacing: 9) {
                                Label(plan.title, systemImage: plan.kind.symbol).font(.headline)
                                Text(plan.next.formatted(date: .abbreviated, time: .omitted)).font(.subheadline).foregroundStyle(plan.isDue() ? Color.orange : Color.secondary)
                                if plan.isDue() {
                                    HStack {
                                        Button(L("Record care", "Bakımı kaydet")) { store.care(id, kind: plan.kind) }.buttonStyle(.borderedProminent)
                                        Button(L("Check in 7 days", "7 gün ertele")) { store.deferCare(id, kind: plan.kind, days: 7) }.buttonStyle(.bordered)
                                    }
                                }
                            }.padding(.vertical, 5)
                        }
                        Button { editingPlan = true } label: { Label(L("Manage reminders", "Bakım hatırlatıcılarını düzenle"), systemImage: "calendar.badge.plus") }
                    }
                    Section(L("Custom care", "Özel bakım")) {
                        ForEach(p.customTasks ?? []) { task in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(task.title).font(.headline)
                                Text(task.next.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(task.isDue() ? Color.orange : Color.secondary)
                                Button(L("Record care", "Bakımı kaydet")) { store.completeCustom(id, taskID: task.id) }.buttonStyle(.bordered)
                            }
                        }
                        Button { customEditor = true } label: { Label(L("Manage custom tasks", "Özel görevleri yönet"), systemImage: "plus.circle") }
                    }
                    Section(L("Growth", "Gelişim")) {
                        GrowthSummary(plant: p)
                        Button { height = ""; measuring = true } label: { Label(L("Record height", "Boy ölçümü ekle"), systemImage: "ruler") }
                        NavigationLink { GrowthGallery(plantID: id) } label: { Label(L("Photo timeline", "Fotoğraflı gelişim"), systemImage: "photo.on.rectangle") }
                    }
                    Section(L("Other care", "Diğer bakım")) {
                        Button { store.care(id, kind: .fertilizing) } label: { Label(L("Log fertilizing", "Gübreleme kaydet"), systemImage: "leaf.fill") }
                        Button { store.care(id, kind: .pruning) } label: { Label(L("Log pruning", "Budama kaydet"), systemImage: "scissors") }
                        Menu {
                            Button { store.care(id, kind: .repotting) } label: { Label(L("Repotted", "Saksı değişti"), systemImage: "arrow.triangle.2.circlepath") }
                            Button { store.care(id, kind: .cleaning) } label: { Label(L("Leaves cleaned", "Yapraklar temizlendi"), systemImage: "sparkles") }
                            Button { store.care(id, kind: .rotating) } label: { Label(L("Plant rotated", "Bitki döndürüldü"), systemImage: "arrow.clockwise") }
                        } label: { Label(L("More care activities", "Diğer bakım işlemleri"), systemImage: "ellipsis.circle") }
                        PhotosPicker(selection: $journalItem, matching: .images) { Label(L("Add journal photo", "Günlüğe fotoğraf ekle"), systemImage: "photo") }
                        if UIImagePickerController.isSourceTypeAvailable(.camera) { Button { journalCamera = true } label: { Label(L("Take photo", "Fotoğraf çek"), systemImage: "camera") } }
                    }
                    Section(L("Other care journal", "Diğer bakım günlüğü")) {
                        RecentCareRows(items: p.events.filter { (CarePlan.kinds.contains($0.kind) || $0.kind == .custom) }.sorted { $0.date > $1.date }, empty: L("No other care recorded.", "Henüz diğer bakım kaydı yok.")) { event in
                            CareEventRow(event: event)
                        }
                    }
                    Section(L("Plant tools", "Bitki araçları")) {
                        NavigationLink { PlantHealthView() } label: { Label(L("Health checklist", "Sağlık kontrolü"), systemImage: "cross.case") }
                        NavigationLink { PlantLabelView(plant: p) } label: { Label(L("QR plant label", "QR bitki etiketi"), systemImage: "qrcode") }
                    }
                    Section(L("Light assessment", "Işık değerlendirmesi")) {
                        NavigationLink { LightAssessmentView(plantID: id) } label: {
                            Label(L("Observe your plant's location", "Bitkinin konumunu değerlendir"), systemImage: "sun.max")
                        }
                        if let observation = p.lightObservation.flatMap(LightObservation.init(rawValue:)) {
                            Text(observation.title).font(.subheadline.weight(.medium))
                            Text(observation.explanation).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    }
                    Section(L("Care journal", "Bakım günlüğü")) {
                        RecentCareRows(items: p.events.sorted { $0.date > $1.date }, empty: L("No care recorded yet.", "Henüz bakım kaydı yok.")) { event in
                            CareEventRow(event: event)
                        }
                        Button { historyEditor = true } label: { Label(L("Manage care history", "Bakım geçmişini yönet"), systemImage: "pencil.and.list.clipboard") }
                    }
                    Section {
                        if p.isActive {
                            Button { reason = ""; archiveSheet = true } label: { Label(L("Archive plant", "Bitkiyi arşivle"), systemImage: "archivebox") }
                        }
                        Button(L("Delete plant", "Bitkiyi sil"), role: .destructive) { delete = true }
                    }
                }.navigationTitle(p.name).navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("Edit", "Düzenle")) { edit = true } } }
                    .sheet(isPresented: $edit) { PlantEditor(plant: p) }
                    .sheet(isPresented: $editingPlan) { CarePlanEditor(plant: p) }
                    .sheet(isPresented: $historyEditor) { NavigationStack { CareHistoryEditor(plantID: id) } }
                    .sheet(isPresented: $customEditor) { NavigationStack { CustomTaskEditor(plantID: id) } }
                    .sheet(isPresented: $journalCamera) { GardenCamera { image in
                        if let data = image.jpegData(compressionQuality: 0.9) { store.addJournalPhoto(id, data: data) }; journalCamera = false
                    } }
                    .sheet(isPresented: $postponeEditor) {
                        NavigationStack {
                            Form {
                                Stepper(L("\(postponeDays) days", "\(postponeDays) gün"), value: $postponeDays, in: 1...90)
                                Button(L("Save", "Kaydet")) { store.postpone(id, days: postponeDays, moist: false); postponeEditor = false }
                            }.navigationTitle(L("Choose delay", "Erteleme süresi seç"))
                        }.presentationDetents([.medium])
                    }
                    .sheet(isPresented: $waterAmount) {
                        NavigationStack {
                            Form {
                                Section {
                                    Text(L("Enter the amount actually used after checking the soil, not an estimated dose.", "Toprağı kontrol ettikten sonra gerçekten kullandığın su miktarını gir; tahmini doz değil.")).font(.subheadline).foregroundStyle(.secondary)
                                    TextField(CareUnits.american ? "fl oz" : "mL", text: $amount).keyboardType(.decimalPad)
                                }
                            }.navigationTitle(L("Water amount", "Su miktarı")).navigationBarTitleDisplayMode(.inline)
                                .toolbar {
                                    ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { waterAmount = false } }
                                    ToolbarItem(placement: .confirmationAction) {
                                        Button(L("Save", "Kaydet")) {
                                            if let ml = Double(amount.replacingOccurrences(of: ",", with: ".")).map { CareUnits.toML($0, american: CareUnits.american) }, ml.isFinite, (0.1...100000).contains(ml) { store.water(id, milliliters: ml); waterAmount = false }
                                        }.disabled(!(Double(amount.replacingOccurrences(of: ",", with: ".")).map { CareUnits.toML($0, american: CareUnits.american) }.map { $0.isFinite && (0.1...100000).contains($0) } ?? false))
                                    }
                                }
                        }.presentationDetents([.medium])
                    }
                    .alert(L("Archive plant?", "Bitki arşivlensin mi?"), isPresented: $archiveSheet) {
                        TextField(L("Reason (optional)", "Sebep (isteğe bağlı)"), text: $reason)
                        Button(L("Archive", "Arşivle")) { store.archive(id, reason: reason); dismiss() }
                        Button(L("Cancel", "İptal"), role: .cancel) {}
                    } message: { Text(L("History and photos are kept, but reminders stop.", "Geçmiş ve fotoğraflar korunur, bildirimler durur.")) }
                    .alert(CareUnits.american ? L("Height in inches", "İnç cinsinden boy") : L("Height in centimeters", "Santimetre cinsinden boy"), isPresented: $measuring) {
                        TextField(CareUnits.american ? "in" : "cm", text: $height).keyboardType(.decimalPad)
                        Button(L("Save", "Kaydet")) {
                            if let cm = Double(height.replacingOccurrences(of: ",", with: ".")).map { CareUnits.toCM($0, american: CareUnits.american) }, cm.isFinite, (0.1...10000).contains(cm) { store.measure(id, centimeters: cm) }
                            else { store.errorMessage = L("Enter a valid height.", "Geçerli bir boy gir.") }
                        }
                        Button(L("Cancel", "İptal"), role: .cancel) {}
                    }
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
    private var planned: [Plant] { store.activePlants.filter { Calendar.current.isDate($0.nextCheck, inSameDayAs: date) || (Calendar.current.isDateInToday(date) && $0.isDue()) } }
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
                Section(L("Other care plans", "Diğer bakım planları")) {
                    ForEach(store.activePlants.flatMap { plant in
                        (plant.carePlans ?? []).filter { plan in
                            Calendar.current.isDate(plan.next, inSameDayAs: date) || (Calendar.current.isDateInToday(date) && plan.isDue())
                        }.map { PlannedCare(plant: plant, plan: $0) }
                    }) { item in
                        NavigationLink { PlantDetail(id: item.plant.id) } label: { Label("\(item.plant.name) · \(item.plan.title)", systemImage: item.plan.kind.symbol) }
                    }
                }
                Section(L("Custom care", "Özel bakım")) {
                    ForEach(store.activePlants) { plant in
                        ForEach((plant.customTasks ?? []).filter { Calendar.current.isDate($0.next, inSameDayAs: date) || (Calendar.current.isDateInToday(date) && $0.isDue()) }) { task in
                            NavigationLink { PlantDetail(id: plant.id) } label: { Label(plant.name + " · " + task.title, systemImage: "checklist") }
                        }
                    }
                }
                Section(L("Care history", "Bakım geçmişi")) {
                    RecentCareRows(items: history, empty: L("No recorded care", "Bakım kaydı yok")) { entry in
                        CareEventRow(event: entry.event, plantName: entry.plant.name)
                    }
                    .id(Calendar.current.startOfDay(for: date))
                }
            }.navigationTitle(L("Calendar", "Takvim"))
        }
    }
}
struct LibraryView: View {
    var onSelect: ((Species) -> Void)? = nil
    @State private var query = ""
    @State private var category: PlantCategory?
    @State private var favoritesOnly = false
    @AppStorage("favoriteSpecies") private var favorites = ""
    private var favoriteIDs: Set<String> { Set(favorites.split(separator: ",").map(String.init)) }
    private var filtered: [Species] {
        Species.all.filter { s in (category == nil || s.category == category) && (!favoritesOnly || favoriteIDs.contains(s.id)) && (query.isEmpty || [s.en,s.tr,s.scientific].contains { $0.localizedCaseInsensitiveContains(query) }) }.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }
    private func toggle(_ id: String) {
        var ids = favoriteIDs
        if ids.contains(id) { ids.remove(id) } else { ids.insert(id) }
        favorites = ids.sorted().joined(separator: ",")
    }
    var body: some View {
        List {
            Section {
                Label(L("Find your plant", "Bitkini bul"), systemImage: "leaf.circle").font(.title2.bold()).foregroundStyle(leaf)
                Text(L("Starting intervals are reminders to inspect the soil, not fixed watering prescriptions.", "Başlangıç aralıkları sabit sulama talimatı değil, toprağı kontrol etme hatırlatmalarıdır.")).font(.subheadline).foregroundStyle(.secondary)
            }
            Section {
                Picker(L("Category", "Kategori"), selection: $category) {
                    Text(L("All", "Tümü")).tag(PlantCategory?.none)
                    ForEach(PlantCategory.allCases) { c in Text(c.title).tag(Optional(c)) }
                }
                Toggle(L("Favorites", "Favoriler"), isOn: $favoritesOnly)
            }
            if filtered.isEmpty { ContentUnavailableView.search(text: query) }
            Section(L("\(filtered.count) plants", "\(filtered.count) bitki")) {
                ForEach(filtered) { species in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(species.name).font(.headline)
                            Spacer()
                            Button { toggle(species.id) } label: { Image(systemName: favoriteIDs.contains(species.id) ? "heart.fill" : "heart").foregroundStyle(leaf) }.buttonStyle(.plain).accessibilityLabel(L("Toggle favorite", "Favori durumunu değiştir"))
                        }
                        Text(species.category.title + " · " + species.difficulty).font(.caption).foregroundStyle(.secondary)
                        Text(species.scientific).italic().font(.subheadline).foregroundStyle(.secondary)
                        SpeciesGuide(species: species)
                        Label(L("Initial soil check: \(species.checkDays) days", "İlk kontrol aralığı: \(species.checkDays) gün"), systemImage: "calendar").font(.caption)
                        if let onSelect { Button(L("Select", "Seç")) { onSelect(species) }.buttonStyle(.bordered) }
                    }.padding(.vertical, 7)
                }
            }
            Section(L("Learn more", "Daha fazla bilgi")) {
                Link(L("Houseplant lighting • UMN Extension", "Ev bitkilerinde ışık • UMN Extension"), destination: URL(string: "https://extension.umn.edu/garden-and-home/yard-and-garden/gardening-in-minnesota/lighting-for-indoor-plants")!)
                Link(L("Watering houseplants • UMN Extension", "Ev bitkilerinde sulama • UMN Extension"), destination: URL(string: "https://extension.umn.edu/garden-and-home/yard-and-garden/gardening-in-minnesota/watering-houseplants")!)
                Link(L("Pet toxicity database • ASPCA", "Evcil hayvan toksisite veri tabanı • ASPCA"), destination: URL(string: "https://www.aspca.org/pet-care/animal-poison-control/toxic-and-non-toxic-plants")!)
            }
        }.navigationTitle(L("Plant library", "Bitki kütüphanesi")).searchable(text: $query, prompt: L("Name or scientific name", "Bitki adı veya bilimsel adı"))
    }
}
struct SettingsView: View {
    @EnvironmentObject var store: PlantStore
    @AppStorage("remindersEnabled") private var reminders = false
    @AppStorage("reminderHour") private var hour = 9
    @AppStorage("appearance") private var appearance = "system"
    @State private var denied = false
    #if PLANTCARE_DEMO_TOOLS
    @State private var confirmDemoRemoval = false
    #endif
    @AppStorage("hasOnboardedV2") private var hasOnboarded = false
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
                Section(L("Personalization", "Kişiselleştirme")) { NavigationLink { PersonalizationView() } label: { Label(L("Language, units and dashboard", "Dil, birimler ve ana ekran"), systemImage: "slider.horizontal.3") } }
                Section(L("Explore", "Keşfet")) {
                    NavigationLink { LibraryView() } label: { Label(L("Plant library", "Bitki kütüphanesi"), systemImage: "books.vertical") }
                    NavigationLink { GardenStatsView() } label: { Label(L("Garden statistics", "Bahçe istatistikleri"), systemImage: "chart.bar.xaxis") }
                    NavigationLink { PlantHealthView() } label: { Label(L("Health checklist", "Sağlık kontrolü"), systemImage: "cross.case") }
                    NavigationLink { PlantLabelScanner() } label: { Label(L("Scan plant label", "Bitki etiketi tara"), systemImage: "qrcode.viewfinder") }
                }
                Section(L("Garden tools", "Bahçe araçları")) {
                    NavigationLink { BackupView() } label: { Label(L("Backup & restore", "Yedekleme ve geri yükleme"), systemImage: "externaldrive") }
                    NavigationLink { VacationView() } label: {
                        Label(L("Vacation mode", "Tatil modu"), systemImage: "suitcase.rolling")
                        if store.vacationActive { Spacer(); Text(L("On", "Açık")).font(.caption).foregroundStyle(leaf) }
                    }
                    NavigationLink { SavedGardenView(wishlist: true) } label: { Label(L("Wishlist", "İstek listesi"), systemImage: "heart") }
                    NavigationLink { SavedGardenView(wishlist: false) } label: { Label(L("Plant archive", "Bitki arşivi"), systemImage: "archivebox") }
                    NavigationLink {
                        Form {
                            Section {
                                Label(L("Apple Shortcuts", "Apple Kestirmeleri"), systemImage: "square.on.square").font(.headline)
                                Text(L("Check your upcoming care with Siri and the Shortcuts app.", "Siri ve Kestirmeler uygulamasıyla bekleyen bakım kontrollerini öğren.")).font(.subheadline).foregroundStyle(.secondary)
                                ShortcutsLink()
                            }
                        }.navigationTitle(L("Shortcuts", "Kestirmeler")).navigationBarTitleDisplayMode(.inline)
                    } label: { Label(L("Shortcuts", "Kestirmeler"), systemImage: "square.on.square") }
                }
                Section(L("Privacy", "Gizlilik")) { Text(L("Your garden is stored locally unless you export a backup. No account or internet connection required.", "Yedek dışa aktarmadığın sürece bahçen cihazında saklanır. Hesap veya internet bağlantısı gerekmez.")) }
                #if PLANTCARE_DEMO_TOOLS
                Section("DEBUG") {
                    LabeledContent(L("Demo plants", "Test bitkileri"), value: "\(store.demoCount)")
                    Button { store.addDemoGarden() } label: { Label(L("Add test data", "Test verisi ekle"), systemImage: "ladybug") }
                        .disabled(store.demoCount > 0)
                    Button(role: .destructive) { confirmDemoRemoval = true } label: { Label(L("Remove test data", "Test verilerini sil"), systemImage: "trash") }
                        .disabled(store.demoCount == 0)
                    Text(L("Synthetic records and illustrated photos. Real plants remain unchanged. Demo plants do not send reminders. This menu is temporary.", "Yapay kayıtlar ve temsili fotoğraflar. Gerçek bitkiler değişmez. Test bitkileri bildirim göndermez. Bu menü geçicidir.")).font(.caption).foregroundStyle(.secondary)
                }
                #endif
                Section(L("About", "Hakkında")) {
                    Button(L("View welcome guide", "Karşılama rehberini göster")) { hasOnboarded = false }
                    LabeledContent(L("Version", "Sürüm"), value: "0.7.0")
                    NavigationLink {
                        DeveloperView()
                    } label: {
                        HStack {
                            Label(L("Developer", "Geliştirici"), systemImage: "person.crop.circle")
                            Spacer()
                            Text("Talha Ateş").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }.navigationTitle(L("Settings", "Ayarlar"))
                #if PLANTCARE_DEMO_TOOLS
                .confirmationDialog(L("Remove only test data?", "Yalnızca test verileri silinsin mi?"), isPresented: $confirmDemoRemoval, titleVisibility: .visible) {
                    Button(L("Remove test data", "Test verilerini sil"), role: .destructive) { store.removeDemoGarden() }
                    Button(L("Cancel", "İptal"), role: .cancel) {}
                }
                #endif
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

struct OnboardingView: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    @AppStorage("hasOnboardedV2") private var completed = false
    @AppStorage("remindersEnabled") private var reminders = false
    @State private var page = 0
    @State private var requesting = false
    private let symbols = ["leaf.fill", "drop.fill", "bell.badge"]
    private var titles: [String] { [L("A little more green.", "Biraz daha yeşil."), L("Listen to your plants.", "Bitkilerini dinle."), L("Never forget a check.", "Kontrolleri unutma.")] }
    private var messages: [String] { [L("Create a personal garden. Keep every plant, photo and care memory in one peaceful space.", "Kendi bahçeni oluştur. Bitkilerin, fotoğrafların ve bakım anıların huzurlu bir alanda toplansın."), L("Check the soil before watering. If it is still moist, postpone the check. Your routine learns from your observations.", "Sulamadan önce toprağı kontrol et. Hâlâ nemliyse ertele. Bakım düzenin gözlemlerinden öğrensin."), L("Choose gentle, grouped reminders for upcoming soil checks. No account, no ads. Your garden stays on your device.", "Yaklaşan toprak kontrolleri için sade, toplu bildirimler seç. Hesap yok, reklam yok. Bahçen cihazında kalsın.")] }
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("PlantCare").font(.system(.headline, design: .serif, weight: .semibold)).foregroundStyle(leaf)
                Spacer()
                Button(L("Skip", "Atla")) { finish() }.font(.subheadline).disabled(requesting)
            }.padding(.horizontal, 24).padding(.top, 16)
            TabView(selection: $page) {
                ForEach(0..<3) { i in
                    ScrollView {
                        VStack(spacing: 24) {
                            ZStack {
                                Circle().fill(leaf.opacity(0.10)).frame(width: 230, height: 230)
                                Circle().strokeBorder(leaf.opacity(0.2), lineWidth: 1).frame(width: 208, height: 208)
                                Circle().fill(LinearGradient(colors: [forest, Color(red: 0.25, green: 0.46, blue: 0.31)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 180, height: 180)
                                if UIImage(systemName: symbols[i]) != nil {
                                    Image(systemName: symbols[i]).font(.system(size: 76, weight: .light)).foregroundStyle(cream)
                                } else {
                                    Text(["🌱", "💧", "🔔"][i]).font(.system(size: 68))
                                }
                            }.accessibilityHidden(true)
                            Text(titles[i]).font(.system(.largeTitle, design: .serif, weight: .semibold)).multilineTextAlignment(.center)
                            Text(messages[i]).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(4)
                        }.frame(maxWidth: 470).padding(24).frame(maxWidth: .infinity)
                    }.tag(i)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 7) {
                ForEach(0..<3) { i in Capsule().fill(i == page ? leaf : leaf.opacity(0.2)).frame(width: i == page ? 24 : 7, height: 7) }
            }.accessibilityLabel(L("Page \(page + 1) of 3", "3 sayfadan \(page + 1). sayfa"))
            VStack(spacing: 12) {
                Button {
                    if page < 2 { withAnimation(.easeInOut(duration: 0.25)) { page += 1 } }
                    else { requesting = true; Task { reminders = await Reminders.enable(); store.refreshNotifications(); requesting = false; finish() } }
                } label: {
                    HStack {
                        if requesting { ProgressView() }
                        Text(page < 2 ? L("Continue", "Devam et") : L("Enable reminders", "Hatırlatmaları aç"))
                        if page < 2 { Image(systemName: "arrow.right") }
                    }.font(.headline).frame(maxWidth: .infinity).padding(.vertical, 9)
                }.buttonStyle(.borderedProminent).tint(leaf).disabled(requesting)
                if page == 2 { Button(L("Not now", "Şimdi değil")) { finish() }.disabled(requesting).font(.subheadline) }
            }.padding(.horizontal, 24).padding(.bottom, 18)
        }.background(Color(uiColor: .systemGroupedBackground)).tint(leaf).interactiveDismissDisabled()
    }
    private func finish() { completed = true; dismiss() }
}

struct PlannedCare: Identifiable {
    let plant: Plant
    let plan: CarePlan
    var id: String { plant.id.uuidString + "." + plan.kind.rawValue }
}
struct SpeciesGuide: View {
    let species: Species
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(species.light, systemImage: "sun.max").font(.caption)
            Label(species.humidity, systemImage: "humidity").font(.caption)
            Label(species.soil, systemImage: "leaf").font(.caption)
            Label(species.temperature, systemImage: "thermometer.medium").font(.caption)
            if species.petWarning {
                Label(L("Toxicity concern for pets", "Evcil hayvanlar için toksisite riski"), systemImage: "exclamationmark.triangle.fill").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                Text(L("Keep away from pets. Contact a veterinarian if ingested.", "Evcil hayvanlardan uzak tut. Yutulursa veterinere danış.")).font(.caption).foregroundStyle(.secondary)
            } else {
                Label(L("Pet toxicity not verified", "Evcil hayvan toksisitesi doğrulanmadı"), systemImage: "pawprint").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
struct CarePlanEditor: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    let plant: Plant
    @State private var plans: [CarePlan]
    @State private var season: String
    init(plant: Plant) {
        self.plant = plant
        _plans = State(initialValue: plant.carePlans ?? [])
        _season = State(initialValue: plant.seasonalMode ?? "off")
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(L("Choose reminders to inspect the plant, not automatic care instructions.", "Otomatik bakım talimatları değil, bitkiyi inceleme hatırlatıcıları seç.")).font(.subheadline).foregroundStyle(.secondary)
                }
                ForEach(CarePlan.kinds, id: \.self) { kind in
                    Section {
                        Toggle(isOn: Binding(get: { plans.contains { $0.kind == kind } }, set: { enabled in
                            if enabled {
                                let days = CarePlan.defaultInterval(kind)
                                let next = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
                                plans.append(CarePlan(kind: kind, interval: days, next: next))
                            } else { plans.removeAll { $0.kind == kind } }
                        })) {
                            Label(CarePlan(kind: kind, interval: 1, next: Date()).title, systemImage: kind.symbol)
                        }
                        if let index = plans.firstIndex(where: { $0.kind == kind }) {
                            Stepper(L("Every \(plans[index].interval) days", "Her \(plans[index].interval) günde"), value: $plans[index].interval, in: 1...730)
                            DatePicker(L("Next check", "Sonraki kontrol"), selection: $plans[index].next, displayedComponents: .date)
                        }
                    }
                }
                Section(L("Care journal", "Bakım günlüğü")) {
                    RecentCareRows(items: (store.plant(plant.id)?.events ?? plant.events).filter { (CarePlan.kinds.contains($0.kind) || $0.kind == .custom) }.sorted { $0.date > $1.date }, empty: L("No other care recorded.", "Henüz diğer bakım kaydı yok.")) { event in
                        CareEventRow(event: event)
                    }
                }
                Section(L("Seasonal soil checks", "Mevsimsel toprak kontrolleri")) {
                    Picker(L("Winter adjustment", "Kış ayarı"), selection: $season) {
                        Text(L("Off", "Kapalı")).tag("off")
                        Text(L("Northern hemisphere", "Kuzey yarımküre")).tag("north")
                        Text(L("Southern hemisphere", "Güney yarımküre")).tag("south")
                    }
                    Text(L("Optional: add two days to soil-check intervals after watering in winter. Keep off if indoor conditions are stable. Existing dates stay unchanged.", "İsteğe bağlı: kışın sulama sonrası kontrol aralığına iki gün ekler. İç ortam sabitse kapalı tut. Mevcut tarihler değişmez.")).font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle(L("Care plans", "Bakım planları")).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button(L("Save", "Kaydet")) { if store.saveCarePlans(plant.id, plans: plans, season: season) { dismiss() } } }
                }
        }
    }
}
struct GrowthSummary: View {
    let plant: Plant
    private var measurements: [CareEvent] { plant.events.filter { $0.kind == .measurement && Double($0.note)?.isFinite == true }.sorted { $0.date < $1.date } }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading) {
                    Text("\(plant.events.filter { $0.kind == .watering }.count)").font(.title2.bold())
                    Text(L("Waterings", "Sulama")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .leading) {
                    Text("\(plant.events.filter { $0.photo != nil }.count)").font(.title2.bold())
                    Text(L("Journal photos", "Günlük fotoğrafı")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .leading) {
                    Text("\(measurements.count)").font(.title2.bold())
                    Text(L("Measurements", "Ölçüm")).font(.caption).foregroundStyle(.secondary)
                }
            }
            if let last = measurements.last, let cm = Double(last.note) {
                Text(L("Latest height", "Son boy ölçümü") + ": " + CareUnits.height(cm)).font(.subheadline.weight(.semibold))
            }
            if measurements.count >= 2 {
                Chart(measurements) { event in
                    if let cm = Double(event.note) {
                        LineMark(x: .value("Date", event.date), y: .value(CareUnits.american ? "in" : "cm", CareUnits.american ? cm / 2.54 : cm)).foregroundStyle(leaf)
                        PointMark(x: .value("Date", event.date), y: .value(CareUnits.american ? "in" : "cm", CareUnits.american ? cm / 2.54 : cm)).foregroundStyle(leaf)
                    }
                }.frame(height: 150).chartYAxisLabel(CareUnits.american ? "in" : "cm")
            }
        }.padding(.vertical, 6)
    }
}
struct GrowthGallery: View {
    @EnvironmentObject var store: PlantStore
    let plantID: UUID
    var body: some View {
        ScrollView {
            if let p = store.plant(plantID) {
                let entries = p.events.filter { $0.photo != nil }.sorted { $0.date > $1.date }
                if entries.isEmpty {
                    ContentUnavailableView(L("No journal photos", "Günlük fotoğrafı yok"), systemImage: "photo", description: Text(L("Add photos from the plant's care screen.", "Bitkinin bakım ekranından fotoğraf ekle.")))
                } else {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        if entries.count >= 2 {
                            NavigationLink { PhotoComparison(plantID: plantID) } label: { Label(L("Compare photos", "Fotoğrafları karşılaştır"), systemImage: "rectangle.split.2x1") }.buttonStyle(.bordered)
                            GrowthVideoButton(entries: entries)
                        }
                        ForEach(entries) { event in
                            VStack(alignment: .leading, spacing: 10) {
                                if let img = store.image(event.photo) {
                                    Image(uiImage: img).resizable().scaledToFit().frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 20))
                                }
                                Text(event.date.formatted(date: .long, time: .omitted)).font(.headline)
                            }.padding(12).background(.background, in: RoundedRectangle(cornerRadius: 24))
                        }
                    }.padding(16)
                }
            }
        }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle(L("Photo timeline", "Fotoğraflı gelişim"))
    }
}


struct GardenBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data = Data()) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents, bytes.count <= GardenBackup.maxBytes else { throw BackupError.tooLarge }
        data = bytes
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct BackupView: View {
    @EnvironmentObject var store: PlantStore
    @State private var document = GardenBackupDocument()
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: GardenBackup?
    @State private var replaceWarning = false
    @State private var message = ""
    @State private var showingMessage = false
    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "externaldrive.fill.badge.checkmark").font(.system(size: 40)).foregroundStyle(leaf)
                    Text(L("Your garden, yours to keep.", "Bahçen her zaman senin.")).font(.system(.title2, design: .serif, weight: .semibold))
                    Text(L("Save plants, care plans, history and photos together in a portable JSON file. Use Files or iCloud Drive to keep it somewhere safe.", "Bitkilerini, bakım planlarını, geçmişini ve fotoğraflarını tek bir JSON dosyasında sakla. Dosyalar veya iCloud Drive üzerinden güvenli bir yere kaydet.")).font(.subheadline).foregroundStyle(.secondary)
                    LabeledContent(L("Plants on this device", "Bu cihazdaki bitkiler"), value: "\(store.plants.count)")
                }.padding(.vertical, 8)
            }
            Section(L("Export", "Dışa aktar")) {
                Button {
                    do { document = GardenBackupDocument(data: try store.makeBackup()); exporting = true }
                    catch { showError(error) }
                } label: { Label(L("Create backup", "Yedek oluştur"), systemImage: "square.and.arrow.up") }
                Text(L("The file is not encrypted. It contains your plant photos and notes. Keep it private. Maximum file size: 100 MB.", "Dosya şifrelenmez. Bitki fotoğrafların ve notların içerir. Özel tut. En fazla 100 MB.")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Automatic local backup", "Otomatik yerel yedek")) {
                LocalBackupControls { backup in pending = backup }
            }
            Section(L("Restore", "Geri yükle")) {
                Button { importing = true } label: { Label(L("Open backup file", "Yedek dosyası aç"), systemImage: "square.and.arrow.down") }
                Text(L("Preview a backup before merging new plants or replacing your garden.", "Yeni bitkileri birleştirmeden veya bahçeni değiştirmeden önce yedeği incele.")).font(.caption).foregroundStyle(.secondary)
            }
            if let backup = pending {
                Section(L("Backup preview", "Yedek önizlemesi")) {
                    LabeledContent(L("Created", "Oluşturulma"), value: backup.exportedAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent(L("Plants", "Bitkiler"), value: "\(backup.plants.count)")
                    LabeledContent(L("Photos", "Fotoğraflar"), value: "\(backup.photos.count)")
                    LabeledContent(L("New plants", "Yeni bitkiler"), value: "\(backup.newPlants(excluding: store.plants).count)")
                    Button(L("Merge new plants", "Yeni bitkileri birleştir")) { restore(backup, replace: false) }
                    Text(L("Existing plant IDs and their current records stay unchanged.", "Mevcut bitkiler ve güncel kayıtları değişmeden kalır.")).font(.caption).foregroundStyle(.secondary)
                    Button(L("Replace entire garden", "Tüm bahçeyi değiştir"), role: .destructive) { replaceWarning = true }
                    Button(L("Cancel", "İptal")) { pending = nil }
                }
            }
        }
        .navigationTitle(L("Backup", "Yedekleme"))
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "PlantCare-" + Date().formatted(.iso8601.year().month().day())) { result in
            document = GardenBackupDocument()
            switch result { case .success: message = L("Backup saved.", "Yedek kaydedildi."); showingMessage = true; case .failure(let error): showError(error) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= GardenBackup.maxBytes else { throw BackupError.tooLarge }
                let bytes = try Data(contentsOf: url)
                guard bytes.count <= GardenBackup.maxBytes else { throw BackupError.tooLarge }
                let backup = try JSONDecoder().decode(GardenBackup.self, from: bytes)
                try backup.validate()
                pending = backup
            } catch { showError(error) }
        }
        .confirmationDialog(L("Replace all current plants and history?", "Mevcut tüm bitkiler ve geçmiş değiştirilsin mi?"), isPresented: $replaceWarning, titleVisibility: .visible) {
            Button(L("Replace garden", "Bahçeyi değiştir"), role: .destructive) { if let backup = pending { restore(backup, replace: true) } }
            Button(L("Cancel", "İptal"), role: .cancel) {}
        } message: { Text(L("Export your current garden first if you want to keep it. This cannot be undone.", "Mevcut bahçeni saklamak istiyorsan önce yedek al. Bu işlem geri alınamaz.")) }
        .alert(L("Backup", "Yedekleme"), isPresented: $showingMessage) { Button(L("OK", "Tamam")) {} } message: { Text(message) }
    }
    private func restore(_ backup: GardenBackup, replace: Bool) {
        do {
            let count = try store.importBackup(backup, replace: replace)
            pending = nil
            message = L("Restored \(count) plants.", "\(count) bitki geri yüklendi.")
            showingMessage = true
        } catch { showError(error) }
    }
    private func showError(_ error: Error) {
        switch error {
        case BackupError.tooLarge: message = L("Backup exceeds the size limit.", "Yedek boyut sınırını aşıyor.")
        case BackupError.unsupported: message = L("This backup version is not supported.", "Bu yedek sürümü desteklenmiyor.")
        case BackupError.missingPhoto: message = L("A referenced photo is missing. Backup was not created.", "Kayıtlı bir fotoğraf eksik. Yedek oluşturulmadı.")
        default: message = L("Could not read or save the backup. Existing records were kept.", "Yedek okunamadı veya kaydedilemedi. Mevcut kayıtlar korundu.")
        }
        showingMessage = true
    }
}

struct VacationView: View {
    @EnvironmentObject var store: PlantStore
    @State private var returnDate = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    private var tomorrow: Date { Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date())) ?? Date() }
    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "suitcase.rolling").font(.system(size: 42)).foregroundStyle(leaf)
                    Text(L("Away, but still caring.", "Uzakta olsan da ilgilen.")).font(.system(.title2, design: .serif, weight: .semibold))
                    Text(L("Pause your notifications until you return. Your real care dates stay unchanged, and due checks remain visible.", "Dönüşüne kadar bildirimleri duraklat. Gerçek bakım tarihlerin değişmez; bekleyen kontroller görünmeye devam eder.")).font(.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical, 8)
            }
            Section(L("Vacation dates", "Tatil tarihleri")) {
                if store.vacationActive, let until = store.vacationUntil {
                    LabeledContent(L("Notifications resume", "Bildirimler başlar"), value: until.formatted(date: .abbreviated, time: .omitted))
                    Button(L("End vacation now", "Tatili şimdi bitir")) { store.setVacation(until: nil) }
                }
                DatePicker(L("Return date", "Dönüş tarihi"), selection: $returnDate, in: tomorrow..., displayedComponents: .date)
                Button { store.setVacation(until: Calendar.current.startOfDay(for: returnDate)) } label: {
                    Label(store.vacationActive ? L("Update return date", "Dönüş tarihini güncelle") : L("Pause reminders", "Bildirimleri duraklat"), systemImage: "moon.zzz")
                }
            }
            Section(L("Care handoff", "Bakımı devret")) {
                Text(L("Share a list of current checks due before your return with someone caring for your plants. Recheck soil and conditions rather than following a rigid watering schedule.", "Dönüşüne kadar beklenen kontrolleri bitkilerine bakacak kişiyle paylaş. Sabit sulama programı yerine toprağı ve koşulları tekrar kontrol et.")).font(.caption).foregroundStyle(.secondary)
                ShareLink(item: Vacation.handoff(plants: store.plants, through: returnDate)) {
                    Label(L("Share care checklist", "Bakım listesini paylaş"), systemImage: "square.and.arrow.up")
                }
            }
        }
        .navigationTitle(L("Vacation mode", "Tatil modu"))
        .onAppear { if let until = store.vacationUntil, store.vacationActive { returnDate = until } }
    }
}

struct GardenStatusIntent: AppIntent {
    static var title: LocalizedStringResource = "Plant care status"
    static var description = IntentDescription("Check how many plants and other care tasks are due today.")
    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PlantCare", isDirectory: true)
        let file = folder.appendingPathComponent("plants.json")
        let plants: [Plant]
        if FileManager.default.fileExists(atPath: file.path) {
            plants = try JSONDecoder().decode([Plant].self, from: Data(contentsOf: file))
        } else { plants = [] }
        let water = plants.filter { $0.isDue() }.count
        let care = plants.filter(\.isActive).reduce(0) { $0 + ($1.carePlans ?? []).filter { $0.isDue() }.count }
        let result = L("\(water) soil checks, \(care) other care checks due. Water only if needed.", "\(water) toprak kontrolü, \(care) diğer bakım kontrolü bekliyor. Yalnızca ihtiyaç varsa sula.")
        return .result(value: result)
    }
}

struct PlantCareShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: GardenStatusIntent(), phrases: ["Check my plants in \(.applicationName)", "Plant care status in \(.applicationName)"], shortTitle: "Care status", systemImageName: "leaf.fill")
    }
}


struct SavedGardenView: View {
    @EnvironmentObject var store: PlantStore
    let wishlist: Bool
    @State private var add = false
    private var items: [Plant] {
        store.plants.filter { wishlist ? $0.wished == true : $0.archivedAt != nil }
    }
    var body: some View {
        List {
            Section {
                Text(wishlist ? L("Keep track of plants you would love to own. Move them into your garden when you get them.", "Sahip olmak istediğin bitkileri kaydet. Aldığında bahçene taşı.") : L("Remember plants you no longer care for. Their photos and history remain available, without reminders.", "Artık bakımını yapmadığın bitkileri hatırla. Fotoğrafları ve geçmişi korunur, bildirim gönderilmez.")).font(.subheadline).foregroundStyle(.secondary)
            }
            if items.isEmpty {
                ContentUnavailableView(wishlist ? L("Wishlist is empty", "İstek listesi boş") : L("Archive is empty", "Arşiv boş"), systemImage: wishlist ? "heart" : "archivebox")
            }
            ForEach(items) { plant in
                NavigationLink { PlantDetail(id: plant.id) } label: {
                    HStack(spacing: 12) {
                        PlantThumb(photo: plant.photo)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(plant.name).font(.headline)
                            if !plant.species.isEmpty { Text(plant.species).font(.caption).foregroundStyle(.secondary) }
                            if let date = plant.archivedAt { Text(date.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
        }.navigationTitle(wishlist ? L("Wishlist", "İstek listesi") : L("Plant archive", "Bitki arşivi"))
            .toolbar { ToolbarItem(placement: .topBarTrailing) { if wishlist { Button { add = true } label: { Image(systemName: "plus.circle.fill").font(.title2) } } } }
            .sheet(isPresented: $add) { PlantEditor(plant: nil, wishlist: true) }
    }
}

struct LightAssessmentView: View {
    @EnvironmentObject var store: PlantStore
    let plantID: UUID
    @State private var choice: LightObservation = .brightIndirect
    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "sun.max").font(.system(size: 42)).foregroundStyle(leaf)
                    Text(L("Find the right spot", "Doğru konumu bul")).font(.system(.title2, design: .serif, weight: .semibold))
                    Text(L("Observe daylight at the plant's location. This is a qualitative checklist, not a camera-based lux measurement.", "Bitkinin bulunduğu yerde gün ışığını gözlemle. Bu nitel bir kontrol listesidir, kamerayla lüks ölçümü değildir.")).font(.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical, 8)
            }
            Section(L("What do you see?", "Ne gözlemliyorsun?")) {
                ForEach(LightObservation.allCases) { item in
                    Button { choice = item } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(item.title).font(.headline).foregroundStyle(.primary)
                                Text(item.explanation).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: choice == item ? "checkmark.circle.fill" : "circle").foregroundStyle(leaf)
                        }.padding(.vertical, 5)
                    }.buttonStyle(.plain)
                }
            }
            if let p = store.plant(plantID), let species = Species.match(p.species) {
                Section(L("Species preference", "Türün ışık tercihi")) {
                    Label(species.light, systemImage: "leaf").foregroundStyle(.secondary)
                }
            }
            Section {
                Button { store.saveLight(plantID, observation: choice) } label: { Label(L("Save observation", "Gözlemi kaydet"), systemImage: "checkmark") }
                Text(L("Light changes during the day and across seasons. Repeat the observation when conditions change.", "Işık gün içinde ve mevsimlere göre değişir. Koşullar değiştiğinde gözlemi tekrarla.")).font(.caption).foregroundStyle(.secondary)
            }
        }.navigationTitle(L("Light assessment", "Işık değerlendirmesi"))
            .onAppear { if let value = store.plant(plantID)?.lightObservation, let item = LightObservation(rawValue: value) { choice = item } }
    }
}


struct RecentCareRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let empty: String
    let row: (Item) -> Row
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    init(items: [Item], empty: String, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items; self.empty = empty; self.row = row
    }
    var body: some View {
        if items.isEmpty {
            Text(empty).foregroundStyle(.secondary)
        } else {
            ForEach(Array(items.prefix(3))) { item in row(item) }
            if expanded {
                ForEach(Array(items.dropFirst(3))) { item in row(item) }
            }
            if items.count > 3 {
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { expanded.toggle() }
                } label: {
                    HStack {
                        Text(expanded ? L("Show less", "Daha az göster") : L("Show more (\(items.count - 3))", "Dahasını göster (\(items.count - 3))"))
                        Spacer()
                        Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption.weight(.semibold))
                    }.font(.subheadline.weight(.medium)).foregroundStyle(leaf)
                }.buttonStyle(.plain)
            }
        }
    }
}

struct CareEventRow: View {
    let event: CareEvent
    var plantName: String? = nil
    var body: some View {
        HStack(spacing: 12) {
            if event.photo != nil { PlantThumb(photo: event.photo) }
            else { Image(systemName: event.kind.symbol).foregroundStyle(leaf).frame(width: 30) }
            VStack(alignment: .leading, spacing: 4) {
                Text(event.displayTitle).font(.subheadline.weight(.medium))
                if let plantName { Text(plantName).font(.caption).foregroundStyle(.secondary) }
                Text(event.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                if event.kind == .watering, let ml = Double(event.note), ml.isFinite {
                    Text(CareUnits.water(ml)).font(.caption).foregroundStyle(.secondary)
                }
                if event.kind == .measurement, let cm = Double(event.note), cm.isFinite {
                    Text(CareUnits.height(cm)).font(.caption).foregroundStyle(.secondary)
                }
                if let note = event.userNote, !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
                if event.kind == .moisture {
                    Text(L("Check postponed by \(event.note) days", "Kontrol \(event.note) gün ertelendi")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }.padding(.vertical, 3).accessibilityElement(children: .combine)
    }
}

struct DeveloperView: View {
    var body: some View {
        Form {
            Section {
                VStack(spacing: 9) {
                    ZStack {
                        Circle().fill(leaf.opacity(0.13)).frame(width: 84, height: 84)
                        Text("TA").font(.system(.title, design: .rounded, weight: .semibold)).foregroundStyle(leaf)
                    }
                    Text("Talha Ateş").font(.title2.bold())
                    Text(L("Independent iOS developer", "Bağımsız iOS geliştiricisi")).font(.subheadline).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity).padding(.vertical, 16)
            }
            Section(L("Links", "Bağlantılar")) {
                Link(destination: URL(string: "https://github.com/2xytalha")!) {
                    HStack {
                        Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                        Spacer()
                        Text("@2xytalha").font(.subheadline).foregroundStyle(.secondary)
                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Link(destination: URL(string: "https://talhaates.qd.je")!) {
                    HStack {
                        Label(L("Website", "Web sitesi"), systemImage: "globe")
                        Spacer()
                        Text("talhaates.qd.je").font(.subheadline).foregroundStyle(.secondary)
                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Link(destination: URL(string: "https://github.com/2xytalha/PlanetCare")!) {
                    HStack {
                        Label(L("Source code", "Kaynak kodu"), systemImage: "folder")
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }.navigationTitle(L("Developer", "Geliştirici")).navigationBarTitleDisplayMode(.inline)
    }
}

struct GardenStatsView: View {
    @EnvironmentObject var store: PlantStore
    @State private var period = 30
    @State private var includeDemo = true
    private var stats: GardenStatistics { GardenStatistics(plants: store.plants.filter { includeDemo || !$0.isDemo }, days: period) }
    var body: some View {
        let data = stats
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Picker(L("Period", "Dönem"), selection: $period) {
                    Text(L("7 days", "7 gün")).tag(7)
                    Text(L("30 days", "30 gün")).tag(30)
                    Text(L("90 days", "90 gün")).tag(90)
                }.pickerStyle(.segmented)
                if store.plants.contains(where: \.isDemo) {
                    Toggle(L("Include test data", "Test verilerini dahil et"), isOn: $includeDemo).font(.subheadline)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    stat(L("Waterings", "Sulamalar"), "\(data.waterings)", "drop.fill")
                    stat(L("Other care", "Diğer bakımlar"), "\(data.otherCare)", "leaf")
                    stat(L("Recorded water", "Kayıtlı su"), CareUnits.american ? (data.liters / 3.785411784).formatted(.number.precision(.fractionLength(0...2))) + " gal" : data.liters.formatted(.number.precision(.fractionLength(0...2))) + " L", "drop.circle")
                    stat(L("Active plants", "Aktif bitkiler"), "\(data.activeCount)", "leaf.circle")
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("Care activity", "Bakım aktivitesi")).font(.headline)
                    if data.days.allSatisfy({ $0.total == 0 }) {
                        ContentUnavailableView(L("No care in this period", "Bu dönemde bakım yok"), systemImage: "chart.bar.xaxis")
                    } else {
                        Chart(data.days) { day in
                            BarMark(x: .value("Date", day.date, unit: .day), y: .value("Activities", day.total)).foregroundStyle(leaf).cornerRadius(3)
                        }.frame(height: 190)
                    }
                    Text(L("Watering and other completed care; excludes photos, moisture postponements and height measurements.", "Sulama ve tamamlanan diğer bakımlar; fotoğraf, nem ertelemesi ve boy ölçümleri hariç.")).font(.caption).foregroundStyle(.secondary)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 20))
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("Water usage", "Su kullanımı")).font(.headline)
                    LabeledContent(L("Measured waterings", "Ölçülen sulamalar"), value: "\(data.measuredCount)")
                    LabeledContent(L("Unmeasured waterings", "Miktarı kaydedilmeyen sulamalar"), value: "\(data.waterings - data.measuredCount)")
                    Text(L("Totals only include amounts you actually recorded.", "Toplam yalnızca gerçekten kaydettiğin miktarları içerir.")).font(.caption).foregroundStyle(.secondary)
                }.padding(16).background(.background, in: RoundedRectangle(cornerRadius: 20))
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("Garden growth", "Bahçe gelişimi")).font(.headline)
                    LabeledContent(L("Height measurements", "Boy ölçümleri"), value: "\(data.measurements)")
                    LabeledContent(L("Journal photos", "Günlük fotoğrafları"), value: "\(data.photos)")
                }.padding(16).background(.background, in: RoundedRectangle(cornerRadius: 20))
            }.padding(16)
        }.background(Color(uiColor: .systemGroupedBackground)).navigationTitle(L("Garden statistics", "Bahçe istatistikleri"))
    }
    private func stat(_ name: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(leaf)
            Text(value).font(.system(.title2, design: .rounded, weight: .semibold)).minimumScaleFactor(0.65).lineLimit(1)
            Text(name).font(.caption).foregroundStyle(.secondary)
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(.background, in: RoundedRectangle(cornerRadius: 18))
    }
}


struct PlantHealthView: View {
    @State private var selected: PlantSymptom?
    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "cross.case").font(.system(size: 40)).foregroundStyle(leaf)
                    Text(L("Observe before treating", "Müdahale etmeden önce gözlemle")).font(.system(.title2, design: .serif, weight: .semibold))
                    Text(L("Choose a symptom to explore possible causes. This offline guide cannot identify a disease or confirm the cause.", "Olası nedenleri incelemek için belirti seç. Bu çevrimdışı rehber hastalık teşhisi koymaz veya nedeni doğrulamaz.")).font(.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical, 8)
            }
            Section(L("Symptoms", "Belirtiler")) {
                ForEach(PlantSymptom.allCases) { symptom in
                    Button { selected = symptom } label: {
                        HStack {
                            Label(symptom.title, systemImage: symptom.symbol).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: selected == symptom ? "checkmark.circle.fill" : "circle").foregroundStyle(leaf)
                        }
                    }.buttonStyle(.plain)
                }
            }
            if let selected {
                Section(L("Possible causes", "Olası nedenler")) { Text(selected.causes) }
                Section(L("What to check", "Kontrol edilecekler")) {
                    ForEach(selected.checks, id: \.self) { check in Label(check, systemImage: "checkmark.circle").font(.subheadline) }
                    Text(L("If symptoms spread or the plant deteriorates rapidly, seek advice from a plant specialist.", "Belirtiler yayılırsa veya bitki hızla kötüleşirse bir bitki uzmanına danış.")).font(.caption).foregroundStyle(.secondary)
                }
            }
            Section(L("References", "Kaynaklar")) {
                Link("University of Maryland Extension", destination: URL(string: "https://www.extension.umd.edu/resource/diagnose-indoor-plant-problems")!)
                Link("University of Minnesota Extension", destination: URL(string: "https://extension.umn.edu/garden-and-home/yard-and-garden/yard-and-garden-insects/insects-on-indoor-plants")!)
            }
        }.navigationTitle(L("Health checklist", "Sağlık kontrolü"))
    }
}

struct PlantLabelView: View {
    let plant: Plant
    @State private var file: URL?
    @State private var failed = false
    private func qr() -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(PlantLabel.payload(plant.id).utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        let code = UIImage(cgImage: cg)
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 640, height: 740), format: format).image { context in
            UIColor.white.setFill(); context.fill(CGRect(x: 0, y: 0, width: 640, height: 740))
            context.cgContext.interpolationQuality = .none
            let size = floor(560 / output.extent.width) * output.extent.width
            code.draw(in: CGRect(x: (640 - size)/2, y: (600 - size)/2, width: size, height: size))
            let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center; paragraph.lineBreakMode = .byTruncatingTail
            (plant.name as NSString).draw(in: CGRect(x: 24, y: 615, width: 592, height: 52), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 28), .foregroundColor: UIColor.black, .paragraphStyle: paragraph])
            ("PlantCare" as NSString).draw(in: CGRect(x: 24, y: 680, width: 592, height: 32), withAttributes: [.font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.darkGray, .paragraphStyle: paragraph])
        }
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let image = qr() {
                    Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: 300).clipShape(RoundedRectangle(cornerRadius: 16)).accessibilityLabel(L("QR label for ", "QR etiketi: ") + plant.name)
                }
                Text(L("Print or share this label, then scan it from PlantCare to open the plant.", "Bu etiketi yazdır veya paylaş; ardından PlantCare içinden tarayarak bitkiyi aç.")).font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary)
                Text(L("The code contains only a local plant identifier, not your notes or photos. It works with the same plant record on this device or a restored backup.", "Kod yalnızca yerel bitki kimliğini içerir; not veya fotoğraf içermez. Aynı bitki kaydı bu cihazda veya geri yüklenen yedekte bulunmalıdır.")).font(.caption).foregroundStyle(.secondary)
                if let file {
                    ShareLink(item: file) { Label(L("Share / print label", "Etiketi paylaş / yazdır"), systemImage: "square.and.arrow.up").frame(maxWidth: .infinity) }.buttonStyle(.borderedProminent)
                }
                if failed { Text(L("Could not create label file.", "Etiket dosyası oluşturulamadı.")).foregroundStyle(.secondary) }
            }.padding(24)
        }.navigationTitle(L("QR label", "QR etiketi"))
            .onAppear {
                guard file == nil, let bytes = qr()?.pngData() else { return }
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("PlantCare-\(plant.id.uuidString).png")
                do { try bytes.write(to: url, options: .atomic); file = url } catch { failed = true }
            }
    }
}

struct PlantLabelScanner: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    @State private var camera = false
    @State private var photo: PhotosPickerItem?
    @State private var matched: Plant?
    @State private var message: String?
    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "qrcode.viewfinder").font(.system(size: 42)).foregroundStyle(leaf)
                    Text(L("Find a plant by its label", "Bitkini etiketiyle bul")).font(.system(.title2, design: .serif, weight: .semibold))
                    Text(L("Scan a PlantCare QR code. Other QR codes are never opened as links.", "PlantCare QR kodunu tara. Başka QR kodları bağlantı olarak açılmaz.")).font(.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical, 8)
            }
            Section {
                Button {
                    if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                        camera = true
                    } else {
                        message = L("Camera scanning is unavailable. Allow camera access in Settings or choose a photo.", "Kamera taraması kullanılamıyor. Ayarlardan kamera izni ver veya fotoğraf seç.")
                    }
                } label: { Label(L("Scan with camera", "Kamerayla tara"), systemImage: "camera") }
                PhotosPicker(selection: $photo, matching: .images) { Label(L("Scan from photo", "Fotoğraftan tara"), systemImage: "photo") }
            }
            if let matched {
                Section(L("Found plant", "Bulunan bitki")) {
                    NavigationLink { PlantDetail(id: matched.id) } label: { PlantRow(plant: matched) }
                }
            }
            if let message { Section { Text(message).foregroundStyle(.secondary) } }
        }.navigationTitle(L("Scan label", "Etiket tara"))
            .sheet(isPresented: $camera) {
                NavigationStack {
                    LivePlantScanner { value in camera = false; handle(value) }
                        .navigationTitle(L("Scan QR", "QR tara")).navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { camera = false } } }
                }
            }
            .task(id: photo) {
                guard let photo else { return }
                defer { self.photo = nil }
                guard let data = try? await photo.loadTransferable(type: Data.self), !Task.isCancelled else { return }
                let request = VNDetectBarcodesRequest()
                request.symbologies = [.qr]
                do {
                    try VNImageRequestHandler(data: data).perform([request])
                    let values = request.results?.compactMap(\.payloadStringValue) ?? []
                    if let value = values.first(where: { PlantLabel.parse($0) != nil }) { handle(value) }
                    else { message = L("No PlantCare label found in this photo.", "Bu fotoğrafta PlantCare etiketi bulunamadı."); matched = nil }
                } catch { message = L("Could not read this photo.", "Fotoğraf okunamadı.") }
            }
    }
    private func handle(_ value: String) {
        matched = nil
        guard let id = PlantLabel.parse(value), let plant = store.plant(id) else {
            message = L("This label does not match a plant in your garden.", "Bu etiket bahçendeki bir bitkiyle eşleşmiyor.")
            return
        }
        matched = plant; message = nil
    }
}

struct LivePlantScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced, recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        if !controller.isScanning && !context.coordinator.finished {
            do { try controller.startScanning() } catch { /* Photos are available as an alternative. */ }
        }
    }
    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) { controller.stopScanning() }
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        var finished = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !finished else { return }
            for item in addedItems {
                if case .barcode(let code) = item, let value = code.payloadStringValue {
                    finished = true; scanner.stopScanning(); onCode(value); return
                }
            }
        }
    }
}


struct PersonalizationView: View {
    @EnvironmentObject var store: PlantStore
    @AppStorage("appLanguage") private var language = "system"
    @AppStorage("careUnits") private var units = "metric"
    @AppStorage("accentTheme") private var accent = "forest"
    @AppStorage("dashboardStats") private var stats = true
    @AppStorage("dashboardUpcoming") private var upcoming = true
    @AppStorage("dashboardStreak") private var streak = true
    @State private var iconError = false
    var body: some View {
        Form {
            Section(L("Language", "Dil")) {
                Picker(L("Language", "Dil"), selection: $language) {
                    Text(L("System", "Sistem")).tag("system")
                    ForEach(Array(AppLanguage.choices.dropFirst()), id: \.self) { code in
                        Text(Locale(identifier: code).localizedString(forLanguageCode: code)?.capitalized ?? code).tag(code)
                    }
                }
                Text(L("Turkish and English are complete for the established screens. Other languages currently translate common navigation; remaining text falls back to English.", "Mevcut ekranlar Türkçe ve İngilizce. Diğer dillerde şimdilik temel gezinme çevrildi; kalan metinler İngilizce gösterilir.")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Units", "Birimler")) {
                Picker(L("Measurement units", "Ölçü birimleri"), selection: $units) { Text("mL / cm").tag("metric"); Text("fl oz / in").tag("us") }
            }
            Section(L("Colors", "Renkler")) {
                Picker(L("Accent color", "Vurgu rengi"), selection: $accent) {
                    Text(L("Forest", "Orman")).tag("forest")
                    Text(L("Ocean", "Okyanus")).tag("ocean")
                    Text(L("Terracotta", "Terrakota")).tag("terracotta")
                    Text(L("Plum", "Erik")).tag("plum")
                }
                if UIApplication.shared.supportsAlternateIcons {
                    Button(L("Original app icon", "Orijinal uygulama ikonu")) {
                        UIApplication.shared.setAlternateIconName(nil) { error in if error != nil { DispatchQueue.main.async { iconError = true } } }
                    }
                    Button(L("Ocean app icon", "Okyanus uygulama ikonu")) {
                        UIApplication.shared.setAlternateIconName("OceanIcon") { error in if error != nil { DispatchQueue.main.async { iconError = true } } }
                    }
                }
            }
            Section(L("Dashboard", "Ana ekran")) {
                Toggle(L("Garden statistics", "Bahçe istatistikleri"), isOn: $stats)
                Toggle(L("Upcoming checks", "Yaklaşan kontroller"), isOn: $upcoming)
                Toggle(L("Care streak", "Bakım serisi"), isOn: $streak)
            }
        }.navigationTitle(L("Personalization", "Kişiselleştirme"))
            .alert(L("Icon could not be changed", "İkon değiştirilemedi"), isPresented: $iconError) { Button("OK") {} }
            .onChange(of: language) { _, _ in store.refreshNotifications() }
    }
}

struct CustomTaskEditor: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    let plantID: UUID
    @State private var title = ""
    @State private var interval = 7
    @State private var next = Date()
    @State private var editing: UUID?
    var body: some View {
        Form {
            Section(L("Tasks", "Görevler")) {
                ForEach(store.plant(plantID)?.customTasks ?? []) { task in
                    Button {
                        editing = task.id; title = task.title; interval = task.interval; next = task.next
                    } label: {
                        VStack(alignment: .leading) {
                            Text(task.title)
                            Text(task.next.formatted(date: .abbreviated, time: .omitted)).font(.caption).foregroundStyle(.secondary)
                        }
                    }.swipeActions {
                        Button(role: .destructive) { store.removeCustom(plantID, taskID: task.id) } label: { Label(L("Delete", "Sil"), systemImage: "trash") }
                    }
                }
            }
            Section(editing == nil ? L("New task", "Yeni görev") : L("Edit task", "Görevi düzenle")) {
                TextField(L("Task name", "Görev adı"), text: $title)
                Stepper(L("Every \(interval) days", "Her \(interval) günde"), value: $interval, in: 1...730)
                DatePicker(L("Next check", "Sonraki kontrol"), selection: $next, displayedComponents: .date)
                Button(L("Save", "Kaydet")) {
                    let task = CustomCareTask(id: editing ?? UUID(), title: String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120)), interval: interval, next: next)
                    store.saveCustom(plantID, task: task); editing = nil; title = ""; interval = 7; next = Date()
                }.disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if editing != nil { Button(L("Cancel", "İptal")) { editing = nil; title = ""; interval = 7; next = Date() } }
            }
        }.navigationTitle(L("Custom care", "Özel bakım")).toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Done", "Bitti")) { dismiss() } } }
    }
}

struct CareHistoryEditor: View {
    @EnvironmentObject var store: PlantStore
    @Environment(\.dismiss) var dismiss
    let plantID: UUID
    @State private var draft: CareEvent?
    @State private var remove: CareEvent?
    @State private var undo: Plant?
    var body: some View {
        List {
            Section {
                Text(L("Journal corrections to the latest watering recalculate the next soil check and reset learning. Other care reminder dates remain unchanged; adjust those plans if necessary.", "Son sulama kaydındaki düzeltme sonraki toprak kontrolünü yeniden hesaplar ve öğrenmeyi sıfırlar. Diğer bakım hatırlatıcı tarihleri değişmez; gerekirse planı düzenle.")).font(.caption).foregroundStyle(.secondary)
                Button { draft = CareEvent(date: Date(), kind: .watering) } label: { Label(L("Add past care", "Geçmiş bakım ekle"), systemImage: "plus.circle") }
                if let undo {
                    Button { if store.save(undo) { self.undo = nil } } label: { Label(L("Undo last correction", "Son düzeltmeyi geri al"), systemImage: "arrow.uturn.backward") }
                }
            }
            Section(L("Care journal", "Bakım günlüğü")) {
                ForEach((store.plant(plantID)?.events ?? []).sorted { $0.date > $1.date }) { event in
                    Button { draft = event } label: { CareEventRow(event: event) }.buttonStyle(.plain)
                        .swipeActions { Button(role: .destructive) { remove = event } label: { Label(L("Delete", "Sil"), systemImage: "trash") } }
                }
            }
        }.navigationTitle(L("Care history", "Bakım geçmişi"))
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Done", "Bitti")) { dismiss() } } }
            .sheet(item: $draft) { event in
                NavigationStack {
                    CareEventEditor(event: event, isNew: store.plant(plantID)?.events.contains(where: { $0.id == event.id }) != true) { changed in
                        if let before = store.plant(plantID), store.correctCare(plantID, event: changed, remove: false) { undo = before }
                        draft = nil
                    }
                }
            }
            .confirmationDialog(L("Delete this record?", "Bu kayıt silinsin mi?"), isPresented: Binding(get: { remove != nil }, set: { if !$0 { remove = nil } }), titleVisibility: .visible) {
                Button(L("Delete", "Sil"), role: .destructive) {
                    if let event = remove, let before = store.plant(plantID), store.correctCare(plantID, event: event, remove: true) { undo = before }
                    remove = nil
                }
                Button(L("Cancel", "İptal"), role: .cancel) { remove = nil }
            }
    }
}
struct CareEventEditor: View {
    @Environment(\.dismiss) var dismiss
    @State var event: CareEvent
    let isNew: Bool
    let save: (CareEvent) -> Void
    var body: some View {
        Form {
            Section {
                if isNew {
                    Picker(L("Care type", "Bakım türü"), selection: $event.kind) {
                        ForEach([CareKind.watering] + CarePlan.kinds, id: \.self) { kind in Text(kind.title).tag(kind) }
                    }
                } else { Label(event.displayTitle, systemImage: event.kind.symbol) }
                DatePicker(L("Date", "Tarih"), selection: $event.date, in: ...Date())
                if event.kind == .watering {
                    TextField(L("Water amount (mL, optional)", "Su miktarı (mL, isteğe bağlı)"), text: $event.note).keyboardType(.decimalPad)
                }
                TextField(L("Notes", "Notlar"), text: Binding(get: { event.userNote ?? "" }, set: { event.userNote = $0 }), axis: .vertical).lineLimit(3...6)
            }
        }.navigationTitle(L("Edit care", "Bakımı düzenle"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(L("Cancel", "İptal")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Save", "Kaydet")) {
                        if event.kind == .watering { event.note = event.note.replacingOccurrences(of: ",", with: ".") }
                        save(event)
                    }.disabled(event.kind == .watering && !event.note.isEmpty && !(Double(event.note.replacingOccurrences(of: ",", with: ".")).map { $0.isFinite && (0.1...100000).contains($0) } ?? false))
                }
            }
    }
}
struct StreakView: View {
    @EnvironmentObject var store: PlantStore
    var body: some View {
        let streak = CareStreak(plants: store.plants)
        Form {
            Section {
                Label(L("\(streak.current) day care streak", "\(streak.current) günlük bakım serisi"), systemImage: "flame.fill").font(.title2.bold()).foregroundStyle(leaf)
                LabeledContent(L("Longest streak", "En uzun seri"), value: "\(streak.longest)")
                LabeledContent(L("Days with care", "Bakım yapılan günler"), value: "\(streak.total)")
                Text(L("Care only when needed. A streak is not a reason to water more. Demo records are excluded.", "Yalnızca gerektiğinde bakım yap. Seri daha fazla sulamak için bir neden değildir. Test kayıtları hariçtir.")).font(.caption).foregroundStyle(.secondary)
            }
            Section(L("Milestones", "Başarılar")) {
                ForEach([1, 7, 30, 100], id: \.self) { count in
                    Label(L("\(count) care days", "\(count) bakım günü"), systemImage: streak.total >= count ? "medal.fill" : "lock").foregroundStyle(streak.total >= count ? leaf : .secondary)
                }
            }
        }.navigationTitle(L("Care streak", "Bakım serisi"))
    }
}
struct GardenCamera: UIViewControllerRepresentable {
    @Environment(\.dismiss) var dismiss
    let onPhoto: (UIImage) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: GardenCamera
        init(_ parent: GardenCamera) { self.parent = parent }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let photo = info[.originalImage] as? UIImage { parent.onPhoto(photo) }
            parent.dismiss()
        }
    }
}
struct PhotoComparison: View {
    @EnvironmentObject var store: PlantStore
    let plantID: UUID
    @State private var first: UUID?
    @State private var second: UUID?
    private var photos: [CareEvent] { (store.plant(plantID)?.events ?? []).filter { $0.photo != nil }.sorted { $0.date < $1.date } }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: 8) {
                    panel(first, title: L("Before", "Önce"))
                    panel(second, title: L("After", "Sonra"))
                }
                Picker(L("Before", "Önce"), selection: $first) {
                    ForEach(photos) { event in Text(event.date.formatted(date: .abbreviated, time: .shortened)).tag(Optional(event.id)) }
                }.pickerStyle(.menu)
                Picker(L("After", "Sonra"), selection: $second) {
                    ForEach(photos) { event in Text(event.date.formatted(date: .abbreviated, time: .shortened)).tag(Optional(event.id)) }
                }.pickerStyle(.menu)
            }.padding(16)
        }.navigationTitle(L("Compare photos", "Fotoğrafları karşılaştır"))
            .onAppear { if first == nil { first = photos.first?.id; second = photos.last?.id } }
    }
    private func panel(_ id: UUID?, title: String) -> some View {
        VStack {
            Text(title).font(.headline)
            if let event = photos.first(where: { $0.id == id }), let image = store.image(event.photo) {
                Image(uiImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12))
                Text(event.date.formatted(date: .abbreviated, time: .omitted)).font(.caption)
            }
        }.frame(maxWidth: .infinity)
    }
}
struct GrowthVideoButton: View {
    @EnvironmentObject var store: PlantStore
    let entries: [CareEvent]
    @State private var busy = false
    @State private var output: URL?
    @State private var failed = false
    var body: some View {
        VStack(alignment: .leading) {
            Button {
                busy = true; failed = false
                let names = Array(entries.reversed().compactMap(\.photo).suffix(30))
                let files = names.compactMap { store.photoURL($0) }
                Task {
                    do { output = try await Task.detached(priority: .userInitiated) { try GrowthMovie.render(files) }.value }
                    catch { failed = true }
                    busy = false
                }
            } label: { Label(busy ? L("Creating video…", "Video oluşturuluyor…") : L("Create growth video", "Gelişim videosu oluştur"), systemImage: "film") }.buttonStyle(.bordered).disabled(busy)
            if busy { ProgressView() }
            if let output { ShareLink(item: output) { Label(L("Share video", "Videoyu paylaş"), systemImage: "square.and.arrow.up") } }
            if failed { Text(L("Video could not be created.", "Video oluşturulamadı.")).font(.caption).foregroundStyle(.secondary) }
            Text(L("Up to 30 recent photos, one second per image, no audio.", "En fazla son 30 fotoğraf, fotoğraf başına bir saniye, sessiz.")).font(.caption).foregroundStyle(.secondary)
        }
    }
}
enum GrowthMovie {
    static func render(_ files: [URL]) throws -> URL {
        guard files.count >= 2 else { throw CocoaError(.fileReadUnknown) }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PlantCare-\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let size = 720
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size, AVVideoHeightKey: size])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: size, kCVPixelBufferHeightKey as String: size])
        guard writer.canAdd(input) else { throw CocoaError(.fileWriteUnknown) }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        var frames = 0
        do {
            for file in files {
                guard let image = UIImage(contentsOfFile: file.path), let pool = adaptor.pixelBufferPool else { continue }
                var value: CVPixelBuffer?
                guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &value) == kCVReturnSuccess, let buffer = value else { throw CocoaError(.fileWriteUnknown) }
                CVPixelBufferLockBaseAddress(buffer, [])
                if let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: size, height: size, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue), let cg = image.cgImage {
                    context.setFillColor(UIColor.black.cgColor); context.fill(CGRect(x: 0, y: 0, width: size, height: size))
                    let scale = min(CGFloat(size) / CGFloat(cg.width), CGFloat(size) / CGFloat(cg.height))
                    let w = CGFloat(cg.width) * scale, h = CGFloat(cg.height) * scale
                    context.draw(cg, in: CGRect(x: (CGFloat(size) - w)/2, y: (CGFloat(size) - h)/2, width: w, height: h))
                }
                CVPixelBufferUnlockBaseAddress(buffer, [])
                for _ in 0..<12 {
                    let deadline = Date().addingTimeInterval(10)
                    while !input.isReadyForMoreMediaData && writer.status == .writing && Date() < deadline { Thread.sleep(forTimeInterval: 0.01) }
                    guard input.isReadyForMoreMediaData, adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(frames), timescale: 12)) else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
                    frames += 1
                }
            }
            guard frames >= 24 else { throw CocoaError(.fileReadUnknown) }
            writer.endSession(atSourceTime: CMTime(value: Int64(frames), timescale: 12))
            input.markAsFinished()
            let done = DispatchSemaphore(value: 0)
            writer.finishWriting { done.signal() }
            guard done.wait(timeout: .now() + 30) == .success, writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
            return url
        } catch { writer.cancelWriting(); try? FileManager.default.removeItem(at: url); throw error }
    }
}
struct LocalBackupControls: View {
    @EnvironmentObject var store: PlantStore
    @AppStorage("automaticLocalBackup") private var enabled = false
    let preview: (GardenBackup) -> Void
    @State private var failed = false
    var body: some View {
        Toggle(L("Daily local snapshot", "Günlük yerel yedek"), isOn: $enabled)
        Text(L("Keeps up to three daily snapshots on this device when the app is active or records change. Does not protect against uninstall or device loss.", "Uygulama açıkken veya kayıtlar değişirken bu cihazda en fazla üç günlük yedek saklar. Silinme veya cihaz kaybına karşı korumaz.")).font(.caption).foregroundStyle(.secondary)
        Button(L("Create snapshot now", "Şimdi yerel yedek al")) { if !store.snapshot(force: true) { failed = true } }
        if let last = store.localSnapshots.first {
            Button(L("Preview latest local backup", "Son yerel yedeği incele")) {
                do { preview(try JSONDecoder().decode(GardenBackup.self, from: Data(contentsOf: last))) } catch { failed = true }
            }
        }
        if failed { Text(L("Local backup unavailable.", "Yerel yedek kullanılamıyor.")).font(.caption).foregroundStyle(.secondary) }
    }
}
