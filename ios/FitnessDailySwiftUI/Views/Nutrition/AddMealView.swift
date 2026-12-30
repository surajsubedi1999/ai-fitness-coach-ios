import SwiftUI
import SwiftData

struct AddMealView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var sync: DjangoSyncService

    @State private var name = ""
    @State private var type: MealType = .lunch
    @State private var calories = 0
    @State private var protein = 0.0
    @State private var carbs = 0.0
    @State private var fat = 0.0

    private let presets: [MealPreset] = [
        MealPreset(name: "Egg bowl", type: .breakfast, calories: 420, protein: 32, carbs: 28, fat: 18),
        MealPreset(name: "Chicken rice plate", type: .lunch, calories: 640, protein: 48, carbs: 72, fat: 16),
        MealPreset(name: "Salmon dinner", type: .dinner, calories: 580, protein: 42, carbs: 38, fat: 24),
        MealPreset(name: "Greek yogurt", type: .snack, calories: 220, protein: 24, carbs: 18, fat: 4)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick starts") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(presets) { preset in
                            Button {
                                apply(preset)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(preset.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(preset.calories) cal  \(Int(preset.protein))g protein")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Meal") {
                    TextField("Name", text: $name)

                    Picker("Type", selection: $type) {
                        ForEach(MealType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                DisclosureGroup("Nutrition details (optional)") {
                    Stepper("Calories: \(calories)", value: $calories, in: 0...2500, step: 25)
                    Stepper("Protein: \(Int(protein))g", value: $protein, in: 0...200, step: 5)
                    Stepper("Carbs: \(Int(carbs))g", value: $carbs, in: 0...300, step: 5)
                    Stepper("Fat: \(Int(fat))g", value: $fat, in: 0...200, step: 5)

                    VStack(alignment: .leading, spacing: 8) {
                        MacroPreviewRow(title: "Protein", value: protein, total: macroTotal, tint: FitnessTheme.energy)
                        MacroPreviewRow(title: "Carbs", value: carbs, total: macroTotal, tint: FitnessTheme.secondary)
                        MacroPreviewRow(title: "Fat", value: fat, total: macroTotal, tint: FitnessTheme.accent)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Add Meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveMeal()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var macroTotal: Double {
        max(protein + carbs + fat, 1)
    }

    private func apply(_ preset: MealPreset) {
        name = preset.name
        type = preset.type
        calories = preset.calories
        protein = preset.protein
        carbs = preset.carbs
        fat = preset.fat
    }

    private func saveMeal() {
        let meal = Meal(
            name: trimmedName,
            type: type,
            calories: calories,
            protein: protein,
            carbs: carbs,
            fat: fat,
            date: .now
        )
        modelContext.insert(meal)
        try? modelContext.save()

        Task {
            await sync.upsert(meal)
        }

        dismiss()
    }
}

private struct MealPreset: Identifiable {
    let id = UUID()
    let name: String
    let type: MealType
    let calories: Int
    let protein: Double
    let carbs: Double
    let fat: Double
}

private struct MacroPreviewRow: View {
    let title: String
    let value: Double
    let total: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value))g")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)

            ProgressView(value: value, total: total)
                .tint(tint)
        }
    }
}
