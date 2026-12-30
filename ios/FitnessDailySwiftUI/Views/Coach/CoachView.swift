import SwiftUI

struct CoachView: View {
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var accountSession: AccountSession
    @StateObject private var viewModel = CoachViewModel()
    @State private var useCoach = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    heroCard
                    Toggle("Use my workout history and messages for AI coaching", isOn: $useCoach)
                    if useCoach {
                        chatCard
                        DisclosureGroup("Create a workout plan") { generatorCard }
                    } else {
                        Text("Turn this on to ask a question or build a plan. You can still exercise from Today without it.").foregroundStyle(.secondary)
                    }
                    DisclosureGroup("My workout plans") { workoutPlansSection }
                    DisclosureGroup("Exercise guide") { exerciseLibrarySection }
                    DisclosureGroup("Badges") { badgesSection }
                }
                .padding()
            }
            .background(FitnessTheme.appBackground(for: colorScheme).ignoresSafeArea())
            .navigationTitle("Coach")
            .toolbar {
                Button {
                    Task { await viewModel.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(viewModel.isLoading)
                .accessibilityLabel("Refresh coach data")
            }
            .task {
                if let choices = viewModel.preferences {
                    viewModel.goal = choices.goal == "Cardio" ? "endurance" : choices.goal.lowercased()
                    viewModel.duration = choices.minutes
                    viewModel.equipment = choices.gear == "None" ? "bodyweight" : choices.gear
                }
                await viewModel.refresh()
            }
            .alert("Coach", isPresented: $viewModel.isShowingAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(viewModel.alertMessage)
            }
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Fitness Coach", systemImage: "sparkles")
                .font(.headline)
                .foregroundStyle(FitnessTheme.primary)
            Text("Chat saves your questions to your account. It uses recent activity and conversation history. For general guidance only, not medical advice. Today’s workout works without chat.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if viewModel.isLoading {
                ProgressView("Syncing your coach…")
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .productCard()
    }

    private var chatCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Coach chat", systemImage: "message.fill")
                    .font(.title3.weight(.semibold))
            }

            if viewModel.chatMessages.isEmpty {
                Text("Ask about your workouts, meals, goals, recovery, or next plan. Your coach uses your saved fitness history.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(viewModel.chatMessages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 300)
                    .onChange(of: viewModel.chatMessages.count) {
                        if let last = viewModel.chatMessages.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Ask your coach…", text: $viewModel.chatDraft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.roundedBorder)

                Button {
                    Task {
                        await viewModel.sendChatMessage()
                    }
                } label: {
                    if viewModel.isSendingChat {
                        ProgressView()
                    } else {
                        Image(systemName: "paperplane.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(FitnessTheme.primary)
                .disabled(
                    viewModel.chatDraft
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                        .isEmpty || viewModel.isSendingChat
                )
            }
        }
        .padding()
        .productCard()
    }

    private var generatorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Generate Workout")
                .font(.title3.weight(.semibold))

            Picker("Goal", selection: $viewModel.goal) {
                Text("Strength").tag("strength")
                Text("Hypertrophy").tag("hypertrophy")
                Text("Endurance").tag("endurance")
                Text("Mobility").tag("mobility")
            }
            .pickerStyle(.segmented)

            HStack {
                TextField("Equipment", text: $viewModel.equipment)
                    .textFieldStyle(.roundedBorder)
                Stepper("\(viewModel.duration) min", value: $viewModel.duration, in: 10...90, step: 5)
                    .frame(maxWidth: 150)
            }

            Button {
                Task { await viewModel.generateWorkout() }
            } label: {
                Label("Build Workout", systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isLoading)
        }
        .padding()
        .productCard()
    }

    private var workoutPlansSection: some View {
        CoachSection(title: "Workout Plans", systemImage: "dumbbell.fill") {
            if viewModel.workoutPlans.isEmpty {
                Text("No generated plans yet. Create one above or sync your account.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.workoutPlans.prefix(5)) { plan in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(plan.name)
                            .font(.headline)
                        Text("\(plan.difficulty.capitalized) • \(plan.durationMinutes) min • \(plan.equipmentRequired)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !plan.exercisesJson.isEmpty {
                            Text(plan.exercisesJson.prefix(3).map(\.exercise).joined(separator: " • "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    private var exerciseLibrarySection: some View {
        CoachSection(title: "Exercise Library", systemImage: "figure.run") {
            if viewModel.exercises.isEmpty {
                Text("Exercise library is ready. Sync your account to load available exercises.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.exercises.prefix(6)) { exercise in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(exercise.name)
                                .font(.headline)
                            Text(exercise.category.capitalized + " • " + exercise.difficulty.capitalized)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !exercise.musclesTargeted.isEmpty {
                                Text(exercise.musclesTargeted.joined(separator: ", "))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Text(exercise.equipment)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(FitnessTheme.primary.opacity(0.12), in: Capsule())
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var socialSection: some View {
        CoachSection(title: "Social Challenges", systemImage: "person.2.fill") {
            if viewModel.challenges.isEmpty {
                Text("No active challenges yet. Keep training and check back for new leaderboards.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.challenges.prefix(4)) { challenge in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(challenge.name)
                            .font(.headline)
                        Text(challenge.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Target: \(challenge.targetValue) \(challenge.goalType)")
                            .font(.caption2)
                            .foregroundStyle(FitnessTheme.primary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var badgesSection: some View {
        CoachSection(title: "Badges", systemImage: "star.fill") {
            if viewModel.badges.isEmpty {
                Text("Badges are ready. Keep training to unlock achievements.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(viewModel.badges.prefix(6)) { badge in
                        VStack(spacing: 6) {
                            Image(systemName: badge.icon.isEmpty ? "star.fill" : badge.icon)
                                .font(.title2)
                                .foregroundStyle(FitnessTheme.warning)
                            Text(badge.name)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Text("\(badge.pointsValue) pts • \(badge.rarity.capitalized)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(FitnessTheme.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
    }
}

private struct CoachSection<Content: View>: View {
    let title: String
    let systemImage: String
    private let content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(FitnessTheme.primary)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .productCard()
    }
}

private struct ChatBubble: View {
    let message: AIChatMessageDTO

    private var isUser: Bool { message.role == "user" }

    var body: some View {
        HStack {
            if isUser { Spacer(minLength: 32) }

            VStack(alignment: .leading, spacing: 4) {
                Text(isUser ? "You" : "Coach")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(isUser ? .white.opacity(0.8) : FitnessTheme.primary)
                Text(message.content)
                    .font(.subheadline)
                    .foregroundStyle(isUser ? .white : .primary)
            }
            .padding(10)
            .background(isUser ? FitnessTheme.message : FitnessTheme.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            if !isUser { Spacer(minLength: 32) }
        }
    }
}

@MainActor
final class CoachViewModel: ObservableObject {
    @Published var workoutPlans: [AIWorkoutPlanDTO] = []
    @Published var exercises: [AIExerciseLibraryDTO] = []
    @Published var challenges: [AIChallengeDTO] = []
    @Published var badges: [AIBadgeDTO] = []
    @Published var chatMessages: [AIChatMessageDTO] = []
    @Published var chatDraft = ""
    @Published var goal = "strength"
    @Published var equipment = "bodyweight"
    @Published var duration = 45
    @Published var isLoading = false
    @Published var isSendingChat = false
    @Published var isShowingAlert = false
    @Published var alertMessage = ""

    private let service: AICoachService

    init(service: AICoachService = .shared) {
        self.service = service
    }

    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        async let plansResult: Result<[AIWorkoutPlanDTO], Error> = load { try await service.fetchWorkoutPlans() }
        async let exercisesResult: Result<[AIExerciseLibraryDTO], Error> = load { try await service.fetchExercises() }

        async let badgesResult: Result<[AIBadgeDTO], Error> = load { try await service.fetchBadges() }
        async let chatResult: Result<[AIChatMessageDTO], Error> = load { try await service.fetchChatHistory() }

        switch await plansResult {
        case .success(let plans): workoutPlans = plans
        case .failure: break
        }

        switch await exercisesResult {
        case .success(let value): exercises = value
        case .failure: break
        }


        switch await badgesResult {
        case .success(let value): badges = value
        case .failure: break
        }

        switch await chatResult {
        case .success(let value): chatMessages = value
        case .failure: break
        }
    }

    private func load<Value>(_ operation: () async throws -> Value) async -> Result<Value, Error> {
        do {
            return .success(try await operation())
        } catch {
            return .failure(error)
        }
    }

    func sendChatMessage() async {
        let message = chatDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }

        chatDraft = ""
        isSendingChat = true
        defer { isSendingChat = false }

        do {
            let response = try await service.sendChatMessage(message)
            chatMessages = response.messages
        } catch AICoachAPIError.requestFailed(400, _) {
            alertMessage = "Coach couldn’t answer this question. Stop if you feel pain or dizziness. For symptoms or dietary concerns, seek qualified medical advice."
            isShowingAlert = true
        } catch {
            alertMessage = "Coach couldn’t connect. Your workout in Today is still available. Check your history before retrying."
            isShowingAlert = true
        }
    }

    var preferences: DailyChoices? {
        guard let id = AccountSession.shared.user?.id,
              let data = UserDefaults.standard.data(forKey: "today.preferences.\(id)") else { return nil }
        return try? JSONDecoder().decode(DailyChoices.self, from: data)
    }

    func generateWorkout() async {
        isLoading = true
        defer { isLoading = false }
        let prefs = preferences ?? DailyChoices()
        let levels = ["Regular": "intermediate", "Experienced": "advanced"]
        let exclusions = (prefs.excluded ?? []).map { ["Comfortable squats": "Squat", "Wall push-ups": "Push-up"][$0] ?? $0 }
        do {
            let request = AIWorkoutGenerationRequest(
                goal: goal,
                fitnessLevel: levels[prefs.level] ?? "beginner",
                equipment: equipment,
                duration: duration,
                location: prefs.place.lowercased(),
                energy: Calendar.current.isDateInToday(prefs.checkedAt) ? prefs.energy.lowercased() : "medium",
                focus: [goal],
                avoid: exclusions
            )
            let plan = try await service.generateWorkout(request)
            workoutPlans.insert(plan, at: 0)
            alertMessage = "Generated \(plan.name)."
            isShowingAlert = true
        } catch {
            alertMessage = "Coach couldn’t connect. Your workout in Today is still available. Check your history before retrying."
            isShowingAlert = true
        }
    }
}
