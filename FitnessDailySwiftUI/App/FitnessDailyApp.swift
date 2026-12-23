import SwiftUI
import SwiftData

@main
struct FitnessDailyApp: App {
    @AppStorage("preferredTheme") private var preferredTheme = "System"
    @StateObject private var accountSession = AccountSession.shared

    var body: some Scene {
        WindowGroup {
            AppShellView()
                .environmentObject(accountSession)
                .preferredColorScheme(FitnessTheme.colorScheme(for: preferredTheme))
        }
    }
}

// Never attach the old, ownerless default store to a signed-in account.
struct AccountWorkspace: View {
    let userID: Int
    @StateObject private var sync: DjangoSyncService
    @EnvironmentObject private var session: AccountSession
    @State private var container: ModelContainer?
    @State private var failed = false

    init(userID: Int, token: String) {
        self.userID = userID
        _sync = StateObject(wrappedValue: DjangoSyncService(token: token))
    }

    var body: some View {
        Group {
            if let container {
                RootTabView(userID: userID).modelContainer(container).environmentObject(sync)
            } else if failed {
                VStack {
                    Text("Couldn’t open your fitness history.")
                    Button("Try again", action: openStore)
                    Button("Sign out") { Task { await session.logout() } }
                }
            } else {
                ProgressView("Opening your fitness history…")
            }
        }
        .task { if container == nil { openStore() } }
    }

    private func openStore() {
        let schema = Schema([Workout.self, Meal.self, FitnessGoal.self, DailyActivity.self, TrainingDraft.self])
        let config = ModelConfiguration("fitness-account-\(userID)", schema: schema, cloudKitDatabase: .none)
        do {
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            failed = true
        }
    }
}
