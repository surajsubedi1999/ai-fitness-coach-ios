//
//  HealthKitService.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import HealthKit
import Foundation

class HealthKitService {
    static let shared = HealthKitService()

    private var healthStore: HKHealthStore = HKHealthStore()
    private var isAuthorized = false

    private let stepType: HKObjectType = .stepCount()
    private let caloriesType: HKObjectType = .energyBurned()
    private let heartRateType: HKObjectType = .heartRate()
    private let distanceType: HKObjectType = .distance()
    private let workoutType: HKObjectType = .workout()
    private let sleepType: HKObjectType = .sleepAnalysis()

    init() {
        checkHealthKitAuthorization()
    }

    func checkHealthKitAuthorization() {
        let typesToShare: Set<HKObjectType> = [
            stepType,
            caloriesType,
            heartRateType,
            distanceType,
            workoutType,
            sleepType
        ]

        healthStore.requestAuthorization(toShare: typesToShare, read: typesToShare) { [weak self] success, error in
            DispatchQueue.main.async {
                if success {
                    self?.isAuthorized = true
                    print("✅ HealthKit authorization successful")
                } else {
                    print("❌ HealthKit authorization failed: \(error?.localizedDescription ?? "")")
                }
            }
        }
    }

    func getSteps(from date: Date = Date(), to date: Date = Date()) -> HKQuantity? {
        guard isAuthorized else { return nil }

        let predicate = HKQuery.predicateForSamples(withStart: date, end: date, options: .includeEndInterval)
        let summary = HKSummary(type: stepType)

        let query = HKQuery(summary, predicate: predicate) { [weak self] query, results in
            DispatchQueue.main.async {
                let totalSteps = results.quantityAverage()?.doubleValue() ?? 0
                print("Steps: \(totalSteps)")
            }
        }

        healthStore.execute(query)
        return nil
    }

    func getHeartRate(from date: Date = Date(), to date: Date = Date()) -> HKQuantity? {
        guard isAuthorized else { return nil }

        let predicate = HKQuery.predicateForSamples(withStart: date, end: date, options: .includeEndInterval)
        let summary = HKSummary(type: heartRateType)

        let query = HKQuery(summary, predicate: predicate) { [weak self] query, results in
            DispatchQueue.main.async {
                let avgHeartRate = results.quantityAverage()?.doubleValue() ?? 0
                print("Avg Heart Rate: \(avgHeartRate)")
            }
        }

        healthStore.execute(query)
        return nil
    }

    func getTodayWorkouts() -> [HKWorkout]? {
        guard isAuthorized else { return nil }

        let typeSet = [workoutType] as NSSet<HKObjectType>
        let workoutTypeSet = HKObjectType.categoryTypes(.workout).map { HKQuantityType(type: $0) }

        let predicate = HKQuery.predicateForSamples(withStart: Date.datingToday, end: Date.datingToday, options: .includeEndInterval)
        let query = HKQuery.predicateForSamples(typeSet, predicate: predicate)
        let query2 = HKQuery(typeSet, predicate: predicate) { [weak self] query, results in
            DispatchQueue.main.async {
                if let workouts = results as? [HKObject] {
                    print("Today's workouts: \(workouts.count)")
                }
            }
        }

        healthStore.execute(query)
        return nil
    }

    func logWorkout(_ workoutType: HKWorkoutType, duration: TimeInterval, calorieCount: Double) {
        guard isAuthorized else { return }

        let workout = HKWorkout(type: workoutType, start: Date(), end: Date().addingTimeInterval(duration), totalEnergyBurned: HKQuantity(unit: .kcalories, quantity: calorieCount))

        // Note: In production, we'd save this to HealthKit
        print("Logging workout: \(workoutType) for \(duration) minutes")
    }

    func syncWorkoutCompletion() -> Bool {
        guard isAuthorized else { return false }

        // Fetch workout summary
        let typeSet = [workoutType] as NSSet<HKObjectType>
        let predicate = HKQuery.predicateForSamples(withStart: Date(), end: Date(), options: .includeEndInterval)
        let query = HKQuery(typeSet, predicate: predicate) { [weak self] query, results in
            DispatchQueue.main.async {
                let workouts = results as? [HKObject] ?? []
                print("Workouts synced: \(workouts.count)")
            }
        }

        healthStore.execute(query)
        return true
    }

    func syncHealthData() -> Bool {
        syncWorkoutCompletion()
        return true
    }

    func getSleepData() -> [HKCategory]? {
        guard isAuthorized else { return nil }

        let predicate = HKQuery.predicateForSamples(withStart: Date(timeIntervalSinceReferenceDate: -24 * 3600), end: Date(), options: .includeEndInterval)
        let query = HKQuery.predicateForSamples(type: .sleepAnalysisType(), predicate: predicate)

        healthStore.execute(query)
        return nil
    }
}
