import XCTest

@testable import GiornoCore

final class JournalTests: XCTestCase {
  let now = Date(timeIntervalSince1970: 1_704_103_200)
  var calendar: Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = .gmt
    return cal
  }
  func day(_ offset: Int, energy: Int? = nil) -> CheckIn {
    CheckIn(date: now.addingTimeInterval(Double(offset) * 86400), zone: "UTC", energy: energy)
  }
  func testOptionalFieldsAndZero() throws {
    var log = Journal()
    XCTAssertThrowsError(try log.save(day(0)))
    var entry = day(0)
    entry.pain = 0
    try log.save(entry)
    XCTAssertNil(log.energy(on: entry.day))
    XCTAssertEqual(log.entries.first?.pain, 0)
    XCTAssertThrowsError(try log.save(day(0, energy: 6)))
  }
  func testEditsAndRelaunch() throws {
    var log = Journal()
    var entry = day(-2, energy: 2)
    try log.save(entry)
    entry.notes = "Synthetic diary"
    entry.date = now
    try log.save(entry)
    try log.save(day(-1, energy: 4))
    let restored = try Journal.decode(log.encoded())
    XCTAssertEqual(restored.entries, [entry, log.entries[1]])
    XCTAssertEqual(restored.entries.count, 2)
  }
  func testBaselineIsDailyAndIgnoresToday() throws {
    var log = Journal()
    for i in [-1, -2, -31, 0] { try log.save(day(i, energy: 5)) }
    XCTAssertNil(log.baseline(before: now, calendar: calendar))
    try log.save(day(-2, energy: 1))
    try log.save(day(-30, energy: 1))
    XCTAssertEqual(log.baseline(before: now, calendar: calendar), 3)
  }
  func testOriginalDayAcrossZones() {
    let moment = Date(timeIntervalSince1970: 1_704_070_800)
    XCTAssertEqual(CheckIn.day(moment, "America/Los_Angeles"), "2023-12-31")
    XCTAssertEqual(CheckIn.day(moment, "Asia/Tokyo"), "2024-01-01")
  }
  func testNightNapsOverlapsAndMissingSleep() {
    let midnight = calendar.startOfDay(for: now)
    func hours(_ start: Int, _ duration: Int) -> DateInterval {
      DateInterval(
        start: midnight.addingTimeInterval(Double(start) * 3600), duration: Double(duration) * 3600)
    }
    let series = [
      hours(-2, 3), hours(1, 5), hours(13, 1), hours(13, 1), hours(0, 3), hours(-10, 1),
    ]
    XCTAssertEqual(Sleep.minutes(series, wakingOn: now, calendar: calendar), 540)
    XCTAssertNil(Sleep.minutes([], wakingOn: now, calendar: calendar))
  }
  func testAwakeGapAcrossMidnight() {
    let midnight = calendar.startOfDay(for: now)
    let before = DateInterval(start: midnight.addingTimeInterval(-5400), duration: 3600)
    let after = DateInterval(start: midnight.addingTimeInterval(600), duration: 7200)
    XCTAssertEqual(Sleep.minutes([before, after], wakingOn: now, calendar: calendar), 180)
  }
  func testSleepOnlyAndInvalidInterval() throws {
    var log = Journal()
    var nap = day(0)
    nap.restStart = now
    nap.restEnd = now.addingTimeInterval(1800)
    try log.save(nap)
    XCTAssertEqual(log.sleep.first?.duration, 1800)
    nap.restEnd = now
    XCTAssertThrowsError(try log.save(nap))
    XCTAssertEqual(log.sleep.first?.duration, 1800)
  }
  func testDSTUsesElapsedTime() {
    let f = ISO8601DateFormatter()
    let interval = DateInterval(
      start: f.date(from: "2024-03-10T01:00:00-05:00")!,
      end: f.date(from: "2024-03-10T04:00:00-04:00")!)
    XCTAssertEqual(Sleep.minutes([interval], wakingOn: interval.end, calendar: calendar), 120)
  }
  func testRestoreRejectsConflictsAndDamagedRecords() throws {
    var log = Journal()
    var a = day(-1, energy: 2)
    try log.save(a)
    XCTAssertEqual(try log.merging(log), log)
    var newer = log
    a.energy = 3
    try newer.save(a)
    XCTAssertThrowsError(try newer.merging(log))
    XCTAssertEqual(newer.entries.first?.energy, 3)
    XCTAssertThrowsError(try Journal.decode(log.encoded().dropLast()))
  }
  func testRejectsDuplicateAndUnknownJournalVersions() throws {
    let row = String(decoding: try JSONEncoder().encode(day(0, energy: 4)), as: UTF8.self)
    let duplicate = #"{"version":1,"entries":[\#(row),\#(row)]}"#
    let unknown = #"{"version":2,"entries":[]}"#
    for payload in [duplicate, unknown] {
      XCTAssertThrowsError(try Journal.decode(Data(payload.utf8)))
    }
  }

  #if canImport(CryptoKit) || os(Linux) && CRYPTO_TEST
    func testRestoreAddsOnlyMissingEntries() throws {
      var old = Journal()
      try old.save(day(-2, energy: 2))
      var live = old
      try live.save(day(0, energy: 4))
      try old.save(day(-1, energy: 1))
      let backup = try Backup.seal(old)
      let restored = try live.merging(Backup.open(backup.bytes, code: backup.code))
      XCTAssertEqual(restored.entries.map { $0.energy }, [4, 1, 2])
      XCTAssertEqual(try restored.merging(old), restored)
      XCTAssertEqual(live.entries.count, 2)
    }

    func testRejectsCorruptedArchiveMetadata() throws {
      let archive = try Backup.seal(Journal())
      var damaged = archive.bytes
      damaged[0] ^= 1
      XCTAssertThrowsError(try Backup.open(damaged, code: archive.code))
      XCTAssertThrowsError(try Backup.open(archive.bytes, code: "invalid"))
      XCTAssertThrowsError(try Backup.open(archive.bytes.prefix(10), code: archive.code))
    }

    func testEncryptedRestore() throws {
      var log = Journal()
      try log.save(day(0, energy: 2))
      let first = try Backup.seal(log)
      let second = try Backup.seal(log)
      XCTAssertNotEqual(first.code, second.code)
      XCTAssertEqual(try Backup.open(first.bytes, code: first.code), log)
      XCTAssertThrowsError(try Backup.open(first.bytes, code: second.code))
      var damaged = first.bytes
      damaged[20] ^= 1
      XCTAssertThrowsError(try Backup.open(damaged, code: first.code))
      XCTAssertThrowsError(try Backup.open(first.bytes.dropLast(), code: first.code))
    }
  #endif
}
