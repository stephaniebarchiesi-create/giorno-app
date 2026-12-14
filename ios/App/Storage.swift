import SwiftUI
import UIKit

enum LocalFiles {
  static func folder(_ kind: FileManager.SearchPathDirectory) throws -> URL {
    let manager = FileManager.default
    var url = try manager.url(for: kind, in: .userDomainMask, appropriateFor: nil, create: true)
    if kind == .applicationSupportDirectory {
      url.appendPathComponent("Private", isDirectory: true)
    }
    try manager.createDirectory(at: url, withIntermediateDirectories: true)
    try manager.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try url.setResourceValues(values)
    return url
  }

  static func write(_ bytes: Data, to url: URL) throws {
    try bytes.write(to: url, options: [.atomic, .completeFileProtection])
  }

  static func journalURL() throws -> URL {
    try folder(.applicationSupportDirectory).appendingPathComponent("journal-v1.json")
  }

  static func archives() throws -> [URL] {
    let directory = try folder(.documentDirectory)
    return try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil
    )
    .filter { $0.pathExtension == "giorno" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
  }

  static func restore(_ url: URL, code: String) throws -> Journal {
    let info = try url.resourceValues(forKeys: [
      .fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey,
    ])
    guard info.isRegularFile == true, info.isSymbolicLink != true,
      let size = info.fileSize, size <= Journal.limit + 128
    else { throw JournalError.invalid }
    return try Backup.open(Data(contentsOf: url), code: code)
  }
}

@MainActor
final class Diary: ObservableObject {
  @Published private(set) var journal = Journal()
  @Published private(set) var ready = false
  #if DEBUG
    func loadSample() {
      journal = Diary.sample().journal
      ready = true
    }

    static func sample() -> Diary {
      let diary = Diary()
      for (index, value) in [2, 3, 4, 2, 3, 4, 3, 3].enumerated() {
        let date = Calendar.current.date(byAdding: .day, value: -index, to: Date())!
        try? diary.journal.save(
          CheckIn(date: date, energy: value, fatigue: 3, notes: "Rested after breakfast."))
      }
      return diary
    }
  #endif

  func load() {
    guard UIApplication.shared.isProtectedDataAvailable else {
      ready = false
      return
    }
    do {
      let url = try LocalFiles.journalURL()
      do { journal = try Journal.decode(Data(contentsOf: url)) } catch CocoaError.fileReadNoSuchFile
      { journal = Journal() }
      ready = true
    } catch { ready = false }
  }

  func save(_ entry: CheckIn) throws {
    var next = journal
    try next.save(entry)
    try commit(next)
  }

  func commit(_ next: Journal) throws {
    guard ready && UIApplication.shared.isProtectedDataAvailable else { throw JournalError.invalid }
    #if DEBUG && targetEnvironment(simulator)
      if PreviewRoute.screen != nil { journal = next; return }
    #endif
    try LocalFiles.write(next.encoded(), to: LocalFiles.journalURL())
    journal = next
  }
}
