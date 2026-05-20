import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var accountSession: AccountSession
    @Query(sort: \DailyActivity.date, order: .reverse) private var dailyActivities: [DailyActivity]

    @AppStorage("preferredTheme") private var preferredTheme = "System"
    @State private var authMode = AuthMode.login
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var isSyncingDjango = false
    @State private var isSyncingHealth = false
    @State private var statusMessage: String?
    @State private var isShowingStatus = false

    private let healthKitManager = HealthKitManager()

    var body: some View {
        NavigationStack {
            Form {
                accountSection
                appearanceSection
                djangoSyncSection
                healthSection
                marketReadySection
            }
            .navigationTitle("Settings")
            .alert("FitnessDaily", isPresented: $isShowingStatus) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(statusMessage ?? accountSession.statusMessage ?? "Done.")
            }
            .task {
                username = accountSession.savedUsername
            }
        }
    }

    private var accountSection: some View {
        Section("Account") {
            if accountSession.isAuthenticated, let user = accountSession.user {
                LabeledContent("Signed in", value: user.displayName)
                LabeledContent("Username", value: user.username)
                if let counts = accountSession.counts {
                    LabeledContent("Saved workouts", value: counts.workouts.formatted())
                    LabeledContent("Saved meals", value: counts.meals.formatted())
                    LabeledContent("Saved goals", value: counts.goals.formatted())
                }

                Button(role: .destructive) {
                    Task { await signOut() }
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } else {
                Picker("Mode", selection: $authMode) {
                    ForEach(AuthMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                TextField("Username", text: $username)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if authMode == .register {
                    TextField("Email", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    TextField("First name", text: $firstName)
                    TextField("Last name", text: $lastName)
                }

                SecureField("Password", text: $password)

                if authMode == .register {
                    Text("Use at least 8 characters for your password.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    Task { await authenticate() }
                } label: {
                    HStack {
                        Label(authMode.buttonTitle, systemImage: authMode.systemImage)
                        Spacer()
                        if accountSession.isLoading {
                            SwiftUI.ProgressView()
                        }
                    }
                }
                .disabled(accountSession.isLoading || username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)

                Text("Sign in to keep your progress saved and available across installs.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Theme", selection: $preferredTheme) {
                Text("System").tag("System")
                Text("Light").tag("Light")
                Text("Dark").tag("Dark")
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                Image(systemName: "bolt.heart.fill")
                    .foregroundStyle(FitnessTheme.energy)
                Text("Theme changes apply immediately across the app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var djangoSyncSection: some View {
        Section("Account Sync") {
            Button {
                syncDjangoNow()
            } label: {
                HStack {
                    Label("Sync Progress Now", systemImage: "arrow.triangle.2.circlepath.icloud")
                    Spacer()
                    if isSyncingDjango {
                        SwiftUI.ProgressView()
                    }
                }
            }
            .disabled(!accountSession.isAuthenticated || isSyncingDjango)

            Text(accountSession.isAuthenticated ? "Sync keeps your latest progress saved to your account." : "Sign in to enable account sync.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var healthSection: some View {
        Section("Apple Health") {
            Button {
                syncAppleHealth()
            } label: {
                HStack {
                    Label("Sync Today's Health Data", systemImage: "heart.text.square")
                    Spacer()
                    if isSyncingHealth {
                        SwiftUI.ProgressView()
                    }
                }
            }
            .disabled(isSyncingHealth)

            Text("Reads steps, active calories, exercise minutes, and walking/running distance from Apple Health, then saves them to your account when signed in.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var marketReadySection: some View {
        Section("Coming Soon") {
            Label("Private progress saved to your account", systemImage: "person.crop.circle.badge.checkmark")
            Label("Smarter workout recommendations", systemImage: "sparkles")
            Label("Exercise library, challenges, badges, streaks", systemImage: "medal.fill")
            Label("Better onboarding, reminders, and watch support", systemImage: "flag.checkered")
        }
    }

    private func authenticate() async {
        switch authMode {
        case .login:
            await accountSession.login(username: username, password: password)
        case .register:
            await accountSession.register(username: username, email: email, password: password, firstName: firstName, lastName: lastName)
        }

        if accountSession.isAuthenticated {
            await DjangoSyncService.shared.refreshAll(in: modelContext)
            await DjangoSyncService.shared.uploadLocalSnapshot(from: modelContext)
            password = ""
        }

        showStatus(accountSession.statusMessage)
    }

    private func signOut() async {
        await accountSession.logout()
        showStatus(accountSession.statusMessage)
    }

    private func syncDjangoNow() {
        isSyncingDjango = true

        Task {
            await DjangoSyncService.shared.refreshAll(in: modelContext)
            await DjangoSyncService.shared.uploadLocalSnapshot(from: modelContext)
            await accountSession.bootstrap()
            isSyncingDjango = false
            showStatus("Sync finished for \(accountSession.user?.displayName ?? "this account").")
        }
    }

    private func syncAppleHealth() {
        isSyncingHealth = true

        Task {
            do {
                try await healthKitManager.requestReadAuthorization()
                let summary = try await healthKitManager.fetchTodaySummary()
                let activity = upsertTodayActivity(with: summary)
                if accountSession.isAuthenticated {
                    await DjangoSyncService.shared.upsert(activity)
                }

                showStatus("Synced \(summary.steps.formatted()) steps, \(summary.activeMinutes) active minutes, \(summary.caloriesBurned) calories, and \(summary.distanceKilometers.formatted(.number.precision(.fractionLength(1)))) km.")
            } catch {
                showStatus(error.localizedDescription)
            }

            isSyncingHealth = false
        }
    }

    private func upsertTodayActivity(with summary: HealthSummary) -> DailyActivity {
        let calendar = Calendar.current
        let activity: DailyActivity

        if let existingActivity = dailyActivities.first(where: { calendar.isDateInToday($0.date) }) {
            existingActivity.steps = summary.steps
            existingActivity.activeMinutes = summary.activeMinutes
            existingActivity.caloriesBurned = summary.caloriesBurned
            existingActivity.distanceKilometers = summary.distanceKilometers
            activity = existingActivity
        } else {
            let newActivity = DailyActivity(
                date: .now,
                steps: summary.steps,
                activeMinutes: summary.activeMinutes,
                caloriesBurned: summary.caloriesBurned,
                distanceKilometers: summary.distanceKilometers
            )
            modelContext.insert(newActivity)
            activity = newActivity
        }

        try? modelContext.save()
        return activity
    }

    private func showStatus(_ message: String?) {
        statusMessage = message ?? "Done."
        isShowingStatus = true
    }
}

private enum AuthMode: String, CaseIterable, Identifiable {
    case login
    case register

    var id: String { rawValue }

    var title: String {
        switch self {
        case .login: "Sign In"
        case .register: "Register"
        }
    }

    var buttonTitle: String {
        switch self {
        case .login: "Sign In"
        case .register: "Create Account"
        }
    }

    var systemImage: String {
        switch self {
        case .login: "person.crop.circle.badge.checkmark"
        case .register: "person.badge.plus"
        }
    }
}
