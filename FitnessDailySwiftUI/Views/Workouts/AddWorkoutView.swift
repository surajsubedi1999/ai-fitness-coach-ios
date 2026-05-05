import SwiftUI
import SwiftData

struct AddWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name = ""
    @State private var type: WorkoutType = .strength
    @State private var duration = 45
    @State private var calories = 300
    @State private var isFavorite = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Workout") {
                    TextField("Name", text: $name)

                    Picker("Type", selection: $type) {
                        ForEach(WorkoutType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }

                    Stepper("Duration: \(duration) min", value: $duration, in: 5...240, step: 5)
                    Stepper("Calories: \(calories)", value: $calories, in: 0...2000, step: 25)
                    Toggle("Favorite template", isOn: $isFavorite)
                }
            }
            .navigationTitle("Add Workout")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let workout = Workout(
                            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                            type: type,
                            durationMinutes: duration,
                            caloriesBurned: calories,
                            date: .now,
                            isFavorite: isFavorite
                        )
                        modelContext.insert(workout)
                        try? modelContext.save()

                        Task {
                            await DjangoSyncService.shared.upsert(workout)
                        }

                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
