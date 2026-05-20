//
//  ContentView.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            TabView {
                WorkoutView()
                    .tabItem {
                        Label("Workout", systemImage: "dumbbell")
                    }

                ExerciseLibraryView()
                    .tabItem {
                        Label("Exercises", systemImage: "figure.runner")
                    }

                SocialFeaturesView()
                    .tabItem {
                        Label("Social", systemImage: "person.2.fill")
                    }

                GamificationView()
                    .tabItem {
                        Label("Achievements", systemImage: "star.fill")
                    }

                HealthKitView()
                    .tabItem {
                        Label("Health", systemImage: "heart")
                    }
            }
        }
    }
}

#Preview {
    ContentView()
}
