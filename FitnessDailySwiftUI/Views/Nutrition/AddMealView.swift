import SwiftUI
import SwiftData

struct AddMealView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var type: MealType = .lunch
    @State private var calories = 350
    @State private var protein = 25.0
    @State private var carbs = 30.0
    @State private var fat = 10.0

    var body: some View {
        NavigationStack {
            Form {
                Section("Meal") {
                    TextField("Name", text: $name)

                    Picker("Type", selection: $type) {
                        ForEach(MealType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }

                    Stepper("Calories: \(calories)", value: $calories, in: 0...2500, step: 25)
                    Stepper("Protein: \(Int(protein))g", value: $protein, in: 0...200, step: 5)
                    Stepper("Carbs: \(Int(carbs))g", value: $carbs, in: 0...300, step: 5)
                    Stepper("Fat: \(Int(fat))g", value: $fat, in: 0...200, step: 5)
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
                        let meal = Meal(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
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
                            await DjangoSyncService.shared.upsert(meal)
                        }

                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
