import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DailyActivity.date, order: .reverse) private var dailyActivities: [DailyActivity]

    @AppStorage("preferredTheme") private var preferredTheme = "System"
    @State private var isSyncingHealth = false
    @State private var healthSyncMessage: String?
    @State private var isShowingHealthMessage = false

    private let healthKitManager = HealthKitManager()

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    LabeledContent("Name", value: "Suraj")
                    LabeledContent("Plan", value: "Local MVP")
                }

                Section("Appearance") {
                    Picker("Theme", selection: $preferredTheme) {
                        Text("System").tag("System")
                        Text("Light").tag("Light")
                        Text("Dark").tag("Dark")
                    }
                }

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

                    Text("Reads steps, active calories, exercise minutes, and walking/running distance from HealthKit.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Coming Next") {
                    Label("Apple Watch workout tracking", systemImage: "applewatch")
                    Label("Django account sync", systemImage: "server.rack")
                    Label("AI fitness coach", systemImage: "sparkles")
                }
            }
            .navigationTitle("Settings")
            .alert("Apple Health", isPresented: $isShowingHealthMessage) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(healthSyncMessage ?? "Health sync finished.")
            }
        }
    }

    private func syncAppleHealth() {
        isSyncingHealth = true

        Task {
            do {
                try await healthKitManager.requestReadAuthorization()
                let summary = try await healthKitManager.fetchTodaySummary()
                let activity = upsertTodayActivity(with: summary)
                await DjangoSyncService.shared.upsert(activity)

                healthSyncMessage = "Synced \(summary.steps.formatted()) steps, \(summary.activeMinutes) active minutes, \(summary.caloriesBurned) calories, and \(summary.distanceKilometers.formatted(.number.precision(.fractionLength(1)))) km."
            } catch {
                healthSyncMessage = error.localizedDescription
            }

            isSyncingHealth = false
            isShowingHealthMessage = true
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
}
