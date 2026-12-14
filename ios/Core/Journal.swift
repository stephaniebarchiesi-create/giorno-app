import Foundation

struct CheckIn: Codable, Identifiable, Equatable {
  var id = UUID()
  var date = Date()
  var zone = TimeZone.current.identifier
  var energy: Int?
  var fatigue: Int?
  var pain: Int?
  var notes = ""
  var restStart: Date?
  var restEnd: Date?

  var day: String { Self.day(date, zone) }

  static func day(_ date: Date, _ zone: String) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
  }

  var valid: Bool {
    guard TimeZone(identifier: zone) != nil, (Date.distantPast...Date.distantFuture).contains(date),
      (1...5).contains(energy ?? 1), (0...4).contains(fatigue ?? 0),
      (0...4).contains(pain ?? 0), notes.utf8.count <= 16000
    else { return false }
    switch (restStart, restEnd) {
    case (nil, nil):
      return energy != nil || pain != nil || fatigue != nil
        || !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case let (start?, end?):
      return start >= Date.distantPast && end <= Date.distantFuture && start < end
        && end.timeIntervalSince(start) <= 86400
    default: return false
    }
  }
}

enum JournalError: Error { case invalid, conflict, tooLarge }

struct Journal: Codable, Equatable {
  private(set) var version = 1
  private(set) var entries: [CheckIn] = []
  static let limit = 16 * 1024 * 1024

  mutating func save(_ entry: CheckIn) throws {
    guard entry.valid else { throw JournalError.invalid }
    entries.removeAll { $0.id == entry.id }
    entries.append(entry)
    entries.sort { $0.date > $1.date }
  }

  func encoded() throws -> Data {
    let bytes = try JSONEncoder().encode(self)
    guard bytes.count <= Self.limit else { throw JournalError.tooLarge }
    return bytes
  }

  static func decode(_ bytes: Data) throws -> Journal {
    guard bytes.count <= limit else { throw JournalError.tooLarge }
    var journal = try JSONDecoder().decode(Self.self, from: bytes)
    guard journal.version == 1, journal.entries.allSatisfy({ $0.valid }),
      Set(journal.entries.map { $0.id }).count == journal.entries.count
    else { throw JournalError.invalid }
    journal.entries.sort { $0.date > $1.date }
    return journal
  }

  // A restore never overwrites newer work or silently drops conflicting edits.
  func merging(_ imported: Journal) throws -> Journal {
    var result = self
    let existing = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
    for item in imported.entries {
      if let current = existing[item.id] {
        guard current == item else { throw JournalError.conflict }
      } else {
        result.entries.append(item)
      }
    }
    result.entries.sort { $0.date > $1.date }
    return result
  }

  func energy(on day: String) -> Int? {
    entries.first { $0.day == day && $0.energy != nil }?.energy
  }

  // Give each prior observed day equal weight, regardless of check-in count.
  func baseline(before now: Date, calendar: Calendar) -> Double? {
    let zone = calendar.timeZone.identifier
    let today = CheckIn.day(now, zone)
    let from = CheckIn.day(calendar.date(byAdding: .day, value: -30, to: now)!, zone)
    var days: [String: [Double]] = [:]
    for item in entries {
      guard let value = item.energy, item.day >= from && item.day < today else { continue }
      days[item.day, default: []].append(Double(value))
    }
    guard days.count >= 3 else { return nil }
    return days.values.map { $0.reduce(0, +) / Double($0.count) }.reduce(0, +) / Double(days.count)
  }

  var sleep: [DateInterval] {
    entries.compactMap { item in
      guard let start = item.restStart, let end = item.restEnd else { return nil }
      return DateInterval(start: start, end: end)
    }
  }
}

enum Sleep {
  // Merge first so consecutive stages spanning midnight stay together.
  static func episodes(_ intervals: [DateInterval]) -> [DateInterval] {
    var merged: [DateInterval] = []
    for item in intervals.sorted(by: { $0.start < $1.start }) where item.duration > 0 {
      if let last = merged.last, last.end >= item.start {
        merged[merged.count - 1] = DateInterval(start: last.start, end: max(item.end, last.end))
      } else {
        merged.append(item)
      }
    }
    return merged
  }

  static func minutes(_ intervals: [DateInterval], wakingOn date: Date, calendar: Calendar) -> Int?
  {
    // Keep brief wake-ups within one sleep session, without counting awake minutes.
    var wake: Date?
    var nextStart: Date?
    var seconds = 0.0
    for interval in episodes(intervals).reversed() {
      if nextStart == nil || nextStart!.timeIntervalSince(interval.end) > 90 * 60 {
        wake = interval.end
      }
      if let wake, calendar.isDate(wake, inSameDayAs: date) { seconds += interval.duration }
      nextStart = interval.start
    }
    return seconds > 0 ? Int((seconds / 60).rounded()) : nil
  }
}
