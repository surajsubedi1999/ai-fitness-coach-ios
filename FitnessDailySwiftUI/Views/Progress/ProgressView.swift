import SwiftUI
import SwiftData

struct ProgressDashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FitnessGoal.startDate, order: .reverse) private var goals: [FitnessGoal]
    @Query(sort: \Workout.date, order: .reverse) private var workouts: [Workout]
    @State private var isShowingAddGoal = false

    var body: some View {
        NavigationStack {
            List {
                Section("Overview") {
                    HStack {
                        MetricCard(title: "Workout Minutes", value: "\(totalWorkoutMinutes)", systemImage: "clock.arrow.circlepath")
                        MetricCard(title: "Goals Complete", value: "\(completedGoals)/\(goals.count)", systemImage: "target")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Goals") {
                    ForEach(goals) { goal in
                        GoalRow(goal: goal) {
                            goal.isCompleted.toggle()
                            try? modelContext.save()

                            Task {
                                await DjangoSyncService.shared.upsert(goal)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Progress")
            .toolbar {
                Button {
                    isShowingAddGoal = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Add Goal")
            }
            .sheet(isPresented: $isShowingAddGoal) {
                AddGoalView()
            }
        }
    }

    private var totalWorkoutMinutes: Int {
        workouts.reduce(0) { $0 + $1.durationMinutes }
    }

    private var completedGoals: Int {
        goals.filter(\.isCompleted).count
    }
}

private struct GoalRow: View {
    let goal: FitnessGoal
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(goal.title)
                        .font(.headline)
                    Text(goal.goalDescription)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(action: onToggle) {
                    Image(systemName: goal.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(goal.isCompleted ? FitnessTheme.primary : .secondary)
                }
                .buttonStyle(.plain)
            }

            SwiftUI.ProgressView(value: goal.progress)
                .tint(FitnessTheme.primary)

            Text("\(goal.currentValue.formatted()) / \(goal.targetValue.formatted()) \(goal.unit)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
