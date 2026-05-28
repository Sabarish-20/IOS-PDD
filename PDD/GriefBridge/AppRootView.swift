import SwiftUI
import SwiftData

struct AppRootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ZStack {
            switch appState.phase {
            case .splash:
                SplashView()
            case .onboarding:
                OnboardingView()
            case .auth:
                AuthView()
            case .createMemoryProfile:
                CreateMemoryProfileView()
            case .home:
                MainTabView()
            }
        }
        .animation(.snappy, value: appState.phase)
    }
}

#Preview {
    AppRootView()
        .environmentObject(AppState())
        .modelContainer(for: [
            GBUser.self,
            GBMemoryProfile.self,
            GBMemoryItem.self,
            GBJournalEntry.self,
            GBCollaborator.self
        ], inMemory: true)
}

