import SwiftData
import SwiftUI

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

    var body: some View {
        Form {
            Section("Upload type") {
                Picker("Type", selection: $type) {
                    ForEach(GBMemoryType.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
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

            if type == .story {
                Section("Story") {
                    TextEditor(text: $storyBody)
                        .frame(minHeight: 120)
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
    }

    private func save() {
        let trimmedShared = sharedBy.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedShared.isEmpty else { return }

        let trimmedCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedStory = storyBody.trimmingCharacters(in: .whitespacesAndNewlines)
        let note: String? = type == .story && !trimmedStory.isEmpty ? trimmedStory : nil

        let item = GBMemoryItem(
            type: type,
            caption: trimmedCaption,
            sharedBy: trimmedShared,
            memoryDate: memoryDate,
            emotion: emotion,
            thumbnailData: nil,
            contentNote: note
        )
        modelContext.insert(item)
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    NavigationStack { AddMemoryView() }
        .environmentObject(AppState())
        .modelContainer(for: [GBMemoryItem.self], inMemory: true)
}
