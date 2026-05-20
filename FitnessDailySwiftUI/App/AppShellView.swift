import SwiftUI

struct AppShellView: View {
    @EnvironmentObject private var accountSession: AccountSession
    @State private var didBootstrap = false

    var body: some View {
        Group {
            if accountSession.isAuthenticated && didBootstrap {
                RootTabView()
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else if accountSession.hasStoredToken && !didBootstrap {
                SplashAuthView()
            } else {
                AuthView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: accountSession.isAuthenticated)
        .task {
            guard !didBootstrap else { return }
            if accountSession.hasStoredToken {
                await accountSession.bootstrap()
            }
            didBootstrap = true
        }
    }
}

private struct SplashAuthView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            FitnessTheme.appBackground(for: colorScheme)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(FitnessTheme.energy)
                    .padding(22)
                    .background(FitnessTheme.primary.opacity(0.14), in: Circle())

                Text("Fitness Daily")
                    .font(.title.bold())

                ProgressView("Restoring your session…")
                    .tint(FitnessTheme.primary)
            }
            .padding(28)
            .productCard()
            .padding()
        }
    }
}
