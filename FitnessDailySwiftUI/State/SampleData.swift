import Foundation

enum SampleData {
    static let workouts: [Workout] = [
        Workout(
            name: "Morning Cardio",
            type: .cardio,
            durationMinutes: 45,
            caloriesBurned: 350,
            date: .now,
            exercises: [],
            isFavorite: false
        ),
        Workout(
            name: "Strength Training",
            type: .strength,
            durationMinutes: 60,
            caloriesBurned: 450,
            date: .now.addingTimeInterval(-86_400),
            exercises: [
                Exercise(name: "Squat", sets: 4, reps: 8),
                Exercise(name: "Bench Press", sets: 3, reps: 10)
            ],
            isFavorite: true
        ),
        Workout(
            name: "Full Body Workout",
            type: .hiit,
            durationMinutes: 50,
            caloriesBurned: 400,
            date: .now.addingTimeInterval(-172_800),
            exercises: [],
            isFavorite: false
        )
    ]

    static let meals: [Meal] = [
        Meal(name: "Chicken Salad", type: .lunch, calories: 350, protein: 30, carbs: 20, fat: 12, date: .now),
        Meal(name: "Protein Shake", type: .snack, calories: 200, protein: 25, carbs: 15, fat: 5, date: .now),
        Meal(name: "Oatmeal with Fruit", type: .breakfast, calories: 320, protein: 12, carbs: 58, fat: 7, date: .now)
    ]

    static let goals: [FitnessGoal] = [
        FitnessGoal(
            title: "Weekly Workouts",
            description: "Complete workouts this week",
            targetValue: 5,
            currentValue: 3,
            unit: "workouts",
            type: .fitness,
            startDate: .now,
            endDate: .now.addingTimeInterval(604_800),
            isCompleted: false
        ),
        FitnessGoal(
            title: "Active Minutes",
            description: "Build a consistent weekly movement habit",
            targetValue: 180,
            currentValue: 125,
            unit: "minutes",
            type: .endurance,
            startDate: .now,
            endDate: .now.addingTimeInterval(604_800),
            isCompleted: false
        )
    ]

    static let todayActivity = DailyActivity(
        date: .now,
        steps: 7_842,
        activeMinutes: 42,
        caloriesBurned: 510,
        distanceKilometers: 5.6
    )
}
