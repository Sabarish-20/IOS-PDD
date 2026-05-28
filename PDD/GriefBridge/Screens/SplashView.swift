import SwiftUI

struct SplashView: View {
    @EnvironmentObject private var appState: AppState
    @State private var appear = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(.systemBackground),
                    Color(.secondarySystemBackground),
                    Color(.systemBackground)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                GBLogo(size: 112)

                VStack(spacing: 6) {
                    Text("GriefBridge")
                        .font(.system(.largeTitle, design: .serif).weight(.bold))

                    Text("Keep their memory alive")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .opacity(appear ? 1 : 0)
            .blur(radius: appear ? 0 : 14)
            .scaleEffect(appear ? 1 : 0.97)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) {
                appear = true
            }
            Task { @MainActor in
                if !appState.isUITesting {
                    try? await Task.sleep(for: .seconds(1.8))
                }
                appState.advanceFromSplash()
            }
        }
    }
}

#Preview {
    SplashView()
        .environmentObject(AppState())
}

