import SwiftUI
import SwiftData

struct WorkoutTour: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @State private var session = TrainingSession(title: "Practice", category: "Strength", moves: TrainingSession.bodyweight, excluded: [], minutes: 15)
    private let actions = ["Start workout", "Pause", "Resume", "Next exercise", "Finish practice", "Done"]
    private let hints = ["Start a practice timer. You don’t need to exercise now.", "Tap Pause to stop the clock for a break.", "Notice the time has stopped. Resume when ready.", "Try another movement without entering reps.", "Finish this practice now. In a real workout you can save time alone after one active minute.", "Real workouts appear in Progress. Two workouts on the same day count as one active day."]

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Try it out · \(step + 1) of 6").font(.headline)
                Spacer()
                Button("Skip") { dismiss() }.frame(minHeight: 44)
            }
            ProgressView(value: Double(step + 1), total: 6)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Practice only — not saved").foregroundStyle(.secondary)
                    Text(step == 0 ? "Today" : step == 5 ? "Progress" : session.current).font(.title.bold())
                    if step == 0 {
                        Text("Bodyweight strength · No equipment")
                    } else {
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            let seconds = Int(session.time(tick.date))
                            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).font(.largeTitle.monospacedDigit())
                        }
                        Text(step == 5 ? "Practice time" : session.instructions)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding().productCard()
            }
            Text(hints[step]).frame(maxWidth: .infinity, alignment: .leading)
            Button(actions[step]) {
                switch step {
                case 0: session.runningSince = .now
                case 1, 4: session.pause(.now)
                case 2: session.resume(.now)
                case 3: session.nextExercise()
                default: dismiss(); return
                }
                step += 1
            }.workoutAction()
        }.padding()
    }
}

private struct HistoryKey: EnvironmentKey {
    static let defaultValue: [Workout]? = nil
}

extension EnvironmentValues {
    var combinedHistory: [Workout]? {
        get { self[HistoryKey.self] }
        set { self[HistoryKey.self] = newValue }
    }
}

struct RootTabView: View {
    @Environment(\.scenePhase) private var phase
    @Query(sort: \Workout.date, order: .reverse) private var saved: [Workout]
    @StateObject private var health: HealthKitManager
    @AppStorage private var tourSeen: Bool
    @State private var showTour = false
    init(userID: Int) {
        _health = StateObject(wrappedValue: HealthKitManager(owner: userID))
        _tourSeen = AppStorage(wrappedValue: false, "workoutTour.\(userID)")
    }
    private var observationID: UUID? { phase == .active && health.enabled ? health.revision : nil }
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var accountSession: AccountSession
    @EnvironmentObject private var sync: DjangoSyncService

    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Today", systemImage: "house.fill")
                }

            WorkoutListView()
                .tabItem {
                    Label("Workout", systemImage: "figure.strengthtraining.traditional")
                }

            CoachView()
                .tabItem {
                    Label("Coach", systemImage: "sparkles")
                }

            ProgressDashboardView()
                .tabItem {
                    Label("Progress", systemImage: "chart.line.uptrend.xyaxis")
                }

            SettingsView()
                .tabItem {
                    Label("Profile", systemImage: "person.crop.circle")
                }
        }
        .tint(FitnessTheme.primary)
        .onAppear { if !tourSeen { showTour = true } }
        .sheet(isPresented: $showTour, onDismiss: { tourSeen = true }) { WorkoutTour() }
        .environmentObject(health)
        .environment(\.combinedHistory, health.merged(saved))
        .task(id: observationID) { if observationID != nil { await health.observe() } }
        .task(id: observationID) { if observationID != nil { await health.updateTotals() } }
        .onChange(of: phase) { _, next in if next != .active { health.clear() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in health.refresh() }
        .task(id: accountSession.isAuthenticated) {
            guard accountSession.isAuthenticated else { return }
            await startAuthenticatedDjangoSyncLoop()
        }
    }

    private func startAuthenticatedDjangoSyncLoop() async {
        if await sync.refreshAll(in: modelContext), !Task.isCancelled {
            await sync.uploadLocalSnapshot(from: modelContext)
        }
        while !Task.isCancelled && accountSession.isAuthenticated {
            try? await accountSession.fetchSyncStatus()
            do { try await Task.sleep(for: .seconds(12)) } catch { return }
            await sync.refreshAll(in: modelContext)
        }
    }
}
