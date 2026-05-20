//
//  ExerciseLibraryView.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import SwiftUI

struct ExerciseLibraryView: View {
    @State private var searchQuery = ""
    @State private var selectedCategory: ExerciseCategory = .all

    let exercises: [Exercise] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Search Bar
                    searchBar()

                    // Filter Bar
                    filterBar()

                    // Exercises Grid
                    exercisesGrid()
                }
                .navigationTitle("Exercise Library")
                .searchable(text: $searchQuery)
            }
        }
    }

    func searchBar() -> some View {
        VStack {
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("Search exercises", text: $searchQuery)
                .textFieldStyle(.plain)

                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
    }

    func filterBar() -> some View {
        HStack(spacing: 8) {
            Button {
                selectedCategory = .all
            } label: {
                Label("All", systemImage: "circle.fill")
                    .foregroundColor(selectedCategory == .all ? .blue : .secondary)
                    .padding()
            }

            Button {
                selectedCategory = .strength
            } label: {
                Label("Strength", systemImage: "dumbbell.fill")
                    .foregroundColor(selectedCategory == .strength ? .blue : .secondary)
                    .padding()
            }

            Button {
                selectedCategory = .cardio
            } label: {
                Label("Cardio", systemImage: "figure.runner")
                    .foregroundColor(selectedCategory == .cardio ? .blue : .secondary)
                    .padding()
            }

            Button {
                selectedCategory = .flexibility
            } label: {
                Label("Flexibility", systemImage: "heart.fill")
                    .foregroundColor(selectedCategory == .flexibility ? .blue : .secondary)
                    .padding()
            }
        }
    }

    func exercisesGrid() -> some View {
        ScrollView(showsIndicators: false) {
            LazyVGrid(columns: [
                GridItem(.flexible(), minimumSpacing: 12),
                GridItem(.flexible(), minimumSpacing: 12)
            ], spacing: 16) {
                ForEach(exercises) { exercise in
                    if shouldShowExercise(exercise) {
                        exerciseCard(exercise)
                    }
                }
            }
        }
    }

    func shouldShowExercise(_ exercise: Exercise) -> Bool {
        if selectedCategory == .all { return true }
        return exercise.category == selectedCategory.rawValue
    }

    func exerciseCard(_ exercise: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(exercise.name)
                .font(.headline)

            Text("💪 \(exercise.muscles)")
                .font(.caption)
                .foregroundColor(.secondary)

            Button {
                showExerciseDetail(exercise)
            } label: {
                Label("View", systemImage: "info.circle.fill")
                    .foregroundColor(.blue)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
    }

    func showExerciseDetail(_ exercise: Exercise) {
        // Show detail view
        print("Showing exercise: \(exercise.name)")
    }
}

// MARK: - Exercise Category

enum ExerciseCategory: String, CaseIterable {
    case all = "all"
    case strength = "strength"
    case cardio = "cardio"
    case flexibility = "flexibility"
}

struct Exercise: Identifiable {
    let id = UUID()
    let name: String
    let category: String
    let muscles: String
    let difficulty: String
    let videoURL: String?
    let progressions: [String]?
    let regressions: [String]?
}

#Preview {
    ExerciseLibraryView()
}
