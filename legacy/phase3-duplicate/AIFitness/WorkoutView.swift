//
//  WorkoutView.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import SwiftUI
import Combine

struct WorkoutView: View {
    @State private var selectedWorkout: WorkoutPlan?
    @State private var showWorkoutGenerator = false

    let workoutPlans: [WorkoutPlan] = []

    var body: some View {
        ScrollView {
            VStack {
                // Daily Workout Card
                dailyWorkoutCard()

                // Workout History
                workoutHistoryList()
            }
            .navigationTitle("Today's Workout")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showWorkoutGenerator = true
                    } label: {
                        Label("Generate", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showWorkoutGenerator) {
                WorkoutGeneratorView()
            }
        }
    }

    func dailyWorkoutCard() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("🔥 Today's Workout")
                .font(.title2.bold())
                .foregroundColor(.primary)

            if let workout = selectedWorkout {
                workoutCard(workout)
            } else {
                placeholderCard()
            }
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(16)
    }

    func workoutCard(_ workout: WorkoutPlan) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(workout.name)
                .font(.headline)

            Text("⏱️ \(workout.duration) minutes")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Text("💪 \(workout.muscleGroups)")
                .font(.subheadline)

            HStack {
                ForEach(workout.exercises) { exercise in
                    Label(
                        title: exercise.name,
                        icon: exercise.type
                    )
                    .font(.subheadline)
                }
            }

            Button {
                startWorkout(workout)
            } label: {
                HStack {
                    Image(systemName: "play.fill")
                    Text("Start Workout")
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .cornerRadius(12)
            }
        }
    }

    func placeholderCard() -> some View {
        VStack {
            Text("No workout generated yet!")
                .font(.headline)
            Text("Tap 'Generate' to create your personalized workout plan.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    func startWorkout(_ workout: WorkoutPlan) {
        // Present workout session view
        print("Starting workout: \(workout.name)")
    }

    func workoutHistoryList() -> some View {
        Section {
            Text("Recent Workouts")
            // Implement history list
        } header: {
            Text("Workout History")
        }
    }
}

// MARK: - Workout Plan Model

struct WorkoutPlan: Identifiable {
    let id = UUID()
    let name: String
    let muscleGroups: String
    let duration: Int
    let exercises: [Exercise]
}

// MARK: - Exercise Model

struct Exercise: Identifiable {
    let id = UUID()
    let name: String
    let type: String
    let sets: Int
    let reps: String
}

struct WorkoutGeneratorView: View {
    @Environment(\.dismiss) var dismiss
    @State private var userName: String = ""
    @State private var goal: String = "strength"
    @State private var equipment: String = "bodyweight"
    @State private var duration: String = "30min"

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("Your Name", text: $userName)

                    Picker("Goal", selection: $goal) {
                        Text("Strength").tag("strength")
                        Text("Hypertrophy").tag("hypertrophy")
                        Text("Endurance").tag("endurance")
                        Text("Flexibility").tag("flexibility")
                    }

                    Picker("Equipment", selection: $equipment) {
                        Text("Bodyweight").tag("bodyweight")
                        Text("Dumbbells").tag("dumbbells")
                        Text("Kettlebells").tag("kettlebells")
                        Text("Full Gym").tag("full_gym")
                    }
                } header: {
                    Text("Workout Settings")
                }
            }
            .navigationTitle("Generate Workout")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        generateWorkout()
                    } label: {
                        Label("Generate", systemImage: "wand.and.stars")
                    }
                }
            }
        }
    }

    func generateWorkout() {
        // Call API to generate workout
        print("Generating workout for: \(userName)")
        dismiss()
    }
}

#Preview {
    WorkoutView()
}
