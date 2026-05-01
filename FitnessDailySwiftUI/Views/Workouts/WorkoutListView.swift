import SwiftUI

struct WorkoutListView: View {
    @EnvironmentObject private var store: FitnessStore
    @State private var isShowingAddWorkout = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.workouts) { workout in
                    WorkoutRow(workout: workout)
                }
                .onDelete { offsets in
                    offsets.map { store.workouts[$0] }.forEach(store.deleteWorkout)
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
            "figure.yoga"
        case .hiit:
            "timer"
        case .mobility:
            "figure.cooldown"
        }
    }
}
