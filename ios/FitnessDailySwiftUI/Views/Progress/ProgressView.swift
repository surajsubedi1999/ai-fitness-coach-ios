import SwiftUI
import SwiftData

struct ProgressDashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var sync: DjangoSyncService
    @Query(sort: \FitnessGoal.startDate, order: .reverse) private var goals: [FitnessGoal]
    @Environment(\.combinedHistory) private var combined
    private var workouts: [Workout] { combined ?? [] }
    @State private var isShowingAddGoal = false

    private var lastSevenDays: some View {
        let now = Date.now
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        let recent = workouts.filter { $0.date >= start && $0.date <= now }
        let days = Set(recent.map { calendar.startOfDay(for: $0.date) }).count
        let seconds = recent.reduce(0.0) { sum, item in
            sum + item.recordedSeconds
        }
        let imported = recent.filter { $0.healthSource != nil }.count
        return Section("Last 7 days") {
            if recent.isEmpty {
                Text("Start a workout from Today or connect Apple Health below. No manual entry needed.")
            } else {
                LabeledContent("Days active", value: "\(days) of 7")
                LabeledContent("Workouts", value: "\(recent.count)")
                LabeledContent("Workout time", value: seconds < 60 ? "Under 1 min" : "\(Int(seconds / 60)) min")
                Text("Two workouts on the same day count as one active day. Time excludes pauses in RepSprout.").font(.footnote)
                if imported > 0 { Text("Included from Apple Health: \(imported)").font(.footnote) }
            }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                lastSevenDays
                Button("Add a goal", systemImage: "plus.circle") { isShowingAddGoal = true }
                DisclosureGroup("Milestones and goals") {
                    GrowthCard(growth: Growth(workouts: workouts))
                    LabeledContent("Goals complete", value: "\(completedGoals) of \(goals.count)")
                }
                DisclosureGroup("Automatic tracking") { HealthConnection(controls: true) }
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
