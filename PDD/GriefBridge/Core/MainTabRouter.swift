import Combine
import SwiftUI

/// Coordinates tab selection and shared sheets across the main tab experience.
@MainActor
final class MainTabRouter: ObservableObject {
    @Published var selectedTab: MainTabView.Tab = .home
    @Published var showingAddMemory = false

    func selectTab(_ tab: MainTabView.Tab) {
        selectedTab = tab
    }

    func presentAddMemory() {
        showingAddMemory = true
    }
}
