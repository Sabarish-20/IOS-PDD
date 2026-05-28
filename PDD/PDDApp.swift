//
//  PDDApp.swift
//  PDD
//
//  Created by Sabarish on 5/8/26.
//

import SwiftUI
import SwiftData

@main
struct GriefBridgeApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environmentObject(appState)
                .preferredColorScheme(appState.appearance.colorScheme)
        }
        .modelContainer(for: [
            GBUser.self,
            GBMemoryProfile.self,
            GBMemoryItem.self,
            GBJournalEntry.self,
            GBCollaborator.self
        ])
    }
}
