//
//  SocialFeaturesView.swift
//  AIFitness
//
//  Created by Suraj Subedi
//  AI Fitness App - Phase 3
//

import SwiftUI

struct SocialFeaturesView: View {
    @State private var showFriendRequest = false
    @State private var showChallengeCreation = false
    @State private var friends: [Friend] = []
    @State private var challenges: [Challenge] = []
    @State private var currentChallenge: Challenge?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Friends Section
                    friendsSection()

                    // Active Challenges Section
                    challengesSection()

                    // Leaderboard Section
                    leaderboardSection()
                }
                .navigationTitle("Social")
            }
        }
        .sheet(isPresented: $showFriendRequest) {
            FriendRequestView()
        }
        .sheet(isPresented: $showChallengeCreation) {
            ChallengeCreationView()
        }
    }

    func friendsSection() -> some View {
        Section {
            ForEach(friends) { friend in
                friendCard(friend)
            }
        } header: {
            Text("Friends (\(friends.count))")
            Button {
                showFriendRequest = true
            } label: {
                Label("Add Friend", systemImage: "plus")
            }
        }
    }

    func friendCard(_ friend: Friend) -> some View {
        HStack {
            Circle()
                .fill(Color.blue)
                .frame(width: 50, height: 50)
                .overlay(
                    Text(friend.name.prefix(1).uppercased())
                        .font(.title2)
                        .foregroundColor(.white)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(friend.name)
                    .font(.headline)

                Text("❤️ \(friend.connectionCount) challenges together")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button {
                // Show friend profile
            } label: {
                Image(systemName: "person.2.fill")
                    .foregroundColor(.blue)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    func challengesSection() -> some View {
        Section {
            ForEach(challenges) { challenge in
                challengeCard(challenge)
            }
        } header: {
            Text("Active Challenges")
            Button {
                showChallengeCreation = true
            } label: {
                Label("Create Challenge", systemImage: "plus")
            }
        }
    }

    func challengeCard(_ challenge: Challenge) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(challenge.name)
                .font(.headline)

            Text(challenge.description)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)

            HStack {
                Text("🎯 \(challenge.goal)")
                Text("⏰ \(challenge.endDate, style: .relative)")
            }
            .font(.caption)
            .foregroundColor(.secondary)

            Button {
                joinChallenge(challenge)
            } label: {
                Label("Join", systemImage: "figure.2.fill")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()
                    .background(challenge.isJoined ? Color.gray : Color.green)
                    .cornerRadius(8)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    func leaderboardSection() -> some View {
        Section {
            HStack(alignment: .top, spacing: 8) {
                // Rank 1
                LeaderboardCard(rank: 1, name: "🥇 John Doe", score: 2500)

                // Rank 2
                LeaderboardCard(rank: 2, name: "🥈 Jane Smith", score: 2200)

                // Rank 3
                LeaderboardCard(rank: 3, name: "🥉 Bob Johnson", score: 1900)
            }
        } header: {
            Text("🏆 Weekly Leaderboard")
        }
    }

    func leaderboardCard(rank: Int, name: String, score: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(rank)")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(rank == 1 ? .orange : rank == 2 ? .gray : .bronze)

            Text(name)
                .font(.headline)

            Text("\(score) pts")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
    }

    func joinChallenge(_ challenge: Challenge) {
        // API call to join challenge
        print("Joining challenge: \(challenge.name)")
    }
}

// MARK: - Models

struct Friend: Identifiable {
    let id = UUID()
    let name: String
    let connectionCount: Int
}

struct Challenge: Identifiable {
    let id = UUID()
    let name: String
    let description: String
    let goal: String
    let endDate: Date
    let isJoined: Bool
    let participants: Int
}

struct LeaderboardCard: View {
    let rank: Int
    let name: String
    let score: Int

    var body: some View {
        VStack {
            Text("\(rank)")
                .font(.system(size: 16, weight: .bold))

            Text(name)
                .font(.headline)

            Text("\(score) pts")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

#Preview {
    SocialFeaturesView()
}
