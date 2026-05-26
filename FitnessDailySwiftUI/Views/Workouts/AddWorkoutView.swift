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

    private let templates: [WorkoutTemplate] = [
        WorkoutTemplate(name: "Full-body strength", type: .strength, duration: 50, calories: 420),
        WorkoutTemplate(name: "Zone 2 run", type: .cardio, duration: 35, calories: 360),
        WorkoutTemplate(name: "HIIT intervals", type: .hiit, duration: 24, calories: 330),
        WorkoutTemplate(name: "Mobility reset", type: .mobility, duration: 20, calories: 110)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick starts") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(templates) { template in
                            Button {
                                apply(template)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Image(systemName: iconName(for: template.type))
                                        .foregroundStyle(FitnessTheme.primary)
                                    Text(template.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(template.duration) min  \(template.calories) cal")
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

                Section("Workout") {
                    TextField("Name", text: $name)

                    Picker("Type", selection: $type) {
                        ForEach(WorkoutType.allCases) { type in
                            Label(type.rawValue, systemImage: iconName(for: type)).tag(type)
                        }
                    }

                    Toggle("Save as repeatable template", isOn: $isFavorite)
                }

                Section("Session Load") {
                    Stepper("Duration: \(duration) min", value: $duration, in: 5...240, step: 5)
                    Stepper("Calories: \(calories)", value: $calories, in: 0...2000, step: 25)

                    VStack(alignment: .leading, spacing: 8) {
                        LoadPreviewRow(title: "Duration", value: Double(duration), target: 60, tint: FitnessTheme.primary)
                        LoadPreviewRow(title: "Effort", value: Double(calories), target: 600, tint: FitnessTheme.accent)
                    }
                    .padding(.vertical, 4)
                }

                Section("Coach Note") {
                    Text(coachNote)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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
                        saveWorkout()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var coachNote: String {
        switch type {
        case .strength:
            return "Log strength sessions with enough detail to compare consistency week over week."
        case .cardio:
            return "Cardio sessions work best when duration stays consistent and effort climbs gradually."
        case .yoga:
            return "Yoga supports recovery. Keep it logged so rest days still count toward consistency."
        case .hiit:
            return "HIIT is high stress. Keep the duration focused and balance it with recovery."
        case .mobility:
            return "Mobility is a small session with a big payoff for long-term training quality."
        }
    }

    private func apply(_ template: WorkoutTemplate) {
        name = template.name
        type = template.type
        duration = template.duration
        calories = template.calories
    }

    private func saveWorkout() {
        let workout = Workout(
            name: trimmedName,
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

    private func iconName(for type: WorkoutType) -> String {
        switch type {
        case .strength:
            "dumbbell.fill"
        case .cardio:
            "figure.run"
        case .yoga:
            "figure.mind.and.body"
        case .hiit:
            "timer"
        case .mobility:
            "figure.flexibility"
        }
    }
}

private struct WorkoutTemplate: Identifiable {
    let id = UUID()
    let name: String
    let type: WorkoutType
    let duration: Int
    let calories: Int
}

private struct LoadPreviewRow: View {
    let title: String
    let value: Double
    let target: Double
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value))")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)

            ProgressView(value: min(value / target, 1), total: 1)
                .tint(tint)
        }
    }
}
