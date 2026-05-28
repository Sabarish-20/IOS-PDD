import PhotosUI
import SwiftData
import SwiftUI

struct CreateMemoryProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState

    @State private var fullName = ""
    @State private var dob = Date()
    @State private var hasDob = false
    @State private var dop = Date()
    @State private var hasDop = false
    @State private var relationship: GBRelationship = .parent

    @State private var selectedTraits = Set<GBPersonalityTrait>()
    @State private var alwaysSaid = ""
    @State private var loveLanguage: GBLoveLanguage = .words
    @State private var topicsLovedText = ""
    @State private var topicsLoved: [String] = []

    @State private var profileItem: PhotosPickerItem?
    @State private var profileImageData: Data?

    @State private var voiceAssetNote: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color(.secondarySystemBackground))
                                .frame(width: 72, height: 72)
                                .overlay(
                                    Circle()
                                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                                )

                            if let profileImageData,
                               let uiImage = UIImage(data: profileImageData) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 72)
                                    .clipShape(Circle())
                            } else {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.system(size: 40, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Create memory profile")
                                .font(.headline)
                            Text("For the person who passed away")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }

                    PhotosPicker(selection: $profileItem, matching: .images) {
                        Label("Upload profile photo", systemImage: "photo")
                    }
                }

                Section("Basics") {
                    TextField("Full name", text: $fullName)
                        .textInputAutocapitalization(.words)
                        .accessibilityIdentifier(GBAccessibilityID.createProfileFullName)

                    Toggle("Date of birth", isOn: $hasDob.animation(.snappy))
                    if hasDob {
                        DatePicker("Born", selection: $dob, displayedComponents: .date)
                    }

                    Toggle("Date of passing", isOn: $hasDop.animation(.snappy))
                    if hasDop {
                        DatePicker("Passed", selection: $dop, displayedComponents: .date)
                    }

                    Picker("Relationship", selection: $relationship) {
                        ForEach(GBRelationship.allCases, id: \.self) { rel in
                            Text(rel.rawValue).tag(rel)
                        }
                    }
                }

                Section("Personality") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("How would you describe their personality?")
                            .font(.subheadline.weight(.semibold))

                        FlowWrap {
                            ForEach(GBPersonalityTrait.allCases, id: \.self) { t in
                                Chip(title: t.rawValue, isSelected: selectedTraits.contains(t)) {
                                    if selectedTraits.contains(t) {
                                        selectedTraits.remove(t)
                                    } else {
                                        selectedTraits.insert(t)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)

                    TextField("What did they always say?", text: $alwaysSaid, axis: .vertical)
                        .lineLimit(2...4)

                    Picker("How did they show love?", selection: $loveLanguage) {
                        ForEach(GBLoveLanguage.allCases, id: \.self) { l in
                            Text(l.rawValue).tag(l)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("What topics did they love?")
                            .font(.subheadline.weight(.semibold))

                        HStack {
                            TextField("Add a topic (e.g., Cricket)", text: $topicsLovedText)
                            Button("Add") {
                                let trimmed = topicsLovedText.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                if !topicsLoved.contains(trimmed) { topicsLoved.append(trimmed) }
                                topicsLovedText = ""
                            }
                            .buttonStyle(.bordered)
                        }

                        if !topicsLoved.isEmpty {
                            FlowWrap {
                                ForEach(topicsLoved, id: \.self) { topic in
                                    Chip(title: topic, isSelected: true) {
                                        topicsLoved.removeAll(where: { $0 == topic })
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 6)

                    Button {
                        voiceAssetNote = "Voice asset imported (placeholder)."
                    } label: {
                        Label("Upload their voice recording", systemImage: "waveform")
                    }
                }

                Section {
                    Button {
                        saveAndContinue()
                    } label: {
                        Text("Continue")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                    .accessibilityIdentifier(GBAccessibilityID.createProfileContinue)
                    .disabled(fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("Memory profile")
            .navigationBarTitleDisplayMode(.inline)
        }
        .task(id: profileItem) {
            guard let profileItem else { return }
            if let data = try? await profileItem.loadTransferable(type: Data.self) {
                await MainActor.run { profileImageData = data }
            }
        }
    }

    private func saveAndContinue() {
        let profile = GBMemoryProfile(
            fullName: fullName.trimmingCharacters(in: .whitespacesAndNewlines),
            dateOfBirth: hasDob ? dob : nil,
            dateOfPassing: hasDop ? dop : nil,
            relationship: relationship,
            profilePhotoData: profileImageData,
            personalityTraits: Array(selectedTraits),
            alwaysSaid: alwaysSaid.trimmingCharacters(in: .whitespacesAndNewlines),
            loveLanguage: loveLanguage,
            topicsLoved: topicsLoved,
            voiceAssetNote: voiceAssetNote.isEmpty ? nil : voiceAssetNote
        )
        modelContext.insert(profile)
        try? modelContext.save()
        appState.userDisplayName = profile.fullName
        appState.completeMemoryProfile()
    }
}

private struct FlowWrap<Content: View>: View {
    var content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { content }
            VStack(alignment: .leading, spacing: 10) { content }
        }
    }
}

#Preview {
    CreateMemoryProfileView()
        .environmentObject(AppState())
        .modelContainer(for: [
            GBUser.self,
            GBMemoryProfile.self,
            GBMemoryItem.self,
            GBJournalEntry.self,
            GBCollaborator.self
        ], inMemory: true)
}
