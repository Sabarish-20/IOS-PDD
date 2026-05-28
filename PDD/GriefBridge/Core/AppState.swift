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

    var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-uiTesting")
    }

    func advanceFromSplash() { phase = .onboarding }
    func completeOnboarding() { phase = .auth }
    func completeAuth() {
        userDisplayName = "Friend"
        phase = .createMemoryProfile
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
