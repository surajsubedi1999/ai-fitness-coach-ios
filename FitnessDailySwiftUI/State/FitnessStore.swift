import Foundation

@MainActor
final class FitnessStore: ObservableObject {
    @Published var workouts: [Workout]
    @Published var meals: [Meal]
    @Published var goals: [FitnessGoal]
    @Published var todayActivity: DailyActivity

    init() {
        workouts = SampleData.workouts
        meals = SampleData.meals
        goals = SampleData.goals
        todayActivity = SampleData.todayActivity
    }

    var totalCaloriesBurned: Int {
        workouts.reduce(todayActivity.caloriesBurned) { $0 + $1.caloriesBurned }
    }

    var totalWorkoutMinutes: Int {
        workouts.reduce(0) { $0 + $1.durationMinutes }
    }

    var totalCaloriesConsumed: Int {
        meals.reduce(0) { $0 + $1.calories }
    }

    var totalProtein: Double {
        meals.reduce(0) { $0 + $1.protein }
    }

    var completedGoals: Int {
        goals.filter(\.isCompleted).count
    }

    func addWorkout(_ workout: Workout) {
        workouts.insert(workout, at: 0)
    }

    func deleteWorkout(_ workout: Workout) {
        workouts.removeAll { $0.id == workout.id }
    }

    func addMeal(_ meal: Meal) {
        meals.insert(meal, at: 0)
    }

    func deleteMeal(_ meal: Meal) {
        meals.removeAll { $0.id == meal.id }
    }

    func addGoal(_ goal: FitnessGoal) {
        goals.insert(goal, at: 0)
    }

    func toggleGoalCompletion(_ goal: FitnessGoal) {
        guard let index = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[index].isCompleted.toggle()
    }
}
