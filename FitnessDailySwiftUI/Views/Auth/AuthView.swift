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

    var body: some View {
        NavigationStack {
            ZStack {
                FitnessTheme.appBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        hero
                        formCard
                        storageCard
                    }
                    .padding()
                }
            }
            .navigationTitle(mode.title)
            .fitnessNavigationBarTitleDisplayModeInline()
            .alert("Fitness Daily", isPresented: $showMessage) {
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
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(FitnessTheme.energy)
                    .padding(14)
                    .background(FitnessTheme.primary.opacity(0.14), in: Circle())
                Spacer()
                Text("PERSONAL COACH")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(FitnessTheme.primary)
                    .tracking(1.6)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(FitnessTheme.primary.opacity(0.12), in: Capsule())
            }

            Text("Fitness Daily")
                .font(.largeTitle.weight(.black))
            Text("Sign in first, then your workouts, meals, goals, plans, and coach chat stay saved to your account.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .productCard()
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
            Label("Your progress stays saved", systemImage: "icloud.and.arrow.up")
                .font(.headline)
                .foregroundStyle(FitnessTheme.primary)
            Text("After login, your workouts, meals, goals, and coach history are saved to your account so they can come back after reinstalling.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Label("Your coach uses your saved fitness history to give more personal guidance.", systemImage: "sparkles")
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
        case .login: "Login to Home"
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
