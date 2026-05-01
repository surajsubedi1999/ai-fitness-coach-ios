import SwiftUI

struct ProgressDashboardView: View {
    @EnvironmentObject private var store: FitnessStore
    @State private var isShowingAddGoal = false

    var body: some View {
        NavigationStack {
            List {
                Section("Overview") {
                    HStack {
                        MetricCard(title: "Workout Minutes", value: "\(store.totalWorkoutMinutes)", systemImage: "clock.arrow.circlepath")
                        MetricCard(title: "Goals Complete", value: "\(store.completedGoals)/\(store.goals.count)", systemImage: "target")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Goals") {
                    ForEach(store.goals) { goal in
                        GoalRow(goal: goal) {
                            store.toggleGoalCompletion(goal)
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
                    Text(goal.description)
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
