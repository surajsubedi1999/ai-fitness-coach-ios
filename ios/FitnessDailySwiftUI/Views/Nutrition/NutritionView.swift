import SwiftUI
import SwiftData

struct NutritionView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var sync: DjangoSyncService
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @State private var isShowingAddMeal = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Meals today: \(todayMeals.count)").font(.title2.bold())
                        if todayMeals.isEmpty {
                            Text("Choose a meal or just enter its name.")
                        } else {
                            let counted = todayMeals.filter { $0.calories > 0 }.count
                            if counted > 0 { Text("\(todayCalories) kcal recorded for \(counted) of \(todayMeals.count) meals") }
                            if todayProtein > 0 { Text("Protein logged: \(todayProtein.formatted()) g") }
                            if todayCarbs > 0 { Text("Carbs logged: \(todayCarbs.formatted()) g") }
                            if todayFat > 0 { Text("Fat logged: \(todayFat.formatted()) g") }
                        }
                        Button("Add meal") { isShowingAddMeal = true }.workoutAction()
                    }.padding().productCard()
                    recentMealsCard
                    if !todayMeals.isEmpty { DisclosureGroup("Meals by type") { mealRhythmCard } }
                }
                .padding()
            }
            .background(FitnessTheme.appBackground(for: colorScheme).ignoresSafeArea())
            .navigationTitle("Nutrition")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Meal", systemImage: "plus") { isShowingAddMeal = true }
                }
            }
            .sheet(isPresented: $isShowingAddMeal) {
                AddMealView()
            }
        }
    }

    private var nutritionHero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("FUEL")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(FitnessTheme.energy)
                        .tracking(1.8)
                    Text("Nutrition that supports training")
                        .font(.title.weight(.black))
                    Text(nutritionSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(spacing: 2) {
                    Text("\(todayCalories)")
                        .font(.title.weight(.black))
                    Text("calories")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 92, height: 92)
                .background(FitnessTheme.energy.opacity(0.16), in: Circle())
            }

            Button {
                isShowingAddMeal = true
            } label: {
                HStack {
                    Label("Add Meal", systemImage: "plus.circle.fill")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .font(.headline)
                .padding()
                .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding()
        .productCard()
    }

    private var macroProgressCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            NutritionSectionHeader(title: "Macro Targets")

            VStack(spacing: 12) {
                NutritionProgressRow(title: "Protein", value: todayProtein, target: proteinTarget, unit: "g", tint: FitnessTheme.energy)
                NutritionProgressRow(title: "Carbs", value: todayCarbs, target: carbsTarget, unit: "g", tint: FitnessTheme.secondary)
                NutritionProgressRow(title: "Fat", value: todayFat, target: fatTarget, unit: "g", tint: FitnessTheme.accent)
            }

            Divider()

            HStack(spacing: 12) {
                NutritionStatTile(title: "Meals", value: "\(todayMeals.count)", systemImage: "fork.knife")
                NutritionStatTile(title: "Protein Score", value: "\(proteinScore)%", systemImage: "bolt.heart.fill")
                NutritionStatTile(title: "Calories", value: "\(calorieProgress)%", systemImage: "flame.fill")
            }
        }
        .padding()
        .productCard()
    }

    private var mealRhythmCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            NutritionSectionHeader(title: "Meal Rhythm")

            ForEach(MealType.allCases) { type in
                let count = todayMeals.filter { $0.type == type }.count
                MealRhythmRow(type: type, count: count, total: max(todayMeals.count, 1))
            }
        }
        .padding()
        .productCard()
    }

    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Next Best Move", systemImage: "lightbulb.fill")
                .font(.headline)
                .foregroundStyle(FitnessTheme.energy)

            Text(nutritionInsight)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .productCard()
    }

    private var recentMealsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                NutritionSectionHeader(title: "Recent Meals")
                Spacer()
                Text("\(meals.count) total")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if meals.isEmpty {
                EmptyStateView(title: "No meals logged", message: "Add breakfast, lunch, dinner, or a snack to see nutrition trends.", systemImage: "fork.knife")
            } else {
                VStack(spacing: 10) {
                    ForEach(meals.prefix(8)) { meal in
                        MealRow(meal: meal) {
                            delete(meal)
                        }
                    }
                }
            }
        }
        .padding()
        .productCard()
    }

    private func delete(_ meal: Meal) {
        let deletedID = meal.id
        modelContext.delete(meal)
        try? modelContext.save()

        Task {
            await sync.deleteMeal(id: deletedID)
        }
    }

    private var todayMeals: [Meal] {
        meals.filter { Calendar.current.isDateInToday($0.date) }
    }

    private var todayCalories: Int {
        todayMeals.reduce(0) { $0 + $1.calories }
    }

    private var todayProtein: Double {
        todayMeals.reduce(0) { $0 + $1.protein }
    }

    private var todayCarbs: Double {
        todayMeals.reduce(0) { $0 + $1.carbs }
    }

    private var todayFat: Double {
        todayMeals.reduce(0) { $0 + $1.fat }
    }

    private var proteinTarget: Double { 130 }
    private var carbsTarget: Double { 240 }
    private var fatTarget: Double { 70 }
    private var calorieTarget: Int { 2_200 }

    private var proteinScore: Int {
        Int((min(todayProtein / proteinTarget, 1) * 100).rounded())
    }

    private var calorieProgress: Int {
        Int((min(Double(todayCalories) / Double(calorieTarget), 1) * 100).rounded())
    }

    private var nutritionSummary: String {
        if todayMeals.isEmpty {
            return "No meals logged today. Start with one real meal and build the day from there."
        }

        return "\(todayMeals.count) meals logged today with \(Int(todayProtein))g protein and \(todayCalories) calories."
    }

    private var nutritionInsight: String {
        if todayMeals.isEmpty {
            return "Log the first meal with calories and macros so the app can show useful training fuel patterns."
        }

        if todayProtein < 80 {
            return "Protein is under the useful training range. Add lean protein, eggs, Greek yogurt, tofu, or a shake."
        }

        if todayCalories < 1_400 {
            return "Calories are low for a training day. Add a complete meal before another hard session."
        }

        if todayFat > 95 {
            return "Fat is running high today. Keep the next meal lean and push protein or carbs instead."
        }

        return "Fuel looks balanced. Keep the next meal simple and stay consistent with logging."
    }
}

private struct NutritionSectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(.secondary)
            .tracking(1.2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct NutritionProgressRow: View {
    let title: String
    let value: Double
    let target: Double
    let unit: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(Int(value)) / \(Int(target))\(unit)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: min(value / target, 1), total: 1)
                .tint(tint)
        }
    }
}

private struct NutritionStatTile: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(FitnessTheme.primary)
            Text(value)
                .font(.headline.weight(.bold))
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct MealRhythmRow: View {
    let type: MealType
    let count: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(type.rawValue)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: Double(count), total: Double(total))
                .tint(count == 0 ? .secondary : FitnessTheme.energy)
        }
    }
}

private struct MealRow: View {
    let meal: Meal
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.title3)
                .frame(width: 42, height: 42)
                .foregroundStyle(FitnessTheme.energy)
                .background(FitnessTheme.energy.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(meal.name)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    Text(meal.type.rawValue)
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FitnessTheme.primary.opacity(0.12), in: Capsule())
                }

                if meal.calories > 0 {
                    Text("\(meal.calories) kcal").font(.subheadline).foregroundStyle(.secondary)
                }

                Text(meal.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Menu {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var iconName: String {
        switch meal.type {
        case .breakfast:
            "sunrise.fill"
        case .lunch:
            "sun.max.fill"
        case .dinner:
            "moon.stars.fill"
        case .snack:
            "carrot.fill"
        case .other:
            "fork.knife"
        }
    }
}
