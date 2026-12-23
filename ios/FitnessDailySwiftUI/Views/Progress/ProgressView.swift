import SwiftUI
import SwiftData

struct ProgressDashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var sync: DjangoSyncService
    @Query(sort: \FitnessGoal.startDate, order: .reverse) private var goals: [FitnessGoal]
    @Environment(\.combinedHistory) private var combined
    private var workouts: [Workout] { combined ?? [] }
    @State private var isShowingAddGoal = false

    var body: some View {
        NavigationStack {
            List {
                GrowthCard(growth: Growth(workouts: workouts))
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                Section("Overview") {
                    HStack {
                        MetricCard(title: "Workout Minutes", value: "\(totalWorkoutMinutes)", systemImage: "clock.arrow.circlepath")
                        MetricCard(title: "Goals Complete", value: "\(completedGoals)/\(goals.count)", systemImage: "target")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                Section("Last seven days") {
                    let start = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
                    let week = workouts.filter { $0.date >= start && $0.date <= .now }
                    let month = workouts.filter { Calendar.current.isDate($0.date, equalTo: .now, toGranularity: .month) && $0.date <= .now }
                    Text("This month: \(month.count) workouts")
                    LabeledContent("Sessions", value: "\(week.count)")
                    LabeledContent("Training minutes", value: "\(week.reduce(0) { $0 + $1.durationMinutes })")
                    Text(week.isEmpty ? "Start with a short workout that fits your day." : "Compare the same exercise over time. More weight isn’t the only sign of progress.").foregroundStyle(.secondary)
                }
                let records = Dictionary(grouping: workouts.flatMap { $0.training?.sets ?? [] }.filter { $0.kilograms > 0 }, by: \.exercise)
                if !records.isEmpty {
                    Section("Heaviest sets on this device") {
                        ForEach(records.keys.sorted(), id: \.self) { exercise in
                            if let best = records[exercise]?.max(by: { $0.kilograms < $1.kilograms }) {
                                LabeledContent(exercise, value: best.summary(pounds: false))
                            }
                        }
                    }
                }
                Section("Exercise history on this device") {
                    if workouts.allSatisfy({ $0.sessionData == nil }) { Text("Complete a set from Today to see your history.") }
                    ForEach(workouts) { workout in
                        if let log = workout.training {
                            DisclosureGroup("\(workout.name) · \(workout.date.formatted(date: .abbreviated, time: .omitted))") {
                                LabeledContent("Effort", value: log.effort)
                                ForEach(log.sets) { item in
                                    VStack(alignment: .leading) {
                                        LabeledContent(item.exercise, value: item.summary(pounds: log.pounds))
                                        if !item.note.isEmpty { Text(item.note).font(.caption) }
                                    }
                                }
                            }
                        }
                    }
                }
                Section("Goals") {
                    ForEach(goals) { goal in
                        GoalRow(goal: goal) {
                            goal.isCompleted.toggle()
                            try? modelContext.save()

                            Task {
                                await sync.upsert(goal)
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
