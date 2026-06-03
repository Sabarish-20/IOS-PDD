import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct AddMemoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState

    @State private var type: GBMemoryType = .photo
    @State private var caption = ""
    @State private var sharedBy = ""
    @State private var memoryDate = Date()
    @State private var emotion: GBEmotionTag = .peaceful
    @State private var storyBody = ""

    // Attachment States
    @State private var photoItem: PhotosPickerItem?
    @State private var attachedData: Data? = nil
    @State private var attachedFileName = ""
    @State private var isImportingFile = false

    var body: some View {
        Form {
            Section("Upload type") {
                Picker("Type", selection: $type) {
                    ForEach(GBMemoryType.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .onChange(of: type) { _, _ in
                    // Reset attachment state when changing types
                    photoItem = nil
                    attachedData = nil
                    attachedFileName = ""
                }
            }

            if type == .photo {
                Section("Photo Attachment") {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label(attachedFileName.isEmpty ? "Select photo from Library" : "Change photo: \(attachedFileName)", systemImage: "photo")
                    }
                    
                    if let attachedData, let uiImage = UIImage(data: attachedData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }
            } else if type == .voice || type == .video {
                Section("Media File Attachment") {
                    Button {
                        isImportingFile = true
                    } label: {
                        HStack {
                            Label(attachedFileName.isEmpty ? "Select file from Files" : "Attached: \(attachedFileName)", systemImage: "doc.badge.plus")
                            Spacer()
                            if attachedData != nil {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    
                    if attachedData != nil {
                        Button(role: .destructive) {
                            attachedData = nil
                            attachedFileName = ""
                        } label: {
                            Text("Remove attachment")
                        }
                    }
                }
            } else if type == .story {
                Section("Story text") {
                    TextEditor(text: $storyBody)
                        .frame(minHeight: 120)
                }
            }

            Section("Details") {
                TextField("Caption / description", text: $caption, axis: .vertical)
                    .lineLimit(2...6)
                TextField("Who shared this memory?", text: $sharedBy)
                    .textInputAutocapitalization(.words)
                DatePicker("Date of memory", selection: $memoryDate, displayedComponents: .date)
                Picker("Emotion tag", selection: $emotion) {
                    ForEach(GBEmotionTag.allCases, id: \.self) { e in
                        Text(e.rawValue).tag(e)
                    }
                }
            }

            Section {
                Button {
                    save()
                } label: {
                    Text("Save")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(GBTheme.primary)
                .disabled(sharedBy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .navigationTitle("Add Memory")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Cancel") { dismiss() }
            }
        }
        .onAppear {
            if sharedBy.isEmpty {
                sharedBy = appState.userDisplayName
            }
        }
        .task(id: photoItem) {
            guard let photoItem else { return }
            do {
                if let data = try await photoItem.loadTransferable(type: Data.self) {
                    if let uiImage = UIImage(data: data), let jpegData = uiImage.jpegData(compressionQuality: 0.8) {
                        await MainActor.run {
                            attachedData = jpegData
                            attachedFileName = "Selected Photo"
                        }
                    } else {
                        await MainActor.run {
                            attachedData = data
                            attachedFileName = "Selected Photo"
                        }
                    }
                }
            } catch {
                print("Failed to load photo asset: \(error.localizedDescription)")
            }
        }
        .fileImporter(
            isPresented: $isImportingFile,
            allowedContentTypes: type == .voice ? [UTType.audio, UTType.mp3, UTType.mpeg4Audio] : [UTType.video, UTType.quickTimeMovie, UTType.mpeg4Movie],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                do {
                    attachedData = try Data(contentsOf: url)
                    attachedFileName = url.lastPathComponent
                } catch {
                    print("Failed to load attached file: \(error.localizedDescription)")
                }
            case .failure(let error):
                print("File selection failed: \(error.localizedDescription)")
            }
        }
    }

    private func save() {
        let trimmedShared = sharedBy.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedShared.isEmpty else { return }

        let trimmedCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedStory = storyBody.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Match contentNote for stories, otherwise use story body or file meta info
        let note: String?
        if type == .story {
            note = trimmedStory.isEmpty ? nil : trimmedStory
        } else {
            note = attachedFileName.isEmpty ? nil : "Attached: \(attachedFileName)"
        }

        let id = UUID()
        
        // 1. Save locally in SwiftData
        let item = GBMemoryItem(
            id: id,
            createdAt: Date(),
            type: type,
            caption: trimmedCaption,
            sharedBy: trimmedShared,
            memoryDate: memoryDate,
            emotion: emotion,
            thumbnailData: attachedData, // Holds photo bytes, audio bytes, or video bytes locally!
            contentNote: note
        )
        modelContext.insert(item)
        try? modelContext.save()
        
        // 2. Upload to Supabase Database
        if let token = appState.token, let userId = appState.userId {
            let supabaseMemory = GBAPIClient.SupabaseMemoryItem(
                id: id.uuidString,
                userId: userId,
                type: type.rawValue,
                title: trimmedCaption,
                content: note ?? trimmedShared,
                emotion: emotion.rawValue,
                date: memoryDate.formatted(date: .numeric, time: .omitted),
                timestamp: Int64(memoryDate.timeIntervalSince1970)
            )
            Task {
                do {
                    try await GBAPIClient.shared.insertMemory(token: token, memory: supabaseMemory)
                } catch {
                    print("Failed to sync memory item to Supabase: \(error.localizedDescription)")
                }
            }
        }
        
        dismiss()
    }
}

#Preview {
    NavigationStack { AddMemoryView() }
        .environmentObject(AppState())
        .modelContainer(for: [GBMemoryItem.self], inMemory: true)
}
