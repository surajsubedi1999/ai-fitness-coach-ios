import SwiftUI
import SwiftData

struct AddGoalView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var sync: DjangoSyncService

    @State private var title = ""
    @State private var description = ""
    @State private var targetValue = 5.0
    @State private var currentValue = 0.0
    @State private var unit = "workouts"
    @State private var type: GoalType = .fitness

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal") {
                    TextField("Title", text: $title)
                    TextField("Description", text: $description, axis: .vertical)

                    Picker("Type", selection: $type) {
                        ForEach(GoalType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }

                    Stepper("Target: \(targetValue.formatted())", value: $targetValue, in: 1...10_000, step: 1)
                    Stepper("Current: \(currentValue.formatted())", value: $currentValue, in: 0...10_000, step: 1)
                    TextField("Unit", text: $unit)
                }
            }
            .navigationTitle("Add Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let goal = FitnessGoal(
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                            goalDescription: description.isEmpty ? "Personal fitness goal" : description,
                            targetValue: targetValue,
                            currentValue: currentValue,
                            unit: unit.isEmpty ? "units" : unit,
                            type: type,
                            startDate: .now,
                            endDate: .now.addingTimeInterval(604_800),
                            isCompleted: false
                        )
                        modelContext.insert(goal)
                        try? modelContext.save()

                        Task {
                            await sync.upsert(goal)
                        }

                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
