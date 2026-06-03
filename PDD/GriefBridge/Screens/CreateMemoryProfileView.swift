import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct CreateMemoryProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState

    @State private var fullName = ""
    @State private var dob = Date()
    @State private var hasDob = false
    @State private var dop = Date()
    @State private var hasDop = false
    @State private var relationship: GBRelationship = .parent
    @State private var genderSelection = "Male"

    @State private var selectedTraits = Set<GBPersonalityTrait>()
    @State private var alwaysSaid = ""
    @State private var loveLanguage: GBLoveLanguage = .words
    @State private var topicsLovedText = ""
    @State private var topicsLoved: [String] = []

    @State private var profileItem: PhotosPickerItem?
    @State private var profileImageData: Data?

    // Voice Cloning States
    @State private var isImportingVoice = false
    @State private var voiceFileData: Data? = nil
    @State private var voiceFileName = ""
    @State private var voiceFileMimeType = "audio/m4a"
    
    // Sync States
    @State private var isLoading = false
    @State private var loadingText = ""
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            ZStack {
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

                        Picker("Gender", selection: $genderSelection) {
                            Text("Male").tag("Male")
                            Text("Female").tag("Female")
                            Text("Other").tag("Other")
                        }
                    }

                    Section("Personality & Traits") {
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
                    }
                    
                    Section("Voice Cloning") {
                        Button {
                            isImportingVoice = true
                        } label: {
                            HStack {
                                Label(voiceFileName.isEmpty ? "Upload their voice recording (.m4a, .mp3)" : "Voice file: \(voiceFileName)",
                                      systemImage: "waveform")
                                Spacer()
                                if voiceFileData != nil {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                }
                            }
                        }
                        
                        if voiceFileData != nil {
                            Button(role: .destructive) {
                                voiceFileData = nil
                                voiceFileName = ""
                            } label: {
                                Text("Remove voice file")
                            }
                        }
                    }

                    if !errorMessage.isEmpty {
                        Section {
                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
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
                        .tint(GBTheme.primary)
                        .accessibilityIdentifier(GBAccessibilityID.createProfileContinue)
                        .disabled(fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                    }
                }
                .navigationTitle("Memory profile")
                .navigationBarTitleDisplayMode(.inline)
                .disabled(isLoading)
                
                // Loading Overlay
                if isLoading {
                    ZStack {
                        Color.black.opacity(0.35)
                            .ignoresSafeArea()
                        
                        VStack(spacing: 20) {
                            ProgressView()
                                .scaleEffect(1.2)
                                .tint(.white)
                            
                            Text(loadingText)
                                .font(.headline)
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                        .padding(28)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                        .padding(40)
                    }
                    .transition(.opacity)
                }
            }
        }
        .fileImporter(
            isPresented: $isImportingVoice,
            allowedContentTypes: [UTType.audio, UTType.mp3, UTType.mpeg4Audio],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                
                // Start accessing secure resource
                guard url.startAccessingSecurityScopedResource() else {
                    errorMessage = "Failed to access the audio file permissions."
                    return
                }
                
                defer { url.stopAccessingSecurityScopedResource() }
                
                do {
                    let data = try Data(contentsOf: url)
                    voiceFileData = data
                    voiceFileName = url.lastPathComponent
                    
                    if url.pathExtension.lowercased() == "mp3" {
                        voiceFileMimeType = "audio/mpeg"
                    } else {
                        voiceFileMimeType = "audio/m4a"
                    }
                    errorMessage = ""
                } catch {
                    errorMessage = "Failed to load audio: \(error.localizedDescription)"
                }
            case .failure(let error):
                errorMessage = "Failed to import voice: \(error.localizedDescription)"
            }
        }
        .task(id: profileItem) {
            guard let profileItem else { return }
            if let data = try? await profileItem.loadTransferable(type: Data.self) {
                await MainActor.run { profileImageData = data }
            }
        }
        .onChange(of: relationship) { oldVal, newVal in
            let relationLower = newVal.rawValue.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            if ["father", "dad", "grandfather", "grandpa", "brother", "husband", "uncle", "son"].contains(relationLower) {
                genderSelection = "Male"
            } else if ["mother", "mom", "grandmother", "grandma", "sister", "wife", "aunt", "daughter"].contains(relationLower) {
                genderSelection = "Female"
            }
        }
    }

    private func saveAndContinue() {
        let name = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        
        isLoading = true
        errorMessage = ""
        
        Task {
            var voiceId: String? = nil
            
            // 1. If voice file exists, perform Voice Cloning
            if let voiceData = voiceFileData {
                await MainActor.run { loadingText = "Cloning voice on Bridge Engine...\n(Takes about 10-15 seconds)" }
                do {
                    let cloneId = try await GBAPIClient.shared.createElevenLabsVoice(
                        name: name,
                        fileData: voiceData,
                        mimeType: voiceFileMimeType
                    )
                    voiceId = cloneId
                } catch {
                    print("Voice cloning failed, using gender-based default: \(error.localizedDescription)")
                    // Graceful fallback is handled on playback inside PersonalityChatView/VoiceInteractionView.
                }
            }
            
            // 2. Sync to Supabase Database
            await MainActor.run { loadingText = "Saving memory profile to cloud..." }
            
            let traitsStrings = Array(selectedTraits).map(\.rawValue)
            let supabaseProfile = GBAPIClient.SupabaseProfile(
                userId: appState.userId ?? "",
                name: name,
                relationship: relationship.rawValue,
                avatar: nil, // Add storage upload if needed, keeping it null for now
                traits: traitsStrings,
                phrases: [alwaysSaid.trimmingCharacters(in: .whitespacesAndNewlines)],
                voiceId: voiceId,
                voiceModelUrl: genderSelection
            )
            
            if let token = appState.token {
                do {
                    try await GBAPIClient.shared.upsertProfile(token: token, profile: supabaseProfile)
                } catch {
                    print("Supabase profile sync error: \(error.localizedDescription)")
                }
            }
            
            // 3. Save locally in SwiftData
            await MainActor.run {
                let localProfile = GBMemoryProfile(
                    fullName: name,
                    dateOfBirth: hasDob ? dob : nil,
                    dateOfPassing: hasDop ? dop : nil,
                    relationship: relationship,
                    gender: genderSelection,
                    profilePhotoData: profileImageData,
                    personalityTraits: Array(selectedTraits),
                    alwaysSaid: alwaysSaid.trimmingCharacters(in: .whitespacesAndNewlines),
                    loveLanguage: loveLanguage,
                    topicsLoved: topicsLoved,
                    voiceAssetNote: voiceId != nil ? "Bridge Voice ID: \(voiceId!)" : nil
                )
                
                modelContext.insert(localProfile)
                try? modelContext.save()
                
                appState.userDisplayName = localProfile.fullName
                isLoading = false
                appState.completeMemoryProfile()
            }
        }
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
