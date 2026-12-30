import Foundation
import Combine
import SwiftData

@MainActor
final class DjangoSyncService: ObservableObject {
    private let api: DjangoAPIClient
    // Never replay downloaded summaries over another phone’s edits during bulk sync.
    private var downloadedWorkouts = Set<UUID>()
    private var downloadedMeals = Set<UUID>()
    private var downloadedGoals = Set<UUID>()

    let isPractice: Bool
    init(token: String) {
        isPractice = token.isEmpty
        self.api = DjangoAPIClient(token: token)
    }

    @discardableResult
    func refreshAll(in modelContext: ModelContext) async -> Bool {
        guard !isPractice else { return false }
        do {
            try await refreshWorkouts(in: modelContext)
            try await refreshMeals(in: modelContext)
            try await refreshGoals(in: modelContext)
            try await refreshDailyActivities(in: modelContext)
            try modelContext.save()
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    func uploadLocalSnapshot(from modelContext: ModelContext) async -> Bool {
        guard !isPractice else { return false }
        do {
            let workouts = try modelContext.fetch(FetchDescriptor<Workout>())
            for workout in workouts where workout.healthSource == nil && !downloadedWorkouts.contains(workout.id) {
                try Task.checkCancellation()
                try await api.upsertWorkout(WorkoutDTO(workout))
                downloadedWorkouts.insert(workout.id)
            }

            let meals = try modelContext.fetch(FetchDescriptor<Meal>())
            for meal in meals where !downloadedMeals.contains(meal.id) {
                try Task.checkCancellation()
                try await api.upsertMeal(MealDTO(meal))
                downloadedMeals.insert(meal.id)
            }

            let goals = try modelContext.fetch(FetchDescriptor<FitnessGoal>())
            for goal in goals where !downloadedGoals.contains(goal.id) {
                try Task.checkCancellation()
                try await api.upsertGoal(FitnessGoalDTO(goal))
                downloadedGoals.insert(goal.id)
            }

            // Legacy Health summaries are not eligible for automatic upload.
            return true
        } catch {
            return false
        }
    }

    func upsert(_ workout: Workout) async {
        guard !isPractice, workout.healthSource == nil else { return }
        do {
            try await api.upsertWorkout(WorkoutDTO(workout))
        } catch {
            print("Workout sync failed:", error.localizedDescription)
        }
    }

    func upsert(_ meal: Meal) async {
        guard !isPractice else { return }
        do {
            try await api.upsertMeal(MealDTO(meal))
        } catch {
            print("Meal sync failed:", error.localizedDescription)
        }
    }

    func upsert(_ goal: FitnessGoal) async {
        guard !isPractice else { return }
        do {
            try await api.upsertGoal(FitnessGoalDTO(goal))
        } catch {
            print("Goal sync failed:", error.localizedDescription)
        }
    }


    func deleteWorkout(id: UUID) async {
        guard !isPractice else { return }
        do {
            try await api.deleteWorkout(id: id)
        } catch {
            print("Workout delete sync failed:", error.localizedDescription)
        }
    }

    func deleteMeal(id: UUID) async {
        guard !isPractice else { return }
        do {
            try await api.deleteMeal(id: id)
        } catch {
            print("Meal delete sync failed:", error.localizedDescription)
        }
    }

    func deleteGoal(id: UUID) async {
        guard !isPractice else { return }
        do {
            try await api.deleteGoal(id: id)
        } catch {
            print("Goal delete sync failed:", error.localizedDescription)
        }
    }

    private func refreshWorkouts(in modelContext: ModelContext) async throws {
        let remoteWorkouts = try await api.fetchWorkouts()
        let localWorkouts = try modelContext.fetch(FetchDescriptor<Workout>())
        let localByID = Dictionary(uniqueKeysWithValues: localWorkouts.map { ($0.id, $0) })

        downloadedWorkouts.formUnion(remoteWorkouts.map(\.id))
        for dto in remoteWorkouts {
            if let workout = localByID[dto.id] {
                workout.apply(dto)
            } else {
                modelContext.insert(Workout(dto))
            }
        }
    }

    private func refreshMeals(in modelContext: ModelContext) async throws {
        let remoteMeals = try await api.fetchMeals()
        let localMeals = try modelContext.fetch(FetchDescriptor<Meal>())
        let localByID = Dictionary(uniqueKeysWithValues: localMeals.map { ($0.id, $0) })

        downloadedMeals.formUnion(remoteMeals.map(\.id))
        for dto in remoteMeals {
            if let meal = localByID[dto.id] {
                meal.apply(dto)
            } else {
                modelContext.insert(Meal(dto))
            }
        }
    }

    private func refreshGoals(in modelContext: ModelContext) async throws {
        let remoteGoals = try await api.fetchGoals()
        let localGoals = try modelContext.fetch(FetchDescriptor<FitnessGoal>())
        let localByID = Dictionary(uniqueKeysWithValues: localGoals.map { ($0.id, $0) })

        downloadedGoals.formUnion(remoteGoals.map(\.id))
        for dto in remoteGoals {
            if let goal = localByID[dto.id] {
                goal.apply(dto)
            } else {
                modelContext.insert(FitnessGoal(dto))
            }
        }
    }

    private func refreshDailyActivities(in modelContext: ModelContext) async throws {
        let remoteActivities = try await api.fetchDailyActivities()
        let localActivities = try modelContext.fetch(FetchDescriptor<DailyActivity>())
        let localByID = Dictionary(uniqueKeysWithValues: localActivities.map { ($0.id, $0) })

        for dto in remoteActivities {
            if let activity = localByID[dto.id] {
                activity.apply(dto)
            } else {
                modelContext.insert(DailyActivity(dto))
            }
        }
    }
}

extension WorkoutDTO {
    init(_ workout: Workout) {
        self.init(
            id: workout.id,
            name: workout.name,
            type: workout.type.rawValue,
            durationMinutes: workout.durationMinutes,
            caloriesBurned: workout.caloriesBurned,
            date: workout.date,
            isFavorite: workout.isFavorite
        )
        durationSeconds = workout.training.map { Int($0.elapsed) } ?? workout.durationSeconds
    }
}

extension Workout {
    convenience init(_ dto: WorkoutDTO) {
        self.init(
            id: dto.id,
            name: dto.name,
            type: WorkoutType(rawValue: dto.type) ?? .strength,
            durationMinutes: dto.durationMinutes,
            caloriesBurned: dto.caloriesBurned,
            date: dto.date,
            isFavorite: dto.isFavorite
        )
        durationSeconds = dto.durationSeconds
    }

    func apply(_ dto: WorkoutDTO) {
        durationSeconds = dto.durationSeconds
        name = dto.name
        type = WorkoutType(rawValue: dto.type) ?? .strength
        durationMinutes = dto.durationMinutes
        caloriesBurned = dto.caloriesBurned
        date = dto.date
        isFavorite = dto.isFavorite
    }
}

extension MealDTO {
    init(_ meal: Meal) {
        self.init(
            id: meal.id,
            name: meal.name,
            type: meal.type.rawValue,
            calories: meal.calories,
            protein: meal.protein,
            carbs: meal.carbs,
            fat: meal.fat,
            date: meal.date
        )
    }
}

extension Meal {
    convenience init(_ dto: MealDTO) {
        self.init(
            id: dto.id,
            name: dto.name,
            type: MealType(rawValue: dto.type) ?? .other,
            calories: dto.calories,
            protein: dto.protein,
            carbs: dto.carbs,
            fat: dto.fat,
            date: dto.date
        )
    }

    func apply(_ dto: MealDTO) {
        name = dto.name
        type = MealType(rawValue: dto.type) ?? .other
        calories = dto.calories
        protein = dto.protein
        carbs = dto.carbs
        fat = dto.fat
        date = dto.date
    }
}

extension FitnessGoalDTO {
    init(_ goal: FitnessGoal) {
        self.init(
            id: goal.id,
            title: goal.title,
            goalDescription: goal.goalDescription,
            targetValue: goal.targetValue,
            currentValue: goal.currentValue,
            unit: goal.unit,
            type: goal.type.rawValue,
            startDate: goal.startDate,
            endDate: goal.endDate,
            isCompleted: goal.isCompleted
        )
    }
}

extension FitnessGoal {
    convenience init(_ dto: FitnessGoalDTO) {
        self.init(
            id: dto.id,
            title: dto.title,
            goalDescription: dto.goalDescription,
            targetValue: dto.targetValue,
            currentValue: dto.currentValue,
            unit: dto.unit,
            type: GoalType(rawValue: dto.type) ?? .fitness,
            startDate: dto.startDate,
            endDate: dto.endDate,
            isCompleted: dto.isCompleted
        )
    }

    func apply(_ dto: FitnessGoalDTO) {
        title = dto.title
        goalDescription = dto.goalDescription
        targetValue = dto.targetValue
        currentValue = dto.currentValue
        unit = dto.unit
        type = GoalType(rawValue: dto.type) ?? .fitness
        startDate = dto.startDate
        endDate = dto.endDate
        isCompleted = dto.isCompleted
    }
}

extension DailyActivityDTO {
    init(_ activity: DailyActivity) {
        self.init(
            id: activity.id,
            date: activity.date,
            steps: activity.steps,
            activeMinutes: activity.activeMinutes,
            caloriesBurned: activity.caloriesBurned,
            distanceKilometers: activity.distanceKilometers
        )
    }
}

extension DailyActivity {
    convenience init(_ dto: DailyActivityDTO) {
        self.init(
            id: dto.id,
            date: dto.date,
            steps: dto.steps,
            activeMinutes: dto.activeMinutes,
            caloriesBurned: dto.caloriesBurned,
            distanceKilometers: dto.distanceKilometers
        )
    }

    func apply(_ dto: DailyActivityDTO) {
        date = dto.date
        steps = dto.steps
        activeMinutes = dto.activeMinutes
        caloriesBurned = dto.caloriesBurned
        distanceKilometers = dto.distanceKilometers
    }
}
