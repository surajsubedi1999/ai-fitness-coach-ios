//
//  WorkoutSession.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import Foundation

class WorkoutSession: ObservableObject {
    @Published var exercises: [WorkoutExercise] = []
    @Published var isCompleting = false
    @Published var duration: TimeInterval = 0
    @Published var rating: Int?
    @Published var exhaustion: Int?
    @Published var notes: String = ""
    @Published var completed = false
    @Published var timestamp: Date?

    func initialize(exercises: [Exercise]) {
        self.exercises = exercises.map { WorkoutExercise(exercise: $0, completed: false, sets: 0) }
    }

    func markExerciseComplete(_ exerciseIndex: Int, sets: Int, reps: Int) {
        exercises[exerciseIndex].completed = true
        exercises[exerciseIndex].sets = sets
        exercises[exerciseIndex].reps = reps
    }

    func completeWorkout(rating: Int? = nil, exhaustion: Int? = nil, notes: String? = nil) {
        self.rating = rating
        self.exhaustion = exhaustion
        self.notes = notes ?? ""
        self.completed = true
        self.timestamp = Date()

        syncToBackend()
    }

    func syncToBackend() {
        // API call to save workout session
        print("Syncing workout completion")
    }
}

struct WorkoutExercise: Identifiable {
    let id = UUID()
    let exercise: Exercise
    var completed: Bool
    var sets: Int
    var reps: Int

    var progress: Double {
        (sets / exercise.recommendedSets) * 100
    }
}

struct Exercise {
    let name: String
    let category: String
    let recommendedSets: Int
    let recommendedReps: String
    let difficulty: String
}
