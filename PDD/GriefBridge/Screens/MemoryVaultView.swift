import SwiftData
import SwiftUI
import AVKit
import Combine

struct MemoryVaultView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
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
                            .buttonStyle(PremiumScaleButtonStyle())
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
        .task {
            syncMemoriesFromSupabase()
        }
    }
    
    private func syncMemoriesFromSupabase() {
        guard let token = appState.token, let userId = appState.userId else { return }
        
        Task {
            do {
                let remoteMemories = try await GBAPIClient.shared.fetchMemories(token: token, userId: userId)
                
                await MainActor.run {
                    for remote in remoteMemories {
                        guard let remoteIdString = remote.id,
                              let remoteId = UUID(uuidString: remoteIdString) else { continue }
                        
                        let typeVal = GBMemoryType(rawValue: remote.type ?? "") ?? .photo
                        let emotionVal = GBEmotionTag(rawValue: remote.emotion ?? "") ?? .peaceful
                        let timestamp = remote.timestamp ?? Int64(Date().timeIntervalSince1970)
                        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
                        let caption = remote.title ?? ""
                        let content = remote.content ?? ""
                        
                        let fetchDescriptor = FetchDescriptor<GBMemoryItem>()
                        if let localItems = try? modelContext.fetch(fetchDescriptor) {
                            if let existing = localItems.first(where: { $0.id == remoteId }) {
                                // If existing memory has no thumbnail but content contains a URL, download it!
                                if existing.thumbnailData == nil {
                                    let downloadUrlString = existing.contentNote ?? (existing.sharedBy.starts(with: "http") ? existing.sharedBy : "")
                                    if !downloadUrlString.isEmpty, downloadUrlString.starts(with: "http"), let mediaURL = URL(string: downloadUrlString) {
                                        existing.contentNote = downloadUrlString
                                        if existing.sharedBy.starts(with: "http") {
                                            existing.sharedBy = "Family"
                                        }
                                        triggerBackgroundDownload(for: existing.id, from: mediaURL)
                                    }
                                }
                            } else {
                                // New memory from remote
                                let downloadUrl = content.starts(with: "http") ? content : nil
                                
                                let newMemory = GBMemoryItem(
                                    id: remoteId,
                                    createdAt: Date(),
                                    type: typeVal,
                                    caption: caption,
                                    sharedBy: downloadUrl != nil ? "Family" : "Friend",
                                    memoryDate: date,
                                    emotion: emotionVal,
                                    thumbnailData: nil,
                                    contentNote: downloadUrl ?? (typeVal == .story ? content : nil)
                                )
                                modelContext.insert(newMemory)
                                try? modelContext.save()
                                
                                if let downloadUrl, let mediaURL = URL(string: downloadUrl) {
                                    triggerBackgroundDownload(for: newMemory.id, from: mediaURL)
                                }
                            }
                        }
                    }
                    try? modelContext.save()
                }
            } catch {
                print("Memories synchronization error: \(error.localizedDescription)")
            }
        }
    }
    
    private func triggerBackgroundDownload(for memoryId: UUID, from url: URL) {
        Task.detached(priority: .background) {
            do {
                var attempts = 0
                let retries = 3
                let delay: TimeInterval = 1.0
                var downloadedData: Data? = nil
                
                while true {
                    attempts += 1
                    do {
                        let (data, _) = try await URLSession.shared.data(from: url)
                        downloadedData = data
                        break
                    } catch {
                        let nsError = error as NSError
                        let isTransient = nsError.domain == NSURLErrorDomain &&
                            [-1001, -1003, -1004, -1005, -1009].contains(nsError.code)
                        if isTransient && attempts < retries {
                            print("⚠️ MemoryVaultView: Transient media download error (\(nsError.code)) on attempt \(attempts)/\(retries). Retrying in \(delay * Double(attempts)) seconds...")
                            try await Task.sleep(for: .seconds(delay * Double(attempts)))
                            continue
                        }
                        throw error
                    }
                }
                
                guard let finalData = downloadedData else { return }
                
                await MainActor.run {
                    let fetchDesc = FetchDescriptor<GBMemoryItem>()
                    if let allItems = try? modelContext.fetch(fetchDesc),
                       let itemToUpdate = allItems.first(where: { $0.id == memoryId }) {
                        itemToUpdate.thumbnailData = finalData
                        try? modelContext.save()
                        print("Successfully downloaded and cached media for memory \(memoryId)")
                    }
                }
            } catch {
                print("Failed to download remote media: \(error.localizedDescription)")
            }
        }
    }
}

struct PremiumScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7, blendDuration: 0), value: configuration.isPressed)
    }
}

struct VideoThumbnailView: View {
    let data: Data
    @State private var thumbnail: UIImage? = nil
    
    var body: some View {
        ZStack {
            if let thumbnail = thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemBackground))
                    .frame(height: 110)
                ProgressView()
                    .scaleEffect(0.8)
            }
            
            Color.black.opacity(0.18)
            Image(systemName: "play.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(.white)
                .shadow(radius: 4)
        }
        .frame(height: 110)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .task {
            if let image = await generateThumbnail() {
                self.thumbnail = image
            }
        }
    }
    
    private func generateThumbnail() async -> UIImage? {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("GB-TempThumb-\(UUID().uuidString).mov")
        do {
            try data.write(to: tempURL)
            let asset = AVURLAsset(url: tempURL)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            let time = CMTime(seconds: 0.5, preferredTimescale: 60)
            
            return try await withCheckedThrowingContinuation { continuation in
                generator.generateCGImagesAsynchronously(forTimes: [NSValue(time: time)]) { requestedTime, cgImage, actualTime, result, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                        return
                    }
                    if let cgImage = cgImage {
                        let uiImage = UIImage(cgImage: cgImage)
                        continuation.resume(returning: uiImage)
                    } else {
                        continuation.resume(throwing: NSError(domain: "Thumbnail", code: -1))
                    }
                }
            }
        } catch {
            print("Failed to generate video preview: \(error.localizedDescription)")
            return nil
        }
    }
}

private struct MemoryCard: View {
    let item: GBMemoryItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                if let data = item.thumbnailData, let uiImage = UIImage(data: data), item.type == .photo {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 110)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else if let data = item.thumbnailData, item.type == .video {
                    VideoThumbnailView(data: data)
                } else if item.type == .voice {
                    // Audio voice memo item
                    ZStack {
                        LinearGradient(
                            colors: [GBTheme.primary.opacity(0.06), GBTheme.accentPink.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(height: 110)
                        
                        VStack(spacing: 8) {
                            Image(systemName: "waveform")
                                .font(.system(size: 24, weight: .semibold))
                                .foregroundStyle(GBTheme.primary)
                            
                            // A mini simulated waveform bar graph
                            HStack(spacing: 3) {
                                ForEach(0..<8, id: \.self) { i in
                                    let heights: [CGFloat] = [12, 24, 16, 32, 20, 28, 14, 18]
                                    Capsule()
                                        .fill(GBTheme.primary.opacity(0.75))
                                        .frame(width: 3, height: heights[i % heights.count])
                                }
                            }
                        }
                    }
                    .frame(height: 110)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(GBTheme.primary.opacity(0.12), lineWidth: 1)
                    )
                } else if item.type == .story {
                    if let note = item.contentNote, !note.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Image(systemName: "text.quote")
                                .font(.system(size: 14))
                                .foregroundStyle(GBTheme.primary)
                                .opacity(0.8)
                            
                            Text(note)
                                .font(.system(size: 10, weight: .regular, design: .serif))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(4)
                                .lineSpacing(2)
                            
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .frame(height: 110)
                        .background(
                            LinearGradient(
                                colors: [Color(hex: 0xFCF8F2), Color(hex: 0xFDFBF7)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color(hex: 0xEAE1D4), lineWidth: 1)
                        )
                    } else {
                        Image(systemName: "text.quote")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(GBTheme.primary)
                    }
                } else {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                        .frame(height: 110)
                        .overlay(
                            Image(systemName: symbol)
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(GBTheme.primary)
                        )
                }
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

    @State private var audioPlayer: AVAudioPlayer? = nil
    @State private var isPlayingAudio = false
    @State private var audioTimer: Timer? = nil
    @State private var audioProgress: Double = 0.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header Details
                HStack {
                    Label(item.type.rawValue, systemImage: symbol)
                        .font(.headline)
                        .foregroundStyle(GBTheme.primary)
                    Spacer()
                    Text(item.memoryDate.formatted(date: .abbreviated, time: .omitted))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)

                Text(item.caption.isEmpty ? "Memory Attachment" : item.caption)
                    .font(.title2.weight(.bold))
                
                HStack(spacing: 12) {
                    Text("Shared by: \(item.sharedBy)")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.thinMaterial, in: Capsule())
                    
                    Text("Emotion: \(item.emotion.rawValue)")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(GBTheme.primary.opacity(0.1), in: Capsule())
                }

                Divider()

                // Content Preview Area
                if item.type == .photo {
                    if let data = item.thumbnailData, let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .shadow(radius: 4)
                    } else {
                        ContentUnavailableView("No Photo Data", systemImage: "photo")
                    }
                } else if item.type == .voice {
                    // Audio Preview Player
                    if let data = item.thumbnailData {
                        VStack(spacing: 12) {
                            Text("Audio Recording")
                                .font(.subheadline.weight(.semibold))
                            
                            HStack(spacing: 16) {
                                Button {
                                    toggleAudio(data: data)
                                } label: {
                                    Image(systemName: isPlayingAudio ? "pause.circle.fill" : "play.circle.fill")
                                        .font(.system(size: 48))
                                        .foregroundStyle(GBTheme.primary)
                                }
                                .buttonStyle(.plain)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    ProgressView(value: audioProgress, total: 1.0)
                                        .tint(GBTheme.primary)
                                    
                                    HStack {
                                        Text(isPlayingAudio ? "Playing" : "Paused")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        if let player = audioPlayer {
                                            Text(String(format: "%.1fs / %.1fs", player.currentTime, player.duration))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                            .padding(14)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                        }
                        .padding(.vertical, 8)
                    } else {
                        ContentUnavailableView("No Voice Recording Data", systemImage: "waveform")
                    }
                } else if item.type == .video {
                    // Video Player
                    if let data = item.thumbnailData {
                        VStack(spacing: 12) {
                            Button {
                                playVideo(data: data)
                            } label: {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(Color(.secondarySystemBackground))
                                        .frame(height: 180)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16)
                                                .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                                        )
                                    
                                    VStack(spacing: 10) {
                                        Image(systemName: "play.fill")
                                            .font(.system(size: 32))
                                            .frame(width: 60, height: 60)
                                            .background(GBTheme.primary, in: Circle())
                                            .foregroundStyle(.white)
                                            .shadow(radius: 6)
                                        
                                        Text("Play Attached Video")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 8)
                    } else {
                        ContentUnavailableView("No Video Data Available", systemImage: "video")
                    }
                } else if item.type == .story {
                    // Story Book card
                    if let note = item.contentNote, !note.isEmpty {
                        Text(note)
                            .font(.system(.body, design: .serif))
                            .lineSpacing(6)
                            .padding(18)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: 0xFCF8F2), Color(hex: 0xFDFBF7)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .shadow(color: .black.opacity(0.04), radius: 6)
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color(hex: 0xEAE1D4), lineWidth: 1))
                            .padding(.vertical, 8)
                    }
                }

                Spacer(minLength: 20)

                Button(role: .destructive) {
                    deleteMemory()
                } label: {
                    Label("Delete memory from sanctuary", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(18)
        }
        .navigationTitle("Memory View")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            audioPlayer?.stop()
            audioTimer?.invalidate()
        }
    }

    private var symbol: String {
        switch item.type {
        case .photo: return "photo"
        case .voice: return "waveform"
        case .video: return "video"
        case .story: return "text.quote"
        }
    }

    private func toggleAudio(data: Data) {
        if isPlayingAudio {
            audioPlayer?.pause()
            isPlayingAudio = false
            audioTimer?.invalidate()
        } else {
            do {
                if audioPlayer == nil {
                    try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
                    try AVAudioSession.sharedInstance().setActive(true)
                    audioPlayer = try AVAudioPlayer(data: data)
                }
                
                audioPlayer?.play()
                isPlayingAudio = true
                
                audioTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                    guard let player = audioPlayer else { return }
                    if player.duration > 0 {
                        audioProgress = player.currentTime / player.duration
                    }
                    if !player.isPlaying {
                        isPlayingAudio = false
                        audioProgress = 0.0
                        audioTimer?.invalidate()
                    }
                }
            } catch {
                print("Failed to play local audio: \(error.localizedDescription)")
            }
        }
    }

    private func playVideo(data: Data) {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("GB-VaultVideo-\(UUID().uuidString).mov")
        
        do {
            try data.write(to: tempURL)
            let player = AVPlayer(url: tempURL)
            let playerViewController = AVPlayerViewController()
            playerViewController.player = player
            
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let rootViewController = windowScene.windows.first?.rootViewController {
                rootViewController.present(playerViewController, animated: true) {
                    player.play()
                }
            }
        } catch {
            print("Failed to write/play vault video: \(error.localizedDescription)")
        }
    }

    private func deleteMemory() {
        audioPlayer?.stop()
        audioTimer?.invalidate()
        modelContext.delete(item)
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    NavigationStack {
        MemoryVaultView(onAddMemory: {})
    }
    .environmentObject(AppState())
    .modelContainer(for: [GBMemoryItem.self], inMemory: true)
}

