import HealthKit
import SwiftUI

enum Metric: String, CaseIterable, Identifiable {
  case sleep = "Sleep"
  case resting = "Resting pulse"
  case variability = "HRV"
  var id: String { rawValue }
  var type: HKSampleType {
    switch self {
    case .sleep: return HKCategoryType(.sleepAnalysis)
    case .resting: return HKQuantityType(.restingHeartRate)
    case .variability: return HKQuantityType(.heartRateVariabilitySDNN)
    }
  }
}

@MainActor
final class Health: ObservableObject {
  private let store = HKHealthStore()
  private var observers: [HKObserverQuery] = []
  private var revision = 0
  @Published private(set) var selected = Set(
    Metric.allCases.filter { UserDefaults.standard.bool(forKey: $0.rawValue) })
  @Published private(set) var intervals: [DateInterval] = []
  @Published private(set) var values: [Metric: Double] = [:]
  @Published var status = ""

  func set(_ metric: Metric, enabled: Bool) async {
    if enabled {
      guard HKHealthStore.isHealthDataAvailable() else {
        status = "Apple Health is unavailable here. Manual logging still works."
        return
      }
      do { try await store.requestAuthorization(toShare: [], read: [metric.type]) } catch {
        status = "Couldn’t request access. Try again in Settings."
        return
      }
      selected.insert(metric)
    } else {
      selected.remove(metric)
    }
    UserDefaults.standard.set(enabled, forKey: metric.rawValue)
    start()
  }

  func start() {
    for observer in observers { store.stop(observer) }
    observers.removeAll()
    for metric in selected {
      let observer = HKObserverQuery(sampleType: metric.type, predicate: nil) {
        [weak self] _, done, _ in
        Task { @MainActor in
          self?.refresh()
          done()
        }
      }
      observers.append(observer)
      store.execute(observer)
    }
    refresh()
  }

  // A bounded replacement snapshot handles removals and repeated deliveries.
  // Keep Apple Health data in memory only. No raw sample is serialized.
  func refresh() {
    #if DEBUG && targetEnvironment(simulator)
      if PreviewRoute.screen != nil { return }
    #endif
    revision += 1
    let generation = revision
    intervals = []
    values = [:]
    status = ""
    let now = Date()
    let today = Calendar.current.startOfDay(for: now)
    for metric in selected {
      let sleep = metric == .sleep
      let from = sleep ? today.addingTimeInterval(-36 * 3600) : today
      let predicate = HKQuery.predicateForSamples(
        withStart: from, end: now, options: .strictEndDate)
      let query = HKSampleQuery(
        sampleType: metric.type, predicate: predicate,
        limit: sleep ? HKObjectQueryNoLimit : 1,
        sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
      ) {
        [weak self] _, results, error in
        Task { @MainActor in
          guard let self, self.revision == generation else { return }
          if error != nil {
            self.status = "Some readings are unavailable. Try again after unlocking."
            return
          }
          if sleep {
            let asleep = [
              HKCategoryValueSleepAnalysis.asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM,
            ].map { $0.rawValue }
            self.intervals = (results as? [HKCategorySample] ?? []).compactMap {
              guard asleep.contains($0.value), $0.startDate < $0.endDate else { return nil }
              return DateInterval(start: $0.startDate, end: $0.endDate)
            }
          } else if let sample = results?.first as? HKQuantitySample {
            let unit: HKUnit =
              metric == .resting
              ? HKUnit.count().unitDivided(by: .minute()) : .secondUnit(with: .milli)
            self.values[metric] = sample.quantity.doubleValue(for: unit)
          }
        }
      }
      store.execute(query)
    }
  }
}
