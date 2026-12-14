import SwiftUI

extension Color {
  static let paper = Color(red: 0.96, green: 0.94, blue: 0.91)
  static let tile = Color(red: 0.98, green: 0.97, blue: 0.95)
  static let moss = Color(red: 0.25, green: 0.40, blue: 0.32)
  static let mintPaper = Color(red: 0.86, green: 0.91, blue: 0.87)
  static let lavender = Color(red: 0.43, green: 0.37, blue: 0.55)
  static let ink = Color(red: 0.18, green: 0.16, blue: 0.13)
}

extension View {
  func panel(_ color: Color = .tile) -> some View {
    padding(18).frame(maxWidth: .infinity, alignment: .leading)
      .background(color, in: RoundedRectangle(cornerRadius: 17))
  }
  func primaryAction() -> some View {
    font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 55)
      .background(Color.lavender, in: RoundedRectangle(cornerRadius: 16))
  }
}

@main
struct GiornoApp: App {
  @StateObject private var diary = Diary()
  @StateObject private var health = Health()
  @Environment(\.scenePhase) private var phase

  var body: some Scene {
    WindowGroup {
      Group {
        if diary.ready {
          Dashboard()
        } else {
          ContentUnavailableView {
            Label("Giorno is locked", systemImage: "lock")
          } description: {
            Text(
              "Unlock this phone and try again. If your journal cannot be read, it will stay untouched."
            )
          } actions: {
            Button("Try again") { diary.load() }
          }
        }
      }
      .environmentObject(diary).environmentObject(health)
      .tint(.lavender).preferredColorScheme(.light)
      .privacySensitive()
      .onAppear {
        #if DEBUG && targetEnvironment(simulator)
          if PreviewRoute.screen != nil {
            diary.loadSample()
            return
          }
        #endif
        diary.load()
        health.start()
      }
      .onChange(of: phase) { _, next in
        if next == .active { health.refresh() }
      }
    }
  }
}

struct Page<Content: View>: View {
  var name: String
  @ViewBuilder var content: () -> Content
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        HStack {
          Text("Giorno").font(.system(.title2, design: .serif)).foregroundStyle(Color.moss)
          Spacer()
          Text(Date.now, format: .dateTime.weekday().day().month())
            .font(.caption.bold()).textCase(.uppercase)
        }
        Text(name).font(.system(.largeTitle, design: .serif))
        content()
      }.padding(20).foregroundStyle(Color.ink)
    }.background(Color.paper)
  }
}

struct Dashboard: View {
  @EnvironmentObject var diary: Diary
  @EnvironmentObject var health: Health
  @Environment(\.scenePhase) var phase
  @State private var editing: CheckIn?
  @State private var now = Date()
  @State private var tab = 0

  var body: some View {
    TabView(selection: $tab) {
      Page(name: "Today") {
        EnergyCard(journal: diary.journal, now: now)
        Button {
          editing = CheckIn()
        } label: {
          Label("Quick log", systemImage: "plus").primaryAction()
        }
        HealthCard(now: now)
        if health.selected.isEmpty {
          Button("Connect Apple Health") { tab = 2 }.foregroundStyle(Color.lavender)
        }
        ForEach(
          diary.journal.entries.filter { $0.day == CheckIn.day(now, TimeZone.current.identifier) }
        ) {
          entry in entryRow(entry)
        }
      }.tabItem { Label("Today", systemImage: "sun.max") }.tag(0)
      Page(name: "History") {
        Text(
          diary.journal.entries.isEmpty
            ? "Your check-ins will appear here." : "Tap a check-in to edit it.")
        ForEach(diary.journal.entries) { entry in entryRow(entry) }
      }.tabItem { Label("History", systemImage: "calendar") }.tag(1)
      SettingsPage().tabItem { Label("Settings", systemImage: "gearshape") }.tag(2)
    }
    #if DEBUG && targetEnvironment(simulator)
    .onAppear {
      if PreviewRoute.screen == "History" { tab = 1 }
      if PreviewRoute.screen == "Editor" { editing = CheckIn(energy: 2, fatigue: 3) }
    }
    #endif
    .sheet(item: $editing) { item in
      Editor(item: item).privacySensitive()
        .overlay { if phase != .active { Color.paper.ignoresSafeArea() } }
    }
    .onReceive(
      NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
    ) { _ in
      now = Date()
      health.refresh()
    }
    .onChange(of: phase) { _, value in if value == .active { now = Date() } }
    .overlay { if phase != .active { Color.paper.ignoresSafeArea() } }
  }

  func entryRow(_ entry: CheckIn) -> some View {
    Button {
      editing = entry
    } label: {
      VStack(alignment: .leading, spacing: 10) {
        Text(entry.date, format: .dateTime.weekday().month().day().year().hour().minute())
          .environment(\.timeZone, TimeZone(identifier: entry.zone) ?? .gmt)
          .font(.headline)
        if entry.zone != TimeZone.current.identifier { Text(entry.zone).font(.caption) }
        if let energy = entry.energy {
          Text("Energy  \(energy) / 5").foregroundStyle(Color.lavender)
        }
        if let fatigue = entry.fatigue { Text("Fatigue  \(fatigue) / 4") }
        if let pain = entry.pain { Text("Pain  \(pain) / 4") }
        if let a = entry.restStart, let b = entry.restEnd {
          Text("Sleep  \(Int(b.timeIntervalSince(a)/60)) min")
        }
        if !entry.notes.isEmpty { Text(entry.notes).lineLimit(3) }
      }.panel()
    }.buttonStyle(.plain)
  }
}

struct EnergyCard: View {
  let journal: Journal
  let now: Date
  var body: some View {
    let value = journal.energy(on: CheckIn.day(now, TimeZone.current.identifier))
    VStack(alignment: .leading, spacing: 14) {
      Text("ENERGY").font(.caption.bold()).foregroundStyle(Color.moss)
      Text(
        value.map { ["Very low", "Low", "Moderate", "Good", "High"][$0 - 1] + " today" }
          ?? "How are you feeling?"
      )
      .font(.system(.title, design: .serif))
      HStack {
        ForEach(1...5, id: \.self) { n in
          Capsule().fill(Color.moss.opacity(n <= (value ?? 0) ? 1 : 0.16)).frame(height: 9)
        }
      }.accessibilityElement().accessibilityLabel(
        value.map { "Energy \($0) out of 5" } ?? "Energy not logged")
      if let avg = journal.baseline(before: now, calendar: .current) {
        Text("Your recent average is \(avg, specifier: "%.1f") out of 5.")
      } else {
        Text("Your average appears after three logged days in the last month.")
      }
    }.panel(.mintPaper)
  }
}

struct HealthCard: View {
  @EnvironmentObject var diary: Diary
  @EnvironmentObject var health: Health
  let now: Date
  var body: some View {
    let sleep = Sleep.minutes(
      diary.journal.sleep + health.intervals, wakingOn: now, calendar: .current)
    Text("Sleep & Apple Health").font(.system(.title2, design: .serif))
    VStack(alignment: .leading, spacing: 8) {
      Text("Sleep including naps").font(.subheadline.bold())
      Text(sleep.map { "\($0/60) h \($0%60) min" } ?? "No data").font(
        .system(.title, design: .serif))
      Text("Intervals ending today, including manual logs.").font(.caption)
    }.panel()
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140))]) {
      ForEach([Metric.resting, .variability]) { metric in
        VStack(alignment: .leading, spacing: 8) {
          Text(metric.rawValue).font(.subheadline.bold())
          Text(
            health.values[metric].map {
              String(format: "%.0f", $0) + (metric == .resting ? " bpm" : " ms")
            } ?? "No data"
          )
          .font(.system(.title2, design: .serif))
        }.panel()
      }
    }
    Text("Missing data is okay. Log what you can.").font(.subheadline)
  }
}

#if DEBUG
  #Preview("Synthetic Today") {
    Dashboard().environmentObject(Diary.sample()).environmentObject(Health())
      .tint(.lavender).preferredColorScheme(.light)
  }
#endif

#if DEBUG && targetEnvironment(simulator)
  enum PreviewRoute {
    static var screen: String? { UserDefaults.standard.string(forKey: "GiornoPreview") }
  }
#endif
