import SwiftData
import SwiftUI

struct GriefJournalView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Query(sort: \GBJournalEntry.date, order: .reverse) private var entries: [GBJournalEntry]

    @State private var entryText: String = ""
    @State private var mood: Int = 2
    @FocusState private var isEditorFocused: Bool

    private var todayPrompt: String {
        "What’s something they taught you?"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                MoodCalendarStrip(entries: entries)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Today’s prompt")
                        .font(.headline)
                    Text("“\(todayPrompt)”")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Write")
                        .font(.headline)
                    TextEditor(text: $entryText)
                        .focused($isEditorFocused)
                        .frame(minHeight: 140)
                        .padding(10)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 1))
                        .accessibilityIdentifier(GBAccessibilityID.journalEditor)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Mood")
                        .font(.headline)
                    MoodPicker(selected: $mood)
                }

                Button {
                    save()
                } label: {
                    Text("Save entry")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(GBTheme.primary)
                .accessibilityIdentifier(GBAccessibilityID.journalSave)
                .disabled(entryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if !entries.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Past entries")
                            .font(.headline)

                        ForEach(entries.prefix(10)) { e in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(e.date.formatted(date: .abbreviated, time: .omitted))
                                        .font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(MoodPicker.face(for: e.mood))
                                        .font(.subheadline)
                                }
                                Text(e.body)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(3)
                            }
                            .padding(12)
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 1))
                        }
                    }
                    .padding(.top, 6)

                    WeeklySummaryCard(entries: entries)
                        .padding(.top, 6)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .navigationTitle("Grief Journal")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            syncJournalFromSupabase()
        }
    }

    private func save() {
        isEditorFocused = false
        let trimmed = entryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        let id = UUID()
        let now = Date()
        
        // 1. Save locally in SwiftData
        let entry = GBJournalEntry(id: id, date: now, prompt: todayPrompt, body: trimmed, mood: mood)
        modelContext.insert(entry)
        try? modelContext.save()
        
        // 2. Upload to Supabase Database
        if let token = appState.token, let userId = appState.userId {
            let supabaseEntry = GBAPIClient.SupabaseJournalEntry(
                id: id.uuidString,
                userId: userId,
                date: now.formatted(date: .numeric, time: .omitted),
                mood: String(mood),
                preview: todayPrompt,
                text: trimmed,
                timestamp: Int64(now.timeIntervalSince1970)
            )
            Task {
                do {
                    try await GBAPIClient.shared.insertJournalEntry(token: token, entry: supabaseEntry)
                } catch {
                    print("Failed to sync journal entry to Supabase: \(error.localizedDescription)")
                }
            }
        }
        
        entryText = ""
        mood = 2
    }
    
    private func syncJournalFromSupabase() {
        guard let token = appState.token, let userId = appState.userId else { return }
        
        Task {
            do {
                let remoteEntries = try await GBAPIClient.shared.fetchJournalEntries(token: token, userId: userId)
                
                await MainActor.run {
                    for remote in remoteEntries {
                        guard let remoteIdString = remote.id,
                              let remoteId = UUID(uuidString: remoteIdString) else { continue }
                        
                        // Check if entry already exists locally
                        let fetchDescriptor = FetchDescriptor<GBJournalEntry>()
                        if let localEntries = try? modelContext.fetch(fetchDescriptor) {
                            if !localEntries.contains(where: { $0.id == remoteId }) {
                                let timestamp = remote.timestamp ?? Int64(Date().timeIntervalSince1970)
                                let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
                                let prompt = remote.preview ?? todayPrompt
                                let body = remote.text ?? ""
                                let moodVal = Int(remote.mood ?? "2") ?? 2
                                
                                let newEntry = GBJournalEntry(
                                    id: remoteId,
                                    date: date,
                                    prompt: prompt,
                                    body: body,
                                    mood: moodVal
                                )
                                modelContext.insert(newEntry)
                            }
                        }
                    }
                    try? modelContext.save()
                }
            } catch {
                print("Journal synchronization error: \(error.localizedDescription)")
            }
        }
    }
}

private struct MoodCalendarStrip: View {
    let entries: [GBJournalEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("This week")
                .font(.headline)

            HStack(spacing: 10) {
                ForEach(0..<7, id: \.self) { offset in
                    let day = Calendar.current.date(byAdding: .day, value: -offset, to: Date()) ?? Date()
                    let dotMood = entries.first(where: { Calendar.current.isDate($0.date, inSameDayAs: day) })?.mood
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Circle()
                            .fill(color(for: dotMood))
                            .frame(width: 8, height: 8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(12)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 1))
        }
    }

    private func color(for mood: Int?) -> Color {
        guard let mood else { return Color(.quaternaryLabel) }
        switch mood {
        case 0: return .indigo.opacity(0.7)
        case 1: return .blue.opacity(0.7)
        case 2: return .gray.opacity(0.7)
        case 3: return .orange.opacity(0.8)
        default: return .green.opacity(0.75)
        }
    }
}

private struct MoodPicker: View {
    @Binding var selected: Int

    static func face(for mood: Int) -> String {
        switch mood {
        case 0: return "😢"
        case 1: return "🙁"
        case 2: return "😐"
        case 3: return "🙂"
        default: return "😄"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ForEach(0..<5, id: \.self) { i in
                Button {
                    selected = i
                } label: {
                    Text(Self.face(for: i))
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .background(selected == i ? GBTheme.primary.opacity(0.15) : Color(.secondarySystemBackground), in: Circle())
                        .overlay(Circle().strokeBorder(selected == i ? GBTheme.primary.opacity(0.35) : .white.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct WeeklySummaryCard: View {
    let entries: [GBJournalEntry]

    var body: some View {
        let avgMood = entries.prefix(7).map(\.mood).reduce(0, +) / max(1, min(entries.count, 7))

        VStack(alignment: .leading, spacing: 10) {
            Text("Your grief journey")
                .font(.headline)

            Text("This week’s average mood: \(MoodPicker.face(for: avgMood))")
                .font(.callout)
                .foregroundStyle(.secondary)

            Text("You’ve shown up for yourself \(min(entries.count, 7)) day(s) recently. Small steps count.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 1))
    }
}

#Preview {
    NavigationStack { GriefJournalView() }
        .environmentObject(AppState())
        .modelContainer(for: [GBJournalEntry.self], inMemory: true)
}
