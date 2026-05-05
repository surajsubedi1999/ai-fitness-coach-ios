import SwiftUI
import SwiftData

struct NutritionView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Meal.date, order: .reverse) private var meals: [Meal]
    @State private var isShowingAddMeal = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        MetricCard(title: "Calories", value: "\(totalCaloriesConsumed)", systemImage: "fork.knife")
                        MetricCard(title: "Protein", value: "\(Int(totalProtein))g", systemImage: "bolt.heart.fill", tint: FitnessTheme.accent)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Meals") {
                    ForEach(meals) { meal in
                        MealRow(meal: meal)
                    }
                    .onDelete { offsets in
                        let deletedIDs = offsets.map { meals[$0].id }
                        offsets.map { meals[$0] }.forEach(modelContext.delete)
                        try? modelContext.save()

                        Task {
                            for id in deletedIDs {
                                await DjangoSyncService.shared.deleteMeal(id: id)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Nutrition")
            .toolbar {
                Button {
                    isShowingAddMeal = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add Meal")
            }
            .sheet(isPresented: $isShowingAddMeal) {
                AddMealView()
            }
        }
    }

    private var totalCaloriesConsumed: Int {
        meals.reduce(0) { $0 + $1.calories }
    }

    private var totalProtein: Double {
        meals.reduce(0) { $0 + $1.protein }
    }
}

private struct MealRow: View {
    let meal: Meal

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(meal.name)
                    .font(.headline)
                Spacer()
                Text(meal.type.rawValue)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(FitnessTheme.primary.opacity(0.12), in: Capsule())
            }

            Text("\(meal.calories) cal • P \(Int(meal.protein))g • C \(Int(meal.carbs))g • F \(Int(meal.fat))g")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
