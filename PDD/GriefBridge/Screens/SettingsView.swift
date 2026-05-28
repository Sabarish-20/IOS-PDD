import SwiftData
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var tabRouter: MainTabRouter
    @Query(sort: \GBMemoryProfile.fullName) private var profiles: [GBMemoryProfile]

    @State private var milestoneAlerts = true
    @State private var dailyPrompts = true
    @State private var privateMode = true
    @State private var showingFeedback = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    GBLogo(size: 52)
                        .frame(width: 52, height: 52)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(appState.userDisplayName)
                            .font(.headline)
                        Text("GriefBridge member")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("Appearance") {
                Picker("Theme", selection: Binding(get: { appState.appearance }, set: { appState.setAppearance($0) })) {
                    ForEach(AppState.Appearance.allCases) { a in
                        Text(a.title).tag(a)
                    }
                }
                .accessibilityIdentifier(GBAccessibilityID.settingsThemePicker)
            }

            Section("Memory profile settings") {
                if profiles.isEmpty {
                    Button("Create memory profile") {
                        appState.phase = .createMemoryProfile
                    }
                } else {
                    ForEach(profiles) { p in
                        HStack {
                            Text(p.fullName)
                            Spacer()
                            Text(p.relationship.rawValue)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Notifications") {
                Toggle("Milestone alerts", isOn: $milestoneAlerts)
                Toggle("Daily journal prompts", isOn: $dailyPrompts)
            }

            Section("Privacy") {
                Toggle("Private by default", isOn: $privateMode)
                NavigationLink("Manage collaborators") {
                    FamilyTreeView()
                }
                NavigationLink("Memory Vault") {
                    MemoryVaultView(onAddMemory: { tabRouter.presentAddMemory() })
                }
                .accessibilityIdentifier(GBAccessibilityID.settingsMemoryVaultLink)
            }

            Section("About GriefBridge") {
                LabeledContent("Tagline", value: "Keep their memory alive")
                Button("Send feedback") {
                    showingFeedback = true
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .listStyle(.insetGrouped)
        .sheet(isPresented: $showingFeedback) {
            FeedbackSheet()
        }
    }
}

private struct FeedbackSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Your feedback") {
                    TextEditor(text: $message)
                        .frame(minHeight: 120)
                }
                Section {
                    ShareLink(
                        item: message.isEmpty ? "GriefBridge feedback" : message,
                        subject: Text("GriefBridge feedback"),
                        message: Text("Thanks for helping us improve GriefBridge.")
                    ) {
                        Label("Share feedback", systemImage: "square.and.arrow.up")
                    }
                    .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if let url = URL(string: "mailto:support@griefbridge.app?subject=GriefBridge%20Feedback") {
                        Link(destination: url) {
                            Label("Email support", systemImage: "envelope")
                        }
                    }
                }
            }
            .navigationTitle("Send feedback")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    NavigationStack { SettingsView() }
        .environmentObject(AppState())
        .environmentObject(MainTabRouter())
        .modelContainer(for: [GBMemoryProfile.self], inMemory: true)
}
