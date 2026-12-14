import SwiftUI

struct SettingsPage: View {
  @EnvironmentObject private var health: Health
  @State private var requesting = false

  var body: some View {
    Page(name: "Settings") {
      Text("Apple Health").font(.system(.title2, design: .serif))
      VStack(alignment: .leading, spacing: 18) {
        Text(
          "Choose what to read automatically. Readings stay on this phone. Giorno never writes to Apple Health."
        )
        ForEach(Metric.allCases) { metric in
          Toggle(
            metric.rawValue,
            isOn: Binding(
              get: { health.selected.contains(metric) },
              set: { value in
                requesting = true
                Task {
                  await health.set(metric, enabled: value)
                  requesting = false
                }
              })
          ).disabled(requesting)
        }
        Text(
          "A switch requests readings. If access is limited or no measurements exist, you’ll see No data. Manage permissions in Health."
        ).font(.footnote)
        if !health.status.isEmpty { Text(health.status) }
        Button("Refresh readings") { health.refresh() }.foregroundStyle(Color.lavender)
      }.panel()
      RecoveryPanel()
    }
  }
}

struct RecoveryPanel: View {
  @EnvironmentObject var diary: Diary
  @State private var urls: [URL] = []
  @State private var choice: URL?
  @State private var secret = ""
  @State private var generated = ""
  @State private var pending: Journal?
  @State private var message = ""

  var body: some View {
    Text("Offline backup").font(.system(.title2, design: .serif))
    VStack(alignment: .leading, spacing: 14) {
      Text(
        "Check-ins live only on this phone. Before replacing it, save an encrypted copy and keep its recovery code separately. Apple Health readings aren’t included."
      )
      Button("Create encrypted backup") {
        do {
          let archive = try Backup.seal(diary.journal)
          let file = try LocalFiles.folder(.documentDirectory).appendingPathComponent(
            "Giorno-\(UUID().uuidString).giorno")
          try LocalFiles.write(archive.bytes, to: file)
          generated = archive.code
          reload()
          choice = file
          message = "Created " + file.lastPathComponent
        } catch { message = "Couldn’t create backup. Check available storage." }
      }.disabled(!generated.isEmpty || diary.journal.entries.isEmpty).foregroundStyle(
        Color.lavender)
      if !generated.isEmpty {
        Text("Save this one-time code separately now. Giorno can’t recover it.").bold()
        Text(generated).font(.body.monospaced()).textSelection(.enabled).privacySensitive()
        Button("I saved the code") { generated = "" }.foregroundStyle(Color.lavender)
      }
      Text(
        "Connect by cable to a trusted Mac. In Finder → iPhone → Files → Giorno, copy the .giorno file to offline storage. To restore, copy it back to Giorno on the replacement phone, then refresh here. Avoid cloud folders."
      ).font(.footnote)
      Button("Refresh backup list") { reload() }.foregroundStyle(Color.lavender)
      ForEach(urls, id: \.self) { url in
        Button {
          choice = url
          secret = ""
        } label: {
          Label(
            url.lastPathComponent, systemImage: choice == url ? "checkmark.circle.fill" : "circle"
          )
          .font(.caption).multilineTextAlignment(.leading)
        }
      }
      if let choice {
        SecureField("Recovery code", text: $secret)
          .textInputAutocapitalization(.never).autocorrectionDisabled().textFieldStyle(
            .roundedBorder)
        Button("Check backup") {
          do {
            let archive = try LocalFiles.restore(choice, code: secret)
            let merged = try diary.journal.merging(archive)
            secret = ""
            if merged.entries.count == diary.journal.entries.count {
              message = "Verified. All check-ins already exist here."
            } else {
              pending = merged
            }
          } catch JournalError.conflict {
            message = "Conflicting edits found. No check-ins were changed."
          } catch { message = "Couldn’t verify this file and code. Nothing was restored." }
        }.disabled(secret.isEmpty).foregroundStyle(Color.lavender)
      }
      if !message.isEmpty { Text(message).font(.footnote) }
    }.panel()
      .onAppear { reload() }
      .confirmationDialog(
        "Restore \((pending?.entries.count ?? diary.journal.entries.count) - diary.journal.entries.count) additional check-ins?",
        isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
        titleVisibility: .visible, presenting: pending
      ) { next in
        Button("Restore without replacing entries") {
          do {
            try diary.commit(next)
            message = "Restored."
          } catch { message = "Couldn’t save the restored journal." }
        }
        Button("Cancel", role: .cancel) {}
      }
  }

  func reload() {
    do { urls = try LocalFiles.archives() } catch { message = "Couldn’t read local backups." }
  }
}
