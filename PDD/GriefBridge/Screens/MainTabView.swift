import SwiftData
import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var appState: AppState
    @StateObject private var tabRouter = MainTabRouter()

    @Query(sort: \GBMemoryProfile.fullName) private var profiles: [GBMemoryProfile]

    enum Tab: Hashable {
        case home, chat, voice, journal, settings
    }

    private var primaryProfile: GBMemoryProfile? { profiles.first }

    var body: some View {
        TabView(selection: $tabRouter.selectedTab) {
            HomeDashboardView()
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(Tab.home)

            Group {
                if let primaryProfile {
                    NavigationStack { PersonalityChatView(profile: primaryProfile) }
                } else {
                    NavigationStack { MissingProfileView() }
                }
            }
            .tabItem { Label("Chat", systemImage: "message.fill") }
            .tag(Tab.chat)

            Group {
                if let primaryProfile {
                    NavigationStack { VoiceInteractionView(profile: primaryProfile) }
                } else {
                    NavigationStack { MissingProfileView() }
                }
            }
            .tabItem { Label("Voice", systemImage: "waveform") }
            .tag(Tab.voice)

            NavigationStack { GriefJournalView() }
                .tabItem { Label("Journal", systemImage: "book.closed.fill") }
                .tag(Tab.journal)

            NavigationStack { SettingsView() }
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(Tab.settings)
        }
        .tint(GBTheme.primary)
        .environmentObject(tabRouter)
        .sheet(isPresented: $tabRouter.showingAddMemory) {
            NavigationStack {
                AddMemoryView()
            }
        }
    }
}

private struct MissingProfileView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ContentUnavailableView {
            Label("Create a memory profile first", systemImage: "person.crop.circle.badge.plus")
        } description: {
            Text("Add someone’s memory profile to unlock chat and voice.")
        } actions: {
            Button("Create memory profile") {
                appState.phase = .createMemoryProfile
            }
            .buttonStyle(.borderedProminent)
            .tint(GBTheme.primary)
        }
        .navigationTitle("GriefBridge")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    MainTabView()
        .environmentObject(AppState())
        .modelContainer(for: [
            GBUser.self,
            GBMemoryProfile.self,
            GBMemoryItem.self,
            GBJournalEntry.self,
            GBCollaborator.self
        ], inMemory: true)
}
