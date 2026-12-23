import Foundation

// HealthKit UUIDs are stable. Different apps may also record the same session.
struct SessionStamp {
    let id: UUID
    let end: Date
    let duration: Double
    let kind: String
    let source: String

    static func visible(local: [SessionStamp], health: [SessionStamp]) -> Set<UUID> {
        var seen = Set(local.map(\.id)), visible = Set<UUID>()
        var buckets: [Int: [SessionStamp]] = [:]
        func bucket(_ date: Date) -> Int { Int(floor(date.timeIntervalSince1970 / 120)) }
        for item in local { buckets[bucket(item.end), default: []].append(item) }
        for item in health where item.duration > 0 && seen.insert(item.id).inserted {
            let key = bucket(item.end)
            let duplicate = (key-1...key+1).contains { index in
                buckets[index, default: []].contains { other in
                    let tolerance = min(120, item.duration * 0.15)
                    return other.source != item.source && other.kind == item.kind &&
                        abs(other.end.timeIntervalSince(item.end)) <= tolerance &&
                        abs(other.duration - item.duration) <= max(30, tolerance)
                }
            }
            if !duplicate {
                visible.insert(item.id)
                buckets[key, default: []].append(item)
            }
        }
        return visible
    }
}

#if os(iOS)
import HealthKit
import SwiftUI

@MainActor final class HealthKitManager: ObservableObject {
    private let store = HKHealthStore()
    private let owner: Int?
    static let ownerKey = "health.localOwner"
    @Published private(set) var enabled: Bool
    @Published private(set) var requesting = false
    @Published private(set) var records: [Workout] = []
    @Published private(set) var totals: [String] = []
    @Published private(set) var status = ""
    @Published private(set) var revision = UUID()
    private var generation = UUID()
    var available: Bool { owner != nil && HKHealthStore.isHealthDataAvailable() }

    init(owner: Int? = nil) {
        self.owner = owner
        enabled = owner != nil && UserDefaults.standard.object(forKey: Self.ownerKey) as? Int == owner
    }

    private let metrics: [(HKQuantityTypeIdentifier, HKUnit, String)] = [
        (.stepCount, .count(), "steps"), (.appleExerciseTime, .minute(), "exercise min"),
        (.activeEnergyBurned, .kilocalorie(), "active kcal"), (.distanceWalkingRunning, .meter(), "m walked or run")
    ]

    func connect() async {
        guard available, let owner, !requesting else { return }
        requesting = true
        defer { requesting = false }
        let token = generation
        do {
            var types: Set<HKObjectType> = [HKObjectType.workoutType()]
            for (identifier, _, _) in metrics { types.insert(HKQuantityType(identifier)) }
            try await store.requestAuthorization(toShare: [], read: types)
            // A completed prompt does not imply permission to read any particular type.
            guard token == generation, AccountSession.shared.user?.id == owner else { return }
            UserDefaults.standard.set(owner, forKey: Self.ownerKey)
            enabled = true
            revision = UUID()
        } catch { status = "Couldn’t open Health. Check access in the Health app and try again." }
    }

    func disconnect() {
        generation = UUID()
        enabled = false
        UserDefaults.standard.removeObject(forKey: Self.ownerKey)
        clear()
    }

    func clear() {
        records = []; totals = []; status = ""
    }

    func refresh() { revision = UUID() }

    func observe() async {
        guard enabled, available else { return }
        let token = generation
        status = "Checking Apple Health…"
        let query = HKAnchoredObjectQueryDescriptor(predicates: [.workout()], anchor: nil)
        var indexed: [UUID: Workout] = [:]
        do {
            for try await result in query.results(for: store) {
                guard !Task.isCancelled, token == generation, enabled else { return }
                for removed in result.deletedObjects { indexed.removeValue(forKey: removed.uuid) }
                for sample in result.addedSamples where sample.endDate <= .now && sample.duration > 0 {
                    indexed[sample.uuid] = Self.makeWorkout(sample)
                }
                records = indexed.values.sorted { $0.date == $1.date ? $0.id.uuidString < $1.id.uuidString : $0.date > $1.date }
                status = records.isEmpty ? "No shared workouts yet. Check Health access or wait for your Watch to sync." : "Updated at \(Date.now.formatted(date: .omitted, time: .shortened))"
            }
        } catch {
            guard !Task.isCancelled, token == generation else { return }
            records = []
            status = "Workouts unavailable. Unlock your phone and check Health access."
        }
    }

    func updateTotals() async {
        guard enabled, available else { return }
        let token = generation
        repeat {
            let now = Date.now
            let predicate = HKQuery.predicateForSamples(withStart: Calendar.current.startOfDay(for: now), end: now, options: .strictStartDate)
            var labels: [String] = []
            for (identifier, unit, label) in metrics {
                let query = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(identifier), predicate: predicate), options: .cumulativeSum)
                if let stats = try? await query.result(for: store), let value = stats.sumQuantity()?.doubleValue(for: unit) {
                    labels.append("\(Int(value.rounded()).formatted()) \(label)")
                }
                guard !Task.isCancelled, token == generation, enabled else { return }
            }
            totals = labels
            do { try await Task.sleep(for: .seconds(300)) } catch { return }
        } while !Task.isCancelled
    }

    static func makeWorkout(_ sample: HKWorkout) -> Workout {
        let details: (String, WorkoutType?) = switch sample.workoutActivityType {
        case .running: ("Run", .cardio)
        case .walking: ("Walk", .cardio)
        case .cycling: ("Cycling", .cardio)
        case .swimming: ("Swim", .cardio)
        case .hiking: ("Hike", .cardio)
        case .rowing: ("Rowing", .cardio)
        case .elliptical: ("Elliptical", .cardio)
        case .stairClimbing: ("Stair climbing", .cardio)
        case .traditionalStrengthTraining, .functionalStrengthTraining: ("Strength training", .strength)
        case .highIntensityIntervalTraining: ("Intervals", .hiit)
        case .yoga: ("Yoga", .yoga)
        case .flexibility: ("Flexibility", .mobility)
        case .pilates: ("Pilates", nil)
        default: ("Workout", nil)
        }
        let energy = sample.statistics(for: HKQuantityType(.activeEnergyBurned))?.sumQuantity()?.doubleValue(for: .kilocalorie())
        // Unattached presentation models only. Never insert into SwiftData or submit to Django.
        let row = Workout(id: sample.uuid, name: details.0, type: details.1 ?? .cardio, durationMinutes: Int((sample.duration / 60).rounded()), caloriesBurned: Int((energy ?? 0).rounded()), date: sample.endDate)
        if details.1 == nil { row.typeRaw = "Other" }
        let revision: HKSourceRevision? = sample.sourceRevision
        row.healthSource = revision?.source.bundleIdentifier ?? "Health"
        row.healthSeconds = sample.duration
        row.healthWatch = revision?.productType?.hasPrefix("Watch") == true || sample.device?.model == "Watch"
        return row
    }

    func merged(_ local: [Workout]) -> [Workout] {
        guard enabled, !records.isEmpty else { return local }
        let ids = SessionStamp.visible(local: local.map(\.stamp), health: records.map(\.stamp))
        return (local + records.filter { ids.contains($0.id) }).sorted { $0.date > $1.date }
    }
}

struct HealthConnection: View {
    @EnvironmentObject private var health: HealthKitManager
    var controls = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Apple Health & Watch", systemImage: "applewatch").font(.headline)
            if !health.available {
                Text("Apple Health isn’t available here. You can still log workouts.")
            } else if health.enabled {
                if !health.totals.isEmpty { Text("Today · " + health.totals.joined(separator: " · ")) }
                Text(health.status).font(.footnote).foregroundStyle(.secondary)
                if controls {
                    Text("Only shared data appears. Manage permissions in Health. Disconnecting clears this view, not Apple Health or previously synced account records.").font(.footnote)
                    Button("Refresh") { health.refresh() }
                    Button("Disconnect Apple Health", role: .destructive) { health.disconnect() }
                }
            } else {
                Text("See workouts from this phone’s Health app, including Apple Watch, plus daily activity. Only connect your own device. Read-only, on this device, not sent to Coach or your account.").font(.footnote)
                Button(health.requesting ? "Opening Health…" : "Connect Apple Health") { Task { await health.connect() } }.disabled(health.requesting)
                if !health.status.isEmpty { Text(health.status).font(.footnote) }
            }
        }.buttonStyle(.bordered)
    }
}
#endif
