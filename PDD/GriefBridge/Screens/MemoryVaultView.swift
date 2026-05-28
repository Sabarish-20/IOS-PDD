import SwiftData
import SwiftUI

struct MemoryVaultView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GBMemoryItem.memoryDate, order: .reverse) private var items: [GBMemoryItem]

    @State private var filter: Filter = .all
    var onAddMemory: () -> Void

    enum Filter: String, CaseIterable, Hashable {
        case all = "All"
        case photos = "Photos"
        case voice = "Voice"
        case videos = "Videos"
        case stories = "Stories"
    }

    private var filtered: [GBMemoryItem] {
        switch filter {
        case .all:
            return items
        case .photos:
            return items.filter { $0.type == .photo }
        case .voice:
            return items.filter { $0.type == .voice }
        case .videos:
            return items.filter { $0.type == .video }
        case .stories:
            return items.filter { $0.type == .story }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Picker("Filter", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { f in
                        Text(f.rawValue).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.top, 6)

                if filtered.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "tray")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(.secondary)

                        Text("No memories yet")
                            .font(.headline)

                        Text("Add photos, voice notes, videos, or stories to build a shared vault.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)

                        Button("Add a memory") { onAddMemory() }
                            .buttonStyle(.borderedProminent)
                            .tint(GBTheme.primary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 36)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(filtered) { item in
                            NavigationLink {
                                MemoryDetailView(item: item)
                            } label: {
                                MemoryCard(item: item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 80)
        }
        .navigationTitle("Memory Vault")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottomTrailing) {
            Button {
                onAddMemory()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 56, height: 56)
                    .background(GBTheme.primary, in: Circle())
                    .foregroundStyle(.white)
                    .shadow(color: GBTheme.primary.opacity(0.35), radius: 18, y: 10)
            }
            .padding(.trailing, 18)
            .padding(.bottom, 18)
            .accessibilityLabel("Add memory")
        }
    }
}

private struct MemoryCard: View {
    let item: GBMemoryItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
                    .frame(height: 110)

                Image(systemName: symbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(GBTheme.primary)
            }

            Text(item.caption.isEmpty ? item.type.rawValue : item.caption)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)

            Text(item.memoryDate.formatted(date: .abbreviated, time: .omitted))
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Shared by \(item.sharedBy)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 1)
        )
    }

    private var symbol: String {
        switch item.type {
        case .photo: return "photo"
        case .voice: return "waveform"
        case .video: return "video"
        case .story: return "text.quote"
        }
    }
}

private struct MemoryDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let item: GBMemoryItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label(item.type.rawValue, systemImage: symbol)
                        .font(.headline)
                    Spacer()
                    Text(item.memoryDate.formatted(date: .abbreviated, time: .omitted))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(item.caption.isEmpty ? "Memory" : item.caption)
                    .font(.title2.weight(.semibold))

                LabeledContent("Shared by", value: item.sharedBy)
                LabeledContent("Emotion", value: item.emotion.rawValue)

                if let note = item.contentNote, !note.isEmpty {
                    Text(note)
                        .font(.body)
                } else if item.type == .story {
                    Text("A written story saved to your vault. Media upload will connect when cloud storage is enabled.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                } else {
                    Text("This \(item.type.rawValue.lowercased()) is saved in your vault on this device.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                Button(role: .destructive) {
                    deleteMemory()
                } label: {
                    Label("Delete memory", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(18)
        }
        .navigationTitle("Memory")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var symbol: String {
        switch item.type {
        case .photo: return "photo"
        case .voice: return "waveform"
        case .video: return "video"
        case .story: return "text.quote"
        }
    }

    private func deleteMemory() {
        modelContext.delete(item)
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    NavigationStack {
        MemoryVaultView(onAddMemory: {})
    }
    .modelContainer(for: [GBMemoryItem.self], inMemory: true)
}

