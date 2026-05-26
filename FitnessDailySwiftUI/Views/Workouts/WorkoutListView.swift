import SwiftUI
import SwiftData

struct WorkoutListView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @State private var isShowingAddWorkout = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    workoutHero
                    weeklyLoadCard
                    trainingSplitCard
                    templatesCard
                    recentWorkoutsCard
                }
                .padding()
            }
            .background(FitnessTheme.appBackground(for: colorScheme).ignoresSafeArea())
            .navigationTitle("Workouts")
            .navigationBarTitleDisplayMode(.inline)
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

    private var workoutHero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("TRAINING")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(FitnessTheme.primary)
                        .tracking(1.8)
                    Text("Plan, log, improve")
                        .font(.title.weight(.black))
                    Text(workoutSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(spacing: 2) {
                    Text("\(weeklyWorkouts.count)")
                        .font(.title.weight(.black))
                    Text("this week")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 92, height: 92)
                .background(FitnessTheme.primary.opacity(0.15), in: Circle())
            }

            Button {
                isShowingAddWorkout = true
            } label: {
                HStack {
                    Label("Log Workout", systemImage: "plus.circle.fill")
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

    private var weeklyLoadCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            WorkoutSectionHeader(title: "Weekly Load")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                WorkoutStatTile(title: "Minutes", value: "\(weeklyMinutes)", systemImage: "clock.fill", tint: FitnessTheme.primary)
                WorkoutStatTile(title: "Calories", value: "\(weeklyCalories)", systemImage: "flame.fill", tint: FitnessTheme.accent)
                WorkoutStatTile(title: "Average", value: "\(averageDuration)m", systemImage: "chart.bar.fill", tint: FitnessTheme.secondary)
                WorkoutStatTile(title: "Favorites", value: "\(favoriteWorkouts.count)", systemImage: "star.fill", tint: FitnessTheme.warning)
            }

            ProgressView(value: min(Double(weeklyMinutes) / 180, 1), total: 1)
                .tint(FitnessTheme.primary)
            Text("\(weeklyMinutes) of 180 weekly training minutes")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .productCard()
    }

    private var trainingSplitCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            WorkoutSectionHeader(title: "Training Split")

            ForEach(WorkoutType.allCases) { type in
                let count = weeklyWorkouts.filter { $0.type == type }.count
                TrainingSplitRow(type: type, count: count, total: max(weeklyWorkouts.count, 1))
            }

            Text(splitInsight)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
        .padding()
        .productCard()
    }

    private var templatesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                WorkoutSectionHeader(title: "Saved Templates")
                Spacer()
                Text("\(favoriteWorkouts.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if favoriteWorkouts.isEmpty {
                EmptyStateView(title: "No favorites yet", message: "Mark repeatable workouts as favorites so your best sessions are easy to find.", systemImage: "star")
            } else {
                VStack(spacing: 10) {
                    ForEach(favoriteWorkouts.prefix(3)) { workout in
                        WorkoutTemplateRow(workout: workout)
                    }
                }
            }
        }
        .padding()
        .productCard()
    }

    private var recentWorkoutsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                WorkoutSectionHeader(title: "Workout Log")
                Spacer()
                Text("\(workouts.count) total")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if workouts.isEmpty {
                EmptyStateView(title: "No workouts yet", message: "Add your first session to unlock training trends.", systemImage: "figure.run")
            } else {
                VStack(spacing: 10) {
                    ForEach(workouts.prefix(10)) { workout in
                        WorkoutRow(workout: workout) {
                            delete(workout)
                        }
                    }
                }
            }
        }
        .padding()
        .productCard()
    }

    private func delete(_ workout: Workout) {
        let deletedID = workout.id
        modelContext.delete(workout)
        try? modelContext.save()

        Task {
            await DjangoSyncService.shared.deleteWorkout(id: deletedID)
        }
    }

    private var weekStart: Date {
        Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
    }

    private var weeklyWorkouts: [Workout] {
        workouts.filter { $0.date >= weekStart }
    }

    private var weeklyMinutes: Int {
        weeklyWorkouts.reduce(0) { $0 + $1.durationMinutes }
    }

    private var weeklyCalories: Int {
        weeklyWorkouts.reduce(0) { $0 + $1.caloriesBurned }
    }

    private var averageDuration: Int {
        guard !weeklyWorkouts.isEmpty else { return 0 }
        return weeklyMinutes / weeklyWorkouts.count
    }

    private var favoriteWorkouts: [Workout] {
        workouts.filter(\.isFavorite)
    }

    private var workoutSummary: String {
        if workouts.isEmpty {
            return "Start with one logged session, then build a training history recruiters can actually inspect."
        }

        return "\(weeklyWorkouts.count) sessions, \(weeklyMinutes) minutes, and \(weeklyCalories) calories logged over the last 7 days."
    }

    private var splitInsight: String {
        if weeklyWorkouts.isEmpty {
            return "No sessions this week yet. A simple strength or mobility workout is a strong first entry."
        }

        let strengthCount = weeklyWorkouts.filter { $0.type == .strength }.count
        let mobilityCount = weeklyWorkouts.filter { $0.type == .mobility || $0.type == .yoga }.count
        let cardioCount = weeklyWorkouts.filter { $0.type == .cardio || $0.type == .hiit }.count

        if strengthCount == 0 {
            return "Add one strength session to balance the week."
        }

        if mobilityCount == 0 {
            return "Recovery work is missing. Add yoga or mobility to protect consistency."
        }

        if cardioCount == 0 {
            return "Conditioning is light. Add cardio or HIIT if recovery feels good."
        }

        return "Balanced week. Keep the next session aligned with recovery."
    }
}

struct WorkoutRow: View {
    let workout: Workout
    var onDelete: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.title2)
                .frame(width: 44, height: 44)
                .foregroundStyle(FitnessTheme.primary)
                .background(FitnessTheme.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(workout.name)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    if workout.isFavorite {
                        Image(systemName: "star.fill")
                            .foregroundStyle(FitnessTheme.warning)
                    }
                }

                Text("\(workout.type.rawValue)  \(workout.durationMinutes) min  \(workout.caloriesBurned) cal")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(workout.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let onDelete {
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
        }
        .padding(12)
        .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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

private struct WorkoutSectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(.secondary)
            .tracking(1.2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct WorkoutStatTile: View {
    let title: String
    let value: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
            Text(value)
                .font(.title3.weight(.bold))
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct TrainingSplitRow: View {
    let type: WorkoutType
    let count: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(type.rawValue, systemImage: iconName)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: Double(count), total: Double(total))
                .tint(count == 0 ? .secondary : FitnessTheme.primary)
        }
    }

    private var iconName: String {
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

private struct WorkoutTemplateRow: View {
    let workout: Workout

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "star.fill")
                .foregroundStyle(FitnessTheme.warning)
                .frame(width: 34, height: 34)
                .background(FitnessTheme.warning.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(workout.name)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(workout.type.rawValue)  \(workout.durationMinutes) min")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(12)
        .background(FitnessTheme.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
