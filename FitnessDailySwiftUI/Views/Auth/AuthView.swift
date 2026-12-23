import SwiftUI

struct AuthView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var accountSession: AccountSession

    @State private var mode = AuthScreenMode.login
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var firstName = ""
    @State private var lastName = ""
    @State private var showMessage = false
    @State private var practicing = false

    var body: some View {
        NavigationStack {
            ZStack {
                FitnessTheme.appBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        hero
                        Button { practicing = true } label: {
                            Label("Try a workout without signing in", systemImage: "play.circle.fill")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }.workoutAction()
                            .fullScreenCover(isPresented: $practicing) { PracticeWorkout() }
                        formCard
                        storageCard
                        ServiceLinks()
                    }
                    .padding()
                }
            }
            .navigationTitle(mode.title)
            .tint(FitnessTheme.primary)
            .fitnessNavigationBarTitleDisplayModeInline()
            .alert(FitnessTheme.name, isPresented: $showMessage) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(accountSession.statusMessage ?? "Done.")
            }
            .task {
                username = accountSession.savedUsername
            }
            .onChange(of: accountSession.statusMessage) { _, newValue in
                showMessage = newValue?.isEmpty == false && !accountSession.isAuthenticated
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(FitnessTheme.action)
                    .padding(14)
                    .background(FitnessTheme.action.opacity(0.12), in: Circle())
                Spacer()
                Text("PERSONAL COACH")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(FitnessTheme.recovery)
                    .tracking(1.6)
            }

            Text(FitnessTheme.name)
                .font(.largeTitle.weight(.black))
            Text("Grow stronger, one set at a time. Start small, change the plan, and keep the progress you’ve made.")
                .font(.subheadline)
        }
        .padding(22).foregroundStyle(.white)
        .background(FitnessTheme.ink, in: RoundedRectangle(cornerRadius: 24))
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Picker("Mode", selection: $mode) {
                ForEach(AuthScreenMode.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)

            TextField("Username", text: $username)
                .fitnessTextInputAutocapitalizationNever()
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)

            if mode == .register {
                TextField("Email", text: $email)
                    .fitnessTextInputAutocapitalizationNever()
                    .fitnessEmailKeyboard()
                    .textFieldStyle(.roundedBorder)
                HStack {
                    TextField("First name", text: $firstName)
                        .textFieldStyle(.roundedBorder)
                    TextField("Last name", text: $lastName)
                        .textFieldStyle(.roundedBorder)
                }
            }

            SecureField("Password", text: $password)
                .textFieldStyle(.roundedBorder)

            if mode == .register {
                Text("Use at least 8 characters for your password.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task { await authenticate() }
            } label: {
                HStack {
                    Label(mode.buttonTitle, systemImage: mode.systemImage)
                    Spacer()
                    if accountSession.isLoading {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(FitnessTheme.primary)
            .disabled(accountSession.isLoading || username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)

            if let message = accountSession.statusMessage, !message.isEmpty {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(accountSession.isAuthenticated ? FitnessTheme.primary : FitnessTheme.accent)
            }
        }
        .padding()
        .productCard()
    }

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Practice or save your progress", systemImage: "person.crop.circle")
                .font(.headline)
            Text("Practice stays in memory until you exit or quit. Sign in to keep your history and sync workouts, meals and goals when connected.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Label("AI coaching is optional. Choose whether to use your synced history and messages in Coach.", systemImage: "sparkles")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding()
        .productCard()
    }

    private func authenticate() async {
        switch mode {
        case .login:
            await accountSession.login(username: username, password: password)
        case .register:
            await accountSession.register(username: username, email: email, password: password, firstName: firstName, lastName: lastName)
        }
        password = accountSession.isAuthenticated ? "" : password
        showMessage = !accountSession.isAuthenticated
    }
}

private enum AuthScreenMode: String, CaseIterable, Identifiable {
    case login
    case register

    var id: String { rawValue }

    var title: String {
        switch self {
        case .login: "Login"
        case .register: "Register"
        }
    }

    var buttonTitle: String {
        switch self {
        case .login: "Sign in"
        case .register: "Create Account"
        }
    }

    var systemImage: String {
        switch self {
        case .login: "rectangle.portrait.and.arrow.right"
        case .register: "person.badge.plus"
        }
    }
}

private extension View {
    @ViewBuilder
    func fitnessTextInputAutocapitalizationNever() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never)
        #else
        self
        #endif
    }

    @ViewBuilder
    func fitnessEmailKeyboard() -> some View {
        #if os(iOS)
        self.keyboardType(.emailAddress)
        #else
        self
        #endif
    }

    @ViewBuilder
    func fitnessNavigationBarTitleDisplayModeInline() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
