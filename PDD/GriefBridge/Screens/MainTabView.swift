import SwiftData
import SwiftUI

struct MainTabView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @StateObject private var tabRouter = MainTabRouter()

    @Query(sort: \GBMemoryProfile.fullName) private var profiles: [GBMemoryProfile]

    enum Tab: Hashable {
        case home, chat, voice, journal, settings
    }

    private var primaryProfile: GBMemoryProfile? { profiles.first }

    init() {
        // Configure standard tab bar appearance to prevent unwanted color shifts
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithDefaultBackground()
        tabBarAppearance.backgroundColor = .systemBackground
        UITabBar.appearance().standardAppearance = tabBarAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance
        
        // Configure standard navigation bar appearance globally
        let navBarAppearance = UINavigationBarAppearance()
        navBarAppearance.configureWithOpaqueBackground()
        navBarAppearance.backgroundColor = .systemBackground
        navBarAppearance.titleTextAttributes = [.foregroundColor: UIColor.label]
        navBarAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.label]
        UINavigationBar.appearance().standardAppearance = navBarAppearance
        UINavigationBar.appearance().compactAppearance = navBarAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navBarAppearance
    }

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
        .task {
            // Restore profile if local SwiftData query is empty but authenticated
            if profiles.isEmpty, let token = appState.token, let userId = appState.userId {
                do {
                    if let remoteProfile = try await GBAPIClient.shared.fetchProfile(token: token, userId: userId) {
                        await MainActor.run {
                            let rel = GBRelationship(rawValue: remoteProfile.relationship ?? "") ?? .other
                            let traits = (remoteProfile.traits ?? []).compactMap(GBPersonalityTrait.init(rawValue:))
                            let alwaysSaid = remoteProfile.phrases?.first ?? ""
                            
                            let localProfile = GBMemoryProfile(
                                fullName: remoteProfile.name,
                                dateOfBirth: nil,
                                dateOfPassing: nil,
                                relationship: rel,
                                gender: remoteProfile.voiceModelUrl,
                                profilePhotoData: nil,
                                personalityTraits: traits,
                                alwaysSaid: alwaysSaid,
                                loveLanguage: .words,
                                topicsLoved: [],
                                voiceAssetNote: remoteProfile.voiceId != nil ? "Bridge Voice ID: \(remoteProfile.voiceId!)" : nil
                            )
                            modelContext.insert(localProfile)
                            try? modelContext.save()
                        }
                    }
                } catch {
                    print("Failed to restore memory profile on startup: \(error.localizedDescription)")
                }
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
