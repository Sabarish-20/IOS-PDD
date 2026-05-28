import SwiftData
import SwiftUI
import UIKit

struct FamilyTreeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GBCollaborator.memoriesAdded, order: .reverse) private var collaborators: [GBCollaborator]

    @State private var newName: String = ""
    @State private var showingInviteShare = false
    @State private var inviteMessage = ""

    private let inviteURL = "https://griefbridge.app/invite"

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Invite collaborators")
                        .font(.headline)
                    HStack(spacing: 12) {
                        Button {
                            inviteMessage = "Join my GriefBridge family vault: \(inviteURL)"
                            showingInviteShare = true
                        } label: {
                            Label("Invite via link", systemImage: "link")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(GBTheme.primary)

                        Button {
                            openWhatsAppInvite()
                        } label: {
                            Label("WhatsApp", systemImage: "message.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.green)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Family members") {
                if collaborators.isEmpty {
                    ContentUnavailableView("No collaborators yet", systemImage: "person.3")
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(collaborators) { c in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(c.name)
                                    .font(.headline)
                                Text("\(c.memoriesAdded) memories added")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                incrementMemories(for: c)
                            } label: {
                                Image(systemName: "plus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Record memory added by \(c.name)")
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete(perform: deleteCollaborators)
                }
            }

            Section("Add family member") {
                TextField("Name", text: $newName)
                    .textInputAutocapitalization(.words)
                Button("Add family member") {
                    add()
                }
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle("Family")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            inviteMessage = "Join my GriefBridge family vault: \(inviteURL)"
        }
        .sheet(isPresented: $showingInviteShare) {
            ShareInviteSheet(message: inviteMessage)
        }
    }

    private func add() {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        modelContext.insert(GBCollaborator(name: trimmed, memoriesAdded: 0))
        try? modelContext.save()
        newName = ""
    }

    private func incrementMemories(for collaborator: GBCollaborator) {
        collaborator.memoriesAdded += 1
        try? modelContext.save()
    }

    private func deleteCollaborators(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(collaborators[index])
        }
        try? modelContext.save()
    }

    private func openWhatsAppInvite() {
        let text = "Join my GriefBridge family vault: \(inviteURL)"
        guard let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://wa.me/?text=\(encoded)") else { return }
        UIApplication.shared.open(url)
    }
}

private struct ShareInviteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let message: String

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Share this invite with family so they can add memories to your vault.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                ShareLink(item: message) {
                    Label("Share invite link", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(GBTheme.primary)
                .padding(.horizontal)
            }
            .padding(.vertical, 24)
            .navigationTitle("Invite family")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

#Preview {
    NavigationStack { FamilyTreeView() }
        .modelContainer(for: [GBCollaborator.self], inMemory: true)
}
