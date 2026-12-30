import SwiftUI
import SwiftData

struct DailyChoices: Codable {
    var goal = "Strength"
    var level = "Starting out"
    var place = "Home"
    var gear = "None"
    var minutes = 15
    var energy = "Steady"
    var checkedAt = Date.distantPast

    // Optional so profiles saved before these controls still decode.
    var weeklyDays: Int?
    var excluded: Set<String>?
    var preferred: String?
    var recovery: Bool { energy == "Low" || goal == "Mobility" }
    var movements: [String] {
        let allowed = candidates.filter { !(excluded ?? []).contains($0) }
        guard let preferred, allowed.contains(preferred) else { return allowed }
        return allowed.filter { $0 == preferred } + allowed.filter { $0 != preferred }
    }
    var equipment: String {
        if movements.contains("Light band pull-aparts") { return "Bands" }
        if movements.contains("Light dumbbell curls") { return "Dumbbells" }
        return "None"
    }
    var title: String {
        if recovery { return "Gentle mobility" }
        if goal == "Endurance" { return place == "Outdoors" ? "Walking intervals" : "Low-impact cardio" }
        return equipment == "None" ? "Bodyweight strength" : "Strength with \(equipment.lowercased())"
    }
    var candidates: [String] {
        if recovery { return ["Slow shoulder circles", "Gentle standing side bends", "Ankle circles with support"] }
        if goal == "Endurance" {
            return place == "Outdoors" ? ["Easy walk", "Brisk walk", "Easy walk"] : ["March in place", "Side steps", "Alternating heel taps"]
        }
        let pull = gear == "Bands" ? "Light band pull-aparts" : gear == "Dumbbells" ? "Light dumbbell curls" : "Standing shoulder blade squeezes"
        let press = place == "Outdoors" ? "Standing arm reaches" : "Wall push-ups"
        return ["Comfortable squats", pull, press, "Calf raises"]
    }
    var pace: String {
        if recovery { return "Move slowly within a comfortable range. Rest whenever you need to." }
        let seconds = level == "Starting out" ? 20 : energy == "High" ? 40 : 30
        if goal == "Strength" { return "Start with a comfortable set. Log only the reps you finish, then rest for 30 seconds or longer." }
        return "Try \(seconds) seconds of movement, then rest for 30 seconds or longer."
    }
}

struct DashboardView: View {
    @EnvironmentObject private var account: AccountSession
    var body: some View {
        if let id = account.user?.id { TodayView(userID: id).id(id) }
    }
}

struct PracticeWorkout: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var sync = DjangoSyncService(token: "")
    @State private var leaving = false
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Practice · Cleared when you leave or quit").font(.footnote)
                Spacer()
                Button("Exit") { leaving = true }.frame(minWidth: 44, minHeight: 44)
            }.padding(.horizontal)
            TodayView(userID: nil)
                .modelContainer(for: [Workout.self, Meal.self, DailyActivity.self, TrainingDraft.self], inMemory: true)
                .environmentObject(sync)
        }.interactiveDismissDisabled()
            .confirmationDialog("Leave practice and clear this session?", isPresented: $leaving) {
                Button("Leave practice", role: .destructive) { dismiss() }
            }
    }
}

private struct TodayView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var phase
    @Query(sort: \Workout.date, order: .reverse) private var saved: [Workout]
    @Environment(\.combinedHistory) private var combined
    private var workouts: [Workout] { combined ?? saved }
    @Query private var meals: [Meal]
    @State private var choices: DailyChoices
    @State private var editing: Bool
    @State private var showMeal = false
    @State private var showWorkout = false
    @Environment(\.modelContext) private var context
    @Query private var drafts: [TrainingDraft]
    private struct Presentation: Identifiable {
        let draft: TrainingDraft
        let session: TrainingSession
        var id: UUID { session.id }
    }
    @State private var active: Presentation?
    @State private var draftError = false
    @State private var finishBy: Date?
    private let key: String?

    init(userID: Int?) {
        key = userID.map { "today.preferences.\($0)" }
        let saved = key.flatMap { UserDefaults.standard.data(forKey: $0) }.flatMap { try? JSONDecoder().decode(DailyChoices.self, from: $0) }
        _choices = State(initialValue: saved ?? DailyChoices())
        _editing = State(initialValue: false)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let draft = drafts.first {
                        Text(draft.session?.title ?? "Unfinished workout").font(.title2.bold())
                        Button("Resume workout", systemImage: "play.fill") { open(draft) }.workoutAction()
                    } else if editing { setup } else { suggestion }
                    if !editing && key != nil {
                        Text("Already finished?").font(.headline)
                        ViewThatFits(in: .horizontal) {
                            HStack { quickLog }
                            VStack { quickLog }
                        }.controlSize(.large).buttonStyle(.bordered)
                        GrowthCard(growth: Growth(workouts: workouts), target: choices.weeklyDays ?? 3)
                        DisclosureGroup("Recent activity") { history }
                    }
                }.padding()
            }
            .navigationTitle(editing ? "Your routine" : "Today")
            .background(FitnessTheme.appBackground(for: scheme).ignoresSafeArea())
            .sheet(isPresented: $showWorkout) { AddWorkoutView() }
            .sheet(isPresented: $showMeal) { AddMealView() }
        }
        .onAppear(perform: resetEnergyIfNeeded)
        .onChange(of: phase) { _, new in if new == .active { resetEnergyIfNeeded() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in resetEnergyIfNeeded() }
        .fullScreenCover(item: $active) { item in
            ActiveTraining(draft: item.draft, session: item.session)
        }
        .alert("Couldn’t open the workout. Your saved data hasn’t been replaced.", isPresented: $draftError) { Button("OK") {} }
        .tint(FitnessTheme.primary)
    }

    private func resetEnergyIfNeeded() {
        if !Calendar.current.isDateInToday(choices.checkedAt) { choices.energy = "Steady" }
    }

    private func save() {
        choices.checkedAt = .now
        if let key, let data = try? JSONEncoder().encode(choices) { UserDefaults.standard.set(data, forKey: key) }
        editing = false
    }

    private func choice(_ title: String, _ selection: Binding<String>, _ options: [String]) -> some View {
        HStack {
            Text(title)
            Spacer()
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { Text($0).tag($0) }
            }.labelsHidden().accessibilityLabel(title)
        }.frame(minHeight: 44)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("What fits your day?").font(.title2.bold())
            Text("Start with these choices or change them anytime. Your preferences stay on this device.").foregroundStyle(.secondary)
            choice("Goal", $choices.goal, ["Strength", "Endurance", "Mobility"])
            choice("Experience", $choices.level, ["Starting out", "Regular", "Experienced"])
            choice("Location", $choices.place, ["Home", "Gym", "Outdoors"])
            choice("Equipment", $choices.gear, ["None", "Bands", "Dumbbells"])
            Stepper("\(choices.minutes) minutes", value: $choices.minutes, in: 5...60, step: 5)
            Divider()
            energy
            DisclosureGroup("Schedule and exercises") {
                Stepper("\(choices.weeklyDays ?? 3) days a week", value: Binding(get: { choices.weeklyDays ?? 3 }, set: { choices.weeklyDays = $0 }), in: 1...7)
                Text("Select moves to include. Tap the star to put one first.").font(.footnote).foregroundStyle(.secondary)
                ForEach(Set(choices.candidates).sorted(), id: \.self) { move in
                    let included = !(choices.excluded ?? []).contains(move)
                    HStack {
                        Toggle(move, isOn: Binding(get: { included }, set: { enabled in
                            var excluded = choices.excluded ?? []
                            if enabled { excluded.remove(move) } else {
                                excluded.insert(move)
                                if choices.preferred == move { choices.preferred = nil }
                            }
                            choices.excluded = excluded
                        }))
                        Button { choices.preferred = choices.preferred == move ? nil : move } label: {
                            Image(systemName: choices.preferred == move ? "star.fill" : "star").frame(width: 44, height: 44)
                        }.disabled(!included).accessibilityLabel(choices.preferred == move ? "Remove preference for \(move)" : "Prefer \(move)")
                    }
                }
            }.padding(.vertical, 6)
            if choices.movements.isEmpty { Text("Include a move or change your goal to see a workout.") }
            Button(action: save) { Text("Show my workout").frame(maxWidth: .infinity) }
                .disabled(choices.movements.isEmpty)
                .workoutAction()
        }.padding().productCard()
    }

    private var energy: some View {
        VStack(alignment: .leading) {
            Text("How’s your energy today?").font(.headline)
            Picker("Energy today", selection: $choices.energy) {
                ForEach(["Low", "Steady", "High"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.segmented).onChange(of: choices.energy) { _, _ in if !editing { save() } }
        }
    }

    @ViewBuilder private var quickLog: some View {
        Button("Log workout", systemImage: "plus.circle") { showWorkout = true }
        Button("Log meal", systemImage: "fork.knife") { showMeal = true }
    }

    private var suggestion: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(choices.title).font(.title.bold()).accessibilityAddTraits(.isHeader)
            Text("\(choices.minutes) min · \(choices.place) · \(choices.equipment == "None" ? "No equipment" : choices.equipment)").foregroundStyle(.secondary)
            if choices.movements.isEmpty {
                Text("No moves match your preferences. Change an exercise or take a rest day.")
            } else {
                if let completed = workouts.first(where: { Calendar.current.isDateInToday($0.date) && $0.healthSource != nil }) {
                    Label("\(completed.name) already recorded today. No need to log it again.", systemImage: "checkmark.circle.fill").font(.callout)
                }
                Text("Warm up for a minute, then start with \(choices.movements[0].lowercased()). We’ll track your time.").foregroundStyle(.secondary)
                if finishBy != nil { FinishByPicker(deadline: $finishBy) }
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let tooLate = (finishBy?.timeIntervalSince(tick.date) ?? .infinity) <= 120
                    Button("Start workout", systemImage: "play.fill") { start() }.workoutAction().disabled(tooLate)
                    if tooLate { Text("Choose a later finish time or clear it to start.").font(.callout) }
                }
                NavigationLink("View workout") { planDetails }.frame(minHeight: 44)
            }
            energy
            Button("Adjust time or preferences") { editing = true }.frame(minHeight: 44)
        }.padding().productCard()
    }

    private var planDetails: some View {
        List {
            Section("\(choices.minutes) minutes · \(choices.place)") {
                Text("Start with 1 minute of easy walking or marching.")
                Text(choices.pace)
            }
            if drafts.isEmpty {
                Section("Need to leave on time?") {
                    FinishByPicker(deadline: $finishBy)
                    if let finishBy {
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            let available = min(choices.minutes * 60, Int(finishBy.timeIntervalSince(tick.date)))
                            if available > 120 {
                                Text("Up to \((available - 120) / 60)m \((available - 120) % 60)s for exercises and rest after warm-up and cool-down.")
                            }
                        }
                    }
                }
            }
            Section(finishBy == nil ? "Repeat in order for up to \(choices.minutes - 2) minutes" : "Repeat in order while time allows") {
                ForEach(Array(choices.movements.enumerated()), id: \.offset) { i, move in
                    Text("\(i + 1).  \(move)")
                }
            }
            Section {
                Text("Finish with 1 minute at an easy pace. Stop if anything hurts.")
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let tooLate = drafts.isEmpty && (finishBy?.timeIntervalSince(tick.date) ?? .infinity) <= 120
                    VStack {
                        if tooLate { Text("Allow more than two minutes. Change or remove your finish time above.").font(.callout) }
                        Button(drafts.isEmpty ? "Start workout" : "Resume workout") { start() }
                            .workoutAction()
                            .disabled(choices.movements.isEmpty || tooLate)
                    }
                }
            } footer: { Text("Log each completed set. You can adjust the remaining workout anytime.") }
        }.navigationTitle(choices.title).navigationBarTitleDisplayMode(.inline)
    }

    private func open(_ draft: TrainingDraft) {
        guard let session = draft.session else { draftError = true; return }
        active = Presentation(draft: draft, session: session)
    }

    private func start() {
        guard active == nil else { return }
        if let draft = drafts.first { open(draft); return }
        let category: WorkoutType = choices.recovery ? .mobility : choices.goal == "Endurance" ? .cardio : .strength
        var session = TrainingSession(title: choices.title, category: category.rawValue, moves: choices.movements, excluded: choices.excluded ?? [], minutes: choices.minutes)
        if let finishBy, finishBy.timeIntervalSinceNow <= 120 { return }
        session.finishBy = finishBy
        session.interval = choices.level == "Starting out" ? 20 : choices.energy == "High" ? 40 : 30
        if saved.first?.training?.effort == "Too hard" { session.reps = 5; session.interval = 20; session.change = "Starting lighter after your last session. Adjust as needed." }
        do {
            let draft = try TrainingDraft(session)
            context.insert(draft)
            try context.save()
            finishBy = nil
            open(draft)
        } catch { context.rollback(); draftError = true }
    }

    private var history: some View {
        let today = meals.filter { Calendar.current.isDateInToday($0.date) }
        let start = Calendar.current.date(byAdding: .day, value: -6, to: Calendar.current.startOfDay(for: .now)) ?? .now
        let recent = workouts.filter { $0.date >= start && $0.date <= .now }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Last 7 days").font(.headline)
            if let last = recent.first {
                Text("\(recent.count) \(recent.count == 1 ? "workout" : "workouts") · \(recent.reduce(0) { $0 + $1.durationMinutes }) min")
                WorkoutRow(workout: last)
            } else {
                Text("No workouts in the last seven days. Already trained? Tap Log workout.").foregroundStyle(.secondary)
            }

            if !today.isEmpty {
                Label("Meals today: \(today.count)", systemImage: "fork.knife")
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding().productCard()
    }
}
