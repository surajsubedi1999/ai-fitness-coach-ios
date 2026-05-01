import SwiftUI

struct NutritionView: View {
    @EnvironmentObject private var store: FitnessStore
    @State private var isShowingAddMeal = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        MetricCard(title: "Calories", value: "\(store.totalCaloriesConsumed)", systemImage: "fork.knife")
                        MetricCard(title: "Protein", value: "\(Int(store.totalProtein))g", systemImage: "bolt.heart.fill", tint: FitnessTheme.accent)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Meals") {
                    ForEach(store.meals) { meal in
                        MealRow(meal: meal)
                    }
                    .onDelete { offsets in
                        offsets.map { store.meals[$0] }.forEach(store.deleteMeal)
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
