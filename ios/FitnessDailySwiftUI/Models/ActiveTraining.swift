import SwiftUI
import SwiftData

@Model final class TrainingDraft {
    @Attribute(.unique) var slot: String = "active"
    var data: Data
    init(_ session: TrainingSession) throws { data = try JSONEncoder().encode(session) }
    var session: TrainingSession? { try? JSONDecoder().decode(TrainingSession.self, from: data) }
}

/// Shared by the plan preview and an in-progress workout. Edits only apply on confirmation.
struct FinishByPicker: View {
    @Binding var deadline: Date?
    @State private var showing = false
    @State private var choice = Date.now

    var body: some View {
        Button {
            let now = Date.now
            choice = deadline.flatMap { $0 > now ? $0 : nil } ?? now.addingTimeInterval(15 * 60)
            showing = true
        } label: {
            Label(deadline.map { "Finish by \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "Set a finish time", systemImage: "clock.badge.checkmark")
                .frame(minHeight: 44)
        }
        .sheet(isPresented: $showing) {
            NavigationStack {
                Form {
                    Section {
                        DatePicker("Finish by", selection: $choice, displayedComponents: [.date, .hourAndMinute])
                    } footer: {
                        Text("Choose when you need to stop. The earlier of this time and your workout target wins. Pauses won’t move the deadline. Allow a minute to cool down. Cues appear in the workout, not as notifications.")
                    }
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        let end = Calendar.current.dateInterval(of: .minute, for: choice)?.start ?? choice
                        if end <= tick.date {
                            Text("Choose a future time.")
                        } else {
                            Button("Set finish time") {
                                guard end > .now else { return }
                                deadline = end
                                showing = false
                            }
                        }
                    }
                    if deadline != nil {
                        Button("Remove finish time", role: .destructive) { deadline = nil; showing = false }
                    }
                }
                .navigationTitle("Finish by")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { showing = false } } }
            }
        }
    }
}

struct ActiveTraining: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @EnvironmentObject private var sync: DjangoSyncService
    @Query(sort: \Workout.date, order: .reverse) private var history: [Workout]
    @Environment(\.combinedHistory) private var combined
    let draft: TrainingDraft
    @State var session: TrainingSession
    @State private var error = false
    @State private var finished = false
    @State private var confirm = false
    @State private var discard = false

    var body: some View {
        NavigationStack {
            if finished {
                List {
                    GrowthCard(growth: Growth(workouts: combined ?? history))
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                    Section(sync.isPractice ? "Practice complete" : "Workout saved") {
                        Text(session.sets.isEmpty ? "Workout time · \(clock(session.elapsed))" : "\(session.sets.count) \(session.sets.count == 1 ? "set" : "sets") · \(clock(session.elapsed))")
                        Text(sync.isPractice ? "Practice only — not saved" : "Saved on this device. See Progress for your workout time.")
                    }
                    ForEach(session.sets) { item in
                        LabeledContent(item.exercise, value: item.summary(pounds: session.pounds))
                    }
                    Button("Done") { dismiss() }
                }.navigationTitle("Nice work")
            } else {
                List {
                    Section("Move \(session.index + 1) of \(session.moves.count) · \(session.sets.count) \(session.sets.count == 1 ? "set" : "sets") logged") {
                        Text(session.current).font(.title2.bold())
                        Text(session.instructions)
                        TimelineView(.periodic(from: .now, by: 1)) { timeline in
                            controls(timeline.date)
                        }.listRowInsets(EdgeInsets())
                        if let previous = history.lazy.compactMap({ $0.training?.sets.last(where: { $0.exercise == session.current }) }).first {
                            Text("Last time: \(previous.summary(pounds: session.pounds))").foregroundStyle(.secondary)
                        }
                        DisclosureGroup("Record a set") {
                            if session.timed {
                                Stepper("\(session.interval) seconds", value: $session.interval, in: 5...180, step: 5)
                            } else {
                                Stepper("\(session.reps) repetitions", value: $session.reps, in: 1...100)
                            }
                            if !session.timed {
                                Picker("Unit", selection: $session.pounds) {
                                    Text("kg").tag(false); Text("lb").tag(true)
                                }.pickerStyle(.segmented)
                                let factor = session.pounds ? 2.20462262 : 1.0
                                let weight = Binding<Double>(get: { session.kilograms * factor }, set: { session.kilograms = $0 / factor })
                                let label = String(format: "Weight: %.1f ", weight.wrappedValue) + (session.pounds ? "lb" : "kg")
                                Stepper(label, value: weight, in: 0.0...(500.0 * factor), step: session.pounds ? 1.0 : 0.5)
                            }
                            TextField("Note for this set", text: $session.note)
                            TimelineView(.periodic(from: .now, by: 1)) { tick in
                                Button("Log set") { session.complete(.now) }
                                    .disabled(session.runningSince == nil || session.rest(tick.date) > 0)
                            }
                        }
                    }
                    rescueControls
                    Section {
                        Picker("How did it feel?", selection: $session.effort) {
                            ForEach(["Not rated", "Easy", "About right", "Too hard"], id: \.self) { Text($0).tag($0) }
                        }
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            let ready = session.canFinish(tick.date)
                            Button(sync.isPractice ? "Finish practice" : "Finish workout") { confirm = true }.disabled(!ready)
                            if !ready { Text("After one minute you can finish with just your time. Recording sets is optional.").font(.footnote) }
                        }
                        Button("Discard workout", role: .destructive) { discard = true }
                    } footer: { Text("Stop if you feel pain. Record only completed movements.") }
                }
                .navigationTitle(session.title).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Save & close") { session.pause(.now); if save() { dismiss() } } }
                .confirmationDialog(session.sets.isEmpty ? "Finish with time only?" : "Finish this workout?", isPresented: $confirm) {
                    Button(sync.isPractice ? "Finish practice" : "Finish and save") { finish() }
                } message: { Text(sync.isPractice ? "Practice only — not saved" : "Only your elapsed workout time and any sets you recorded will count.") }
                .confirmationDialog("Discard this unfinished session?", isPresented: $discard) {
                    Button("Discard", role: .destructive) {
                        do { context.delete(draft); try context.save(); dismiss() }
                        catch { context.rollback(); self.error = true }
                    }
                }
            }
        }
        .interactiveDismissDisabled(!finished)
        .onChange(of: session) { _, _ in if !finished { _ = save() } }
        .onChange(of: phase) { _, state in if state == .background && !finished { session.pause(.now); _ = save() } }
        .sensoryFeedback(.success, trigger: session.sets.count)
        .alert("Couldn’t save. Keep the workout open and try again.", isPresented: $error) { Button("Retry") { _ = save() } }
    }

    private var rescueControls: some View {
                    DisclosureGroup("Adjust workout") {
                        FinishByPicker(deadline: $session.finishBy)
                        Menu("Adjust remaining workout") {
                            ForEach(["10", "15", "20", "Home", "No equipment", "Easier", "Quiet"], id: \.self) { option in
                                Button(Int(option) == nil ? option : "\(option) min left") { session.rescue(option, now: .now) }
                            }
                        }
                        Menu("Replace exercise") {
                            ForEach(session.alternatives, id: \.self) { move in Button(move) { session.swap(move) } }
                        }.disabled(session.alternatives.isEmpty)
                        if !session.change.isEmpty { Text(session.change).font(.callout) }
                    }
    }

    private func clock(_ seconds: Double) -> String { String(format: "%02d:%02d", Int(seconds)/60, Int(seconds)%60) }

    @ViewBuilder private func controls(_ now: Date) -> some View {
        let rest = session.rest(now)
        let paused = session.runningSince == nil
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(clock(session.time(now))).font(.title.monospacedDigit())
                Spacer()
                Button(paused ? "Resume" : "Pause") { if paused { session.resume(.now) } else { session.pause(.now) } }
                    .buttonStyle(.bordered)
            }
            let target = max(1, session.time(now) + session.remaining(now))
            ProgressView(value: min(session.time(now), target), total: target)
                .tint(rest > 0 || paused ? FitnessTheme.recovery : FitnessTheme.action)
                .accessibilityLabel("Time toward your plan")
            let stage = session.finishPhase(now)
            if let finish = session.finishBy {
                Label("Finish by \(finish.formatted(date: .omitted, time: .shortened))", systemImage: "clock")
                Text("\(clock(ceil(session.remaining(now)))) left · includes cool-down")
                    .font(.headline.monospacedDigit())
            }
            if stage != .training {
                Label(stage == .reached ? "Time’s up" : "Time to wind down", systemImage: "leaf.fill")
                    .font(.headline)
                Text("Take your full rest. Cool down at an easy pace instead of rushing another set.").font(.callout)
                if session.canFinish(now) {
                    Button(sync.isPractice ? "Finish practice" : "Finish workout") { confirm = true }
                        .buttonStyle(.bordered)
                } else {
                    Text("No sets logged yet. Save & close to continue later.").font(.callout)
                }
            }
            if paused {
                Label("Paused. Take the time you need.", systemImage: "pause.circle")
            } else if rest > 0 {
                if let last = session.sets.last {
                    Label("\(last.exercise) · \(last.summary(pounds: session.pounds))", systemImage: "checkmark.circle.fill").font(.callout)
                }
                Text("Rest · \(rest)s").font(.title2.bold().monospacedDigit()).foregroundStyle(FitnessTheme.recovery)
                Picker("Effort so far", selection: $session.effort) {
                    ForEach(["Not rated", "Easy", "About right", "Too hard"], id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.menu)
                HStack {
                    Button("+15 sec") { session.restUntil += 15 }
                    Button("Skip rest") { session.restUntil = 0 }
                }.buttonStyle(.bordered)
            } else {
                if session.canSuggestRep(now) {
                    Text("Feeling comfortable? Try one more rep only if your form stays steady. Stop if it hurts.").font(.callout)
                }
                if stage == .training && session.moves.count > 1 {
                    if session.note.isEmpty && session.kilograms == 0 {
                        Button("Next exercise") { session.nextExercise() }.workoutAction()
                    } else {
                        Text("Log this set or clear its weight and note before moving on.")
                    }
                }
            }
        }.foregroundStyle(.white).tint(FitnessTheme.recovery).buttonStyle(.borderless)
            .padding().background(FitnessTheme.ink, in: RoundedRectangle(cornerRadius: 20))
    }

    private func save() -> Bool {
        do { draft.data = try JSONEncoder().encode(session); try context.save(); return true }
        catch { self.error = true; return false }
    }

    private func finish() {
        guard !finished, session.canFinish(.now) else { return }
        session.pause(.now)
        let workout = Workout(id: session.id, name: session.title, type: WorkoutType(rawValue: session.category) ?? .strength, durationMinutes: Int((session.elapsed / 60).rounded()), caloriesBurned: 0, date: .now)
        do {
            workout.sessionData = try JSONEncoder().encode(session)
            context.insert(workout)
            context.delete(draft)
            try context.save()
            finished = true
            Task { await sync.upsert(workout) }
        } catch { context.rollback(); self.error = true }
    }
}
