import Foundation
import HealthKit

struct HealthSummary {
    let steps: Int
    let activeMinutes: Int
    let caloriesBurned: Int
    let distanceKilometers: Double
}

enum HealthKitError: LocalizedError {
    case unavailable
    case missingQuantityType(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            "Health data is not available on this device."
        case .missingQuantityType(let identifier):
            "HealthKit quantity type is unavailable: \(identifier)."
        }
    }
}

final class HealthKitManager {
    private let healthStore = HKHealthStore()

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    func requestReadAuthorization() async throws {
        guard isHealthDataAvailable else {
            throw HealthKitError.unavailable
        }

        let typesToRead: Set<HKObjectType> = [
            try quantityType(for: .stepCount),
            try quantityType(for: .activeEnergyBurned),
            try quantityType(for: .appleExerciseTime),
            try quantityType(for: .distanceWalkingRunning)
        ]

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            healthStore.requestAuthorization(toShare: [], read: typesToRead) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: HealthKitError.unavailable)
                }
            }
        }
    }

    func fetchTodaySummary() async throws -> HealthSummary {
        guard isHealthDataAvailable else {
            throw HealthKitError.unavailable
        }

        async let steps = fetchSum(for: .stepCount, unit: .count())
        async let calories = fetchSum(for: .activeEnergyBurned, unit: .kilocalorie())
        async let exerciseMinutes = fetchSum(for: .appleExerciseTime, unit: .minute())
        async let distanceMeters = fetchSum(for: .distanceWalkingRunning, unit: .meter())

        let summary = try await HealthSummary(
            steps: Int(steps.rounded()),
            activeMinutes: Int(exerciseMinutes.rounded()),
            caloriesBurned: Int(calories.rounded()),
            distanceKilometers: distanceMeters / 1_000
        )

        return summary
    }

    private func fetchSum(
        for identifier: HKQuantityTypeIdentifier,
        unit: HKUnit
    ) async throws -> Double {
        let quantityType = try quantityType(for: identifier)
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(
            withStart: startOfDay,
            end: .now,
            options: .strictStartDate
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let value = statistics?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: value)
            }

            healthStore.execute(query)
        }
    }

    private func quantityType(for identifier: HKQuantityTypeIdentifier) throws -> HKQuantityType {
        guard let quantityType = HKObjectType.quantityType(forIdentifier: identifier) else {
            throw HealthKitError.missingQuantityType(identifier.rawValue)
        }

        return quantityType
    }
}
