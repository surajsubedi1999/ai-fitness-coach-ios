import SwiftUI

struct SettingsView: View {
    @AppStorage("preferredTheme") private var preferredTheme = "System"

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

                Section("Coming Next") {
                    Label("HealthKit sync", systemImage: "heart.text.square")
                    Label("Apple Watch workout tracking", systemImage: "applewatch")
                    Label("Django account sync", systemImage: "server.rack")
                    Label("AI fitness coach", systemImage: "sparkles")
                }
            }
            .navigationTitle("Settings")
        }
    }
}
