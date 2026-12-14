import SwiftUI

struct Editor: View {
  @EnvironmentObject private var diary: Diary
  @Environment(\.dismiss) private var dismiss
  @State var item: CheckIn
  @State private var failed = false

  var body: some View {
    NavigationStack {
      Page(
        name: diary.journal.entries.contains(where: { $0.id == item.id })
          ? "Edit check-in" : "Quick log"
      ) {
        Text("Choose as little or as much as you like. Tap again to clear a rating.")
        VStack(alignment: .leading, spacing: 22) {
          DatePicker("Check-in time", selection: $item.date, in: ...Date())
            .labelsHidden().accessibilityLabel("Check-in time")
          if item.zone != TimeZone.current.identifier { Text(item.zone).font(.caption) }
          Rating(title: "Energy · low to high", range: 1...5, value: $item.energy)
          Rating(title: "Fatigue · none to severe", range: 0...4, value: $item.fatigue)
          Rating(title: "Pain · none to severe", range: 0...4, value: $item.pain)
          TextField("Notes", text: $item.notes, axis: .vertical).lineLimit(2...6)
            .padding().background(Color.paper, in: RoundedRectangle(cornerRadius: 10))
          if item.notes.utf8.count > 16000 {
            Text("Please shorten the note.").foregroundStyle(.red)
          }
          Toggle(
            "Add sleep or a nap",
            isOn: Binding(
              get: { item.restStart != nil },
              set: { on in
                item.restStart = on ? item.date.addingTimeInterval(-1800) : nil
                item.restEnd = on ? item.date : nil
              }))
          if let start = item.restStart, let end = item.restEnd {
            DatePicker(
              "Asleep", selection: Binding(get: { start }, set: { item.restStart = $0 }),
              in: ...Date())
            DatePicker(
              "Awake", selection: Binding(get: { end }, set: { item.restEnd = $0 }), in: ...Date())
            if end <= start || end.timeIntervalSince(start) > 86400 {
              Text("Choose an end after the start, within 24 hours.").foregroundStyle(.red)
            }
          }
        }.panel()
        Button {
          do {
            try diary.save(item)
            dismiss()
          } catch { failed = true }
        } label: {
          Text("Save check-in").primaryAction()
        }
        .disabled(!item.valid).opacity(item.valid ? 1 : 0.5)
      }
      .environment(\.timeZone, TimeZone(identifier: item.zone) ?? .gmt)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
      .alert("Couldn’t save. Check storage and try again.", isPresented: $failed) {
        Button("OK") {}
      }
    }.interactiveDismissDisabled(item.valid)
  }
}

struct Rating: View {
  let title: String
  let range: ClosedRange<Int>
  @Binding var value: Int?
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(title).font(.subheadline.bold())
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 5)) {
        ForEach(range, id: \.self) { n in
          Button {
            value = value == n ? nil : n
          } label: {
            Text("\(n)").bold().frame(maxWidth: .infinity, minHeight: 46)
              .foregroundStyle(value == n ? Color.white : Color.ink)
              .background(
                value == n ? Color.lavender : Color.paper, in: RoundedRectangle(cornerRadius: 12))
          }.accessibilityLabel("\(title), \(n)")
            .accessibilityAddTraits(value == n ? .isSelected : [])
        }
      }
    }
  }
}
