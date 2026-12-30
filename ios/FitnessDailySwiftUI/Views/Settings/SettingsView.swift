import SwiftUI
import SwiftData

struct ServiceLinks: View {
    var body: some View {
        ForEach(["Privacy", "Support"], id: \.self) { item in
            if let raw = Bundle.main.object(forInfoDictionaryKey: "Fitness\(item)URL") as? String,
               let url = URL(string: raw), url.scheme == "https", url.host != nil, url.user == nil, url.password == nil {
                Link(item == "Privacy" ? "Privacy policy" : "Help and support", destination: url).frame(minHeight: 44)
            }
        }
    }
}

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var sync: DjangoSyncService
    @EnvironmentObject private var accountSession: AccountSession


    @AppStorage("preferredTheme") private var preferredTheme = "System"
    @State private var authMode = AuthMode.login
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var isSyncingDjango = false
    @State private var statusMessage: String?
    @State private var isShowingStatus = false
    @State private var showTour = false

    var body: some View {
        NavigationStack {
            Form {
                accountSection
                Button("Try the guided practice", systemImage: "hand.tap") { showTour = true }
                    .sheet(isPresented: $showTour) { WorkoutTour() }
                appearanceSection
                djangoSyncSection
                healthSection
                Section("Food and nutrition") {
                    Button { showNutrition = true } label: {
                        Label("Meals and nutrition", systemImage: "fork.knife")
                    }
                }
                Section("Privacy") {
                    ServiceLinks()
                    Text("Training milestones use your workout history on this device. Turning off AI coaching does not delete past messages.").font(.footnote)
                    Button("Delete account", role: .destructive) { deletionPrompt = true }
                        .alert("Permanently delete your account?", isPresented: $deletionPrompt) {
                            SecureField("Current password", text: $deletionPassword)
                            Button("Cancel", role: .cancel) { deletionPassword = "" }
                            Button("Delete permanently", role: .destructive) { Task { await deleteAccount() } }
                                .disabled(deletionPassword.isEmpty)
                        } message: { Text("This removes your account, synced fitness records, chat and this account’s history on this device. Apple Health is not changed.") }
                }
            }
            .disabled(deleting)
            .navigationTitle("Profile")
            .sheet(isPresented: $showNutrition) {
                NutritionView()
                    .presentationDragIndicator(.visible)
            }
            .alert(FitnessTheme.name, isPresented: $isShowingStatus) {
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
        Section("Apple Health") { HealthConnection(controls: true) }
    }

    @State private var showNutrition = false
    @State private var deletionPrompt = false
    @State private var deletionPassword = ""
    @State private var deleting = false

    private func deleteAccount() async {
        guard !deleting else { return }
        deleting = true
        defer { deleting = false; deletionPassword = "" }
        do {
            try await accountSession.deleteAccount(password: deletionPassword)
        } catch {
            showStatus("Couldn’t confirm deletion. Check your password and connection before trying again.")
            return
        }
        do {
            try modelContext.delete(model: TrainingDraft.self)
            try modelContext.delete(model: Workout.self)
            try modelContext.delete(model: Meal.self)
            try modelContext.delete(model: FitnessGoal.self)
            try modelContext.delete(model: DailyActivity.self)
            try modelContext.save()
        } catch {
            accountSession.statusMessage = "Account deleted. Remove the app to clear remaining local data."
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
            // RootTabView starts sync with the newly authenticated account's store.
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
            defer { isSyncingDjango = false }
            guard await sync.refreshAll(in: modelContext),
                  await sync.uploadLocalSnapshot(from: modelContext) else {
                showStatus("Sync didn’t finish. Check your connection and try again.")
                return
            }
            try? await accountSession.fetchSyncStatus()
            showStatus("Sync finished.")
        }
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
