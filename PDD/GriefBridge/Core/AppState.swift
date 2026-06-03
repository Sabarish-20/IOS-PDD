import Combine
import Foundation
import SwiftUI

final class AppState: ObservableObject {
    enum Phase {
        case splash
        case onboarding
        case auth
        case createMemoryProfile
        case home
    }

    enum Appearance: String, CaseIterable, Identifiable {
        case system
        case light
        case dark

        var id: String { rawValue }

        var title: String {
            switch self {
            case .system: return "System"
            case .light: return "Light"
            case .dark: return "Dark"
            }
        }

        var colorScheme: ColorScheme? {
            switch self {
            case .system: return nil
            case .light: return .light
            case .dark: return .dark
            }
        }
    }

    @Published var phase: Phase = .splash
    @Published var userDisplayName: String = "Friend"
    @Published var appearance: Appearance
    
    @Published var isAuthenticated = false
    @Published var token: String? = nil
    @Published var userId: String? = nil

    var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-uiTesting")
    }

    func advanceFromSplash() { phase = .onboarding }
    func completeOnboarding() { phase = .auth }
    
    @MainActor
    func signIn(username: String, password: String) async throws {
        let auth = try await GBAPIClient.shared.supabaseSignIn(username: username, password: password)
        self.token = auth.access_token
        self.userId = auth.user.id
        self.isAuthenticated = true
        
        // Fetch profile from Supabase if it exists
        if let profile = try? await GBAPIClient.shared.fetchProfile(token: auth.access_token, userId: auth.user.id) {
            self.userDisplayName = profile.name
            self.phase = .home
        } else {
            self.userDisplayName = username
            self.phase = .createMemoryProfile
        }
    }
    
    @MainActor
    func signUp(username: String, password: String) async throws {
        let auth = try await GBAPIClient.shared.supabaseSignUp(username: username, password: password)
        self.token = auth.access_token
        self.userId = auth.user.id
        self.isAuthenticated = true
        self.userDisplayName = username
        self.phase = .createMemoryProfile
    }
    
    @MainActor
    func signOut() {
        token = nil
        userId = nil
        isAuthenticated = false
        userDisplayName = "Friend"
        phase = .auth
    }

    func completeMemoryProfile() { phase = .home }

    init() {
        let raw = UserDefaults.standard.string(forKey: "gb.appearance") ?? Appearance.system.rawValue
        appearance = Appearance(rawValue: raw) ?? .system

        if ProcessInfo.processInfo.arguments.contains("-uiTesting") {
            phase = .onboarding
        }
    }

    func setAppearance(_ newValue: Appearance) {
        appearance = newValue
        UserDefaults.standard.set(newValue.rawValue, forKey: "gb.appearance")
    }
}
