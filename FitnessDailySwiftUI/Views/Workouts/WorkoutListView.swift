import SwiftUI
import SwiftData

struct WorkoutListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @State private var isShowingAddWorkout = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(workouts) { workout in
                    WorkoutRow(workout: workout)
                }
                .onDelete { offsets in
                    let deletedIDs = offsets.map { workouts[$0].id }
                    offsets.map { workouts[$0] }.forEach(modelContext.delete)
                    try? modelContext.save()

                    Task {
                        for id in deletedIDs {
                            await DjangoSyncService.shared.deleteWorkout(id: id)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Workouts")
            .toolbar {
                Button {
                    isShowingAddWorkout = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add Workout")
            }
            .sheet(isPresented: $isShowingAddWorkout) {
                AddWorkoutView()
            }
        }
    }
}

struct WorkoutRow: View {
    let workout: Workout

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.title2)
                .frame(width: 42, height: 42)
                .foregroundStyle(FitnessTheme.primary)
                .background(FitnessTheme.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(workout.name)
                    .font(.headline)
                Text("\(workout.type.rawValue) • \(workout.durationMinutes) min • \(workout.caloriesBurned) cal")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if workout.isFavorite {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
            }
        }
        .padding(.vertical, 4)
    }

    private var iconName: String {
        switch workout.type {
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
