import SwiftUI
import SwiftData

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
    init(userID: Int) { _health = StateObject(wrappedValue: HealthKitManager(owner: userID)) }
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
