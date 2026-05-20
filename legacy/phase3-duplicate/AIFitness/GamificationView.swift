//
//  GamificationView.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import SwiftUI

struct GamificationView: View {
    @State private var activeStreak: Int = 0
    @State private var ownedBadges: [Badge] = []
    @State private var availableBadges: [Badge] = []
    @State private var currentPoints: Int = 0
    @State private var currentLevel: String = "Novice"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Stats Card
                    statsCard()

                    // Streak Section
                    streakSection()

                    // Badges Section
                    badgesSection()

                    // Points & Level Section
                    pointsLevelSection()
                }
                .navigationTitle("Achievements")
            }
        }
    }

    func statsCard() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("📊 Your Stats")
                .font(.title2.bold())

            HStack(spacing: 16) {
                statCard(icon: "flame.fill", value: "\(activeStreak)", label: "Day Streak")
                statCard(icon: "star.fill", value: "\(currentPoints)", label: "Points")
                statCard(icon: "trophy.fill", value: "\(ownedBadges.count)", label: "Badges")
            }
        }
        .padding()
        .background(Color.orange.opacity(0.1))
        .cornerRadius(16)
        .padding(.horizontal)
    }

    func statCard(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundColor(.orange)

            Text(value)
                .font(.system(size: 24, weight: .bold))

            Text(label)
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color.white)
        .cornerRadius(12)
    }

    func streakSection() -> some View {
        Section {
            HStack {
                // Streak Flame
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 40))
                        .foregroundColor(.orange)

                    Text("🔥 \(activeStreak) Day Streak")
                        .font(.headline)

                    Text("Keep it up!")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                // Streak Extension Button
                Button {
                    extendStreak()
                } label: {
                    Label("Extend", systemImage: "arrow.clockwise")
                        .font(.headline)
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.orange)
                        .cornerRadius(12)
                }
                .disabled(activeStreak == 0)
            }
        } header: {
            Text("Your Current Streak")
        }
    }

    func extendStreak() {
        // API call to extend streak
        print("Extending streak to \(activeStreak + 1) days")
    }

    func badgesSection() -> some View {
        Section {
            HStack(spacing: 12) {
                ForEach(ownedBadges) { badge in
                    badgeBadge(badge)
                }

                if availableBadges.isEmpty {
                    Text("No available badges at the moment")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } header: {
            Text("🏆 Your Badges")
        }
    }

    func badgeBadge(_ badge: Badge) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(Color.gold)
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: "star.fill")
                        .font(.title2)
                        .foregroundColor(.white)
                )

            Text(badge.name)
                .font(.caption)
                .lineLimit(1)

            Text(badge.rarity)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 4)
    }

    func pointsLevelSection() -> some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Level \(currentLevel)")
                        .font(.headline)

                    Text("You're on fire! 🔥")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Text("\(currentPoints) pts")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.orange)
            }
        } header: {
            Text("Progress")
        }
    }
}

// MARK: - Badge Model

struct Badge: Identifiable {
    let id = UUID()
    let name: String
    let rarity: String
    let earnedDate: Date
    let description: String
}

#Preview {
    GamificationView()
}
