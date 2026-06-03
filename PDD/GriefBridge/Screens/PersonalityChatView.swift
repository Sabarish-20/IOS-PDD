import MessageUI
import SwiftData
import SwiftUI
import AVFoundation
import AVKit
import Combine
import PhotosUI
import UniformTypeIdentifiers

final class AudioPlaybackManager: NSObject, AVAudioPlayerDelegate, AVSpeechSynthesizerDelegate, ObservableObject {
    static let shared = AudioPlaybackManager()
    
    @Published var playingMessageId: UUID? = nil
    private var audioPlayer: AVAudioPlayer? = nil
    private let speechSynthesizer = AVSpeechSynthesizer()
    
    override private init() {
        super.init()
        speechSynthesizer.delegate = self
    }
    
    func playSpeech(messageId: UUID, text: String, voiceId: String) {
        playingMessageId = messageId
        
        Task {
            // Configure and activate AVAudioSession to ensure clean audio routing
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .default, options: [])
            try? session.setActive(true, options: .notifyOthersOnDeactivation)
            
            do {
                let localURL = try await GBAPIClient.shared.generateSpeech(text: text, voiceId: voiceId)
                try await MainActor.run {
                    audioPlayer = try AVAudioPlayer(contentsOf: localURL)
                    audioPlayer?.delegate = self
                    audioPlayer?.play()
                }
            } catch {
                print("Failed to play speech: \(error.localizedDescription). Falling back to iOS system speech synthesis...")
                try await MainActor.run {
                    speechSynthesizer.stopSpeaking(at: .immediate)
                    let utterance = AVSpeechUtterance(string: text)
                    let isMale = voiceId == "erXwobaYiN019PkySvjV"
                    let language = "en-US"
                    let voices = AVSpeechSynthesisVoice.speechVoices()
                    
                    let targetVoice = voices.first { voice in
                        voice.language.hasPrefix("en") && (isMale ? voice.gender == .male : voice.gender == .female)
                    } ?? AVSpeechSynthesisVoice(language: language)
                    
                    utterance.voice = targetVoice
                    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
                    speechSynthesizer.speak(utterance)
                }
            }
        }
    }
    
    func stop() {
        audioPlayer?.stop()
        speechSynthesizer.stopSpeaking(at: .immediate)
        playingMessageId = nil
    }
    
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        playingMessageId = nil
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        playingMessageId = nil
    }
    
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        playingMessageId = nil
    }
}

struct PersonalityChatView: View {
    let profile: GBMemoryProfile

    @EnvironmentObject private var tabRouter: MainTabRouter
    @Query(sort: \GBMemoryItem.memoryDate, order: .reverse) private var memories: [GBMemoryItem]
    @StateObject private var playbackManager = AudioPlaybackManager.shared
    
    // Media Attachment Picking States
    @State private var isShowingAttachmentMenu = false
    @State private var isShowingPhotoPicker = false
    @State private var isShowingFileImporter = false
    @State private var pickedMediaType: ChatMessage.MediaType? = nil
    @State private var pickedPhotoItem: PhotosPickerItem? = nil
    @State private var pickedMediaData: Data? = nil
    @State private var pickedMediaFileName = ""
    
    @State private var messages: [ChatMessage] = []
    @State private var input = ""
    @State private var isTyping = false
    @State private var isShowingMessagesComposer = false
    @State private var composerBody: String = ""
    @State private var isShowingShareError = false

    private var starters: [String] {
        [
            "Tell me a comforting memory.",
            "What would you say when I’m stressed?",
            "What did you always want for our family?",
            "I miss you. Can we talk?"
        ]
    }

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            if messages.isEmpty {
                                startersView
                                    .padding(.top, 6)
                            }

                            ForEach(messages) { msg in
                                bubble(for: msg)
                                    .id(msg.id)
                            }

                            if isTyping {
                                typingIndicator
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }
                    .onChange(of: messages.count) { _, _ in
                        if let last = messages.last {
                            withAnimation(.snappy) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                if let mediaData = pickedMediaData, let mediaType = pickedMediaType {
                    HStack(spacing: 12) {
                        if mediaType == .photo, let uiImage = UIImage(data: mediaData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 44, height: 44)
                                .cornerRadius(8)
                        } else {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(.tertiarySystemFill))
                                    .frame(width: 44, height: 44)
                                Image(systemName: mediaType == .video ? "video.fill" : "waveform")
                                    .font(.system(size: 18))
                                    .foregroundColor(GBTheme.primary)
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pickedMediaFileName)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Text(mediaType == .photo ? "Image Attachment" : mediaType == .video ? "Video Attachment" : "Audio Attachment")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        Button {
                            pickedMediaData = nil
                            pickedMediaType = nil
                            pickedMediaFileName = ""
                            pickedPhotoItem = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                                .font(.system(size: 20))
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                }

                Divider()

                inputBar
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial)

                Text("Responses are inspired by \(profile.fullName)’s memory")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
                    .padding(.bottom, 2)
            }
        }
        .confirmationDialog("Choose Attachment Type", isPresented: $isShowingAttachmentMenu, titleVisibility: .visible) {
            Button("Attach Photo") {
                isShowingPhotoPicker = true
            }
            Button("Attach Video") {
                pickedMediaType = .video
                isShowingFileImporter = true
            }
            Button("Attach Audio Note") {
                pickedMediaType = .audio
                isShowingFileImporter = true
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $isShowingPhotoPicker) {
            NavigationStack {
                VStack(spacing: 20) {
                    Text("Select a Photo")
                        .font(.headline)
                        .padding(.top, 20)
                    
                    PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                        Label("Choose from Library", systemImage: "photo.on.rectangle.angled")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(GBTheme.primary)
                            .cornerRadius(12)
                            .padding(.horizontal, 28)
                    }
                    
                    Spacer()
                }
                .navigationTitle("Attach Photo")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            isShowingPhotoPicker = false
                        }
                    }
                }
            }
            .presentationDetents([.fraction(0.35)])
        }
        .fileImporter(
            isPresented: $isShowingFileImporter,
            allowedContentTypes: pickedMediaType == .audio ? [UTType.audio, UTType.mp3, UTType.mpeg4Audio] : [UTType.video, UTType.quickTimeMovie, UTType.mpeg4Movie],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                guard url.startAccessingSecurityScopedResource() else { return }
                defer { url.stopAccessingSecurityScopedResource() }
                do {
                    let data = try Data(contentsOf: url)
                    pickedMediaData = data
                    pickedMediaFileName = url.lastPathComponent
                } catch {
                    print("Failed to load file: \(error.localizedDescription)")
                }
            case .failure(let error):
                print("Failed to select file: \(error.localizedDescription)")
            }
        }
        .task(id: pickedPhotoItem) {
            guard let pickedPhotoItem else { return }
            do {
                if let data = try await pickedPhotoItem.loadTransferable(type: Data.self) {
                    if let uiImage = UIImage(data: data), let jpegData = uiImage.jpegData(compressionQuality: 0.8) {
                        await MainActor.run {
                            pickedMediaData = jpegData
                            pickedMediaFileName = "Photo.jpg"
                            pickedMediaType = .photo
                            isShowingPhotoPicker = false
                        }
                    } else {
                        await MainActor.run {
                            pickedMediaData = data
                            pickedMediaFileName = "Photo.jpg"
                            pickedMediaType = .photo
                            isShowingPhotoPicker = false
                        }
                    }
                }
            } catch {
                print("Failed to load photo: \(error.localizedDescription)")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.spring()) {
                            tabRouter.selectedTab = .home
                        }
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .bold))
                            Text("Back")
                                .font(.body)
                        }
                    }
                    .foregroundColor(GBTheme.primary)
                    
                    HeaderAvatar(imageData: profile.profilePhotoData)
                }
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 2) {
                    Text(profile.fullName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text("iMessage")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    shareViaMessages()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                }
                .accessibilityLabel("Share conversation")
            }
        }
        .sheet(isPresented: $isShowingMessagesComposer) {
            MessageComposeView(body: composerBody)
        }
        .alert("Messages not available", isPresented: $isShowingShareError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This device can’t send iMessage/SMS.")
        }
        .onDisappear {
            playbackManager.stop()
        }
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            Button {
                isShowingAttachmentMenu = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 32, height: 32)
                    .background(Color(.tertiarySystemFill), in: Circle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                TextField("iMessage", text: $input, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.vertical, 10)
                    .accessibilityIdentifier(GBAccessibilityID.chatTextField)

                Button {
                    send()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle((input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && pickedMediaData == nil) || isTyping ? Color(.tertiaryLabel) : Color(.systemBlue))
                }
                .disabled(((input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && pickedMediaData == nil)) || isTyping)
                .buttonStyle(.plain)
                .accessibilityIdentifier(GBAccessibilityID.chatSend)
            }
            .padding(.horizontal, 12)
            .background(Color(.secondarySystemBackground), in: Capsule())
        }
    }

    private var startersView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Conversation starters")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(starters, id: \.self) { s in
                        Button {
                            sendStarter(s)
                        } label: {
                            Text(s)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(.thinMaterial, in: Capsule())
                                .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @State private var chatAudioPlayer: AVAudioPlayer? = nil
    @State private var playingAudioMessageId: UUID? = nil

    private func photoAttachmentView(data: Data) -> some View {
        Group {
            if let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 180)
                    .cornerRadius(12)
                    .padding(.top, 4)
            }
        }
    }

    private func videoAttachmentView(data: Data) -> some View {
        Button {
            playVideo(data: data)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.15))
                    .frame(width: 140, height: 100)
                
                Image(systemName: "video.circle.fill")
                    .font(.system(size: 36))
                    .foregroundColor(.white)
                    .shadow(radius: 4)
            }
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    private func playVideo(data: Data) {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("GB-ChatVideo-\(UUID().uuidString).mov")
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
            print("Failed to play chat video: \(error.localizedDescription)")
        }
    }

    private func audioAttachmentView(data: Data, messageId: UUID) -> some View {
        Button {
            toggleAudio(data: data, messageId: messageId)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: playingAudioMessageId == messageId ? "stop.circle.fill" : "play.circle.fill")
                    .font(.system(size: 24))
                Text(playingAudioMessageId == messageId ? "Stop Listening" : "Listen Audio Note")
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.18), in: Capsule())
            .foregroundColor(.white)
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    private func toggleAudio(data: Data, messageId: UUID) {
        if playingAudioMessageId == messageId {
            chatAudioPlayer?.stop()
            playingAudioMessageId = nil
        } else {
            do {
                chatAudioPlayer = try AVAudioPlayer(data: data)
                chatAudioPlayer?.play()
                playingAudioMessageId = messageId
                
                Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { timer in
                    if let player = chatAudioPlayer, !player.isPlaying {
                        playingAudioMessageId = nil
                        timer.invalidate()
                    }
                }
            } catch {
                print("Failed to play chat audio: \(error.localizedDescription)")
            }
        }
    }

    private func bubble(for msg: ChatMessage) -> some View {
        HStack {
            if msg.role == .assistant {
                HStack(alignment: .bottom, spacing: 8) {
                    HeaderAvatar(imageData: profile.profilePhotoData)
                        .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(msg.text)
                            .font(.body)
                            .foregroundStyle(.primary)
                        
                        Button {
                            if playbackManager.playingMessageId == msg.id {
                                playbackManager.stop()
                            } else {
                                speak(msg)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: playbackManager.playingMessageId == msg.id ? "stop.circle.fill" : "speaker.wave.2.circle.fill")
                                    .font(.system(size: 15))
                                Text(playbackManager.playingMessageId == msg.id ? "Playing..." : "Speak")
                                    .font(.caption2.weight(.semibold))
                            }
                            .foregroundStyle(GBTheme.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(GBTheme.primary.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                Spacer(minLength: 40)
            } else {
                Spacer(minLength: 40)
                VStack(alignment: .trailing, spacing: 6) {
                    if let mediaData = msg.mediaData, let mediaType = msg.mediaType {
                        if mediaType == .photo {
                            photoAttachmentView(data: mediaData)
                        } else if mediaType == .video {
                            videoAttachmentView(data: mediaData)
                        } else if mediaType == .audio {
                            audioAttachmentView(data: mediaData, messageId: msg.id)
                        }
                    }
                    
                    if !msg.text.isEmpty && msg.text != "Sent an attachment" {
                        Text(msg.text)
                            .font(.body)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(.systemBlue), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        }
    }

    private var typingIndicator: some View {
        HStack {
            HStack(alignment: .bottom, spacing: 8) {
                HeaderAvatar(imageData: profile.profilePhotoData)
                    .frame(width: 28, height: 28)
                TypingDots()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            Spacer(minLength: 40)
        }
    }

    private func sendStarter(_ text: String) {
        input = text
        send()
    }

    private func send() {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || pickedMediaData != nil, !isTyping else { return }
        
        let sentText = trimmed
        let mediaDataToSend = pickedMediaData
        let mediaTypeToSend = pickedMediaType
        
        // Reset inputs
        input = ""
        pickedMediaData = nil
        pickedMediaType = nil
        pickedMediaFileName = ""
        pickedPhotoItem = nil
        
        messages.append(.init(
            role: .user,
            text: sentText.isEmpty ? "Sent an attachment" : sentText,
            mediaData: mediaDataToSend,
            mediaType: mediaTypeToSend
        ))

        isTyping = true
        Task {
            do {
                let mimeType: String?
                if let mediaType = mediaTypeToSend {
                    switch mediaType {
                    case .photo: mimeType = "image/jpeg"
                    case .video: mimeType = "video/mp4"
                    case .audio: mimeType = "audio/m4a"
                    }
                } else {
                    mimeType = nil
                }
                
                let reply = try await GBAPIClient.shared.generateAIResponse(
                    profile: profile,
                    memories: memories,
                    history: messages,
                    userInput: sentText,
                    mediaData: mediaDataToSend,
                    mediaMimeType: mimeType
                )
                await MainActor.run {
                    messages.append(.init(role: .assistant, text: reply))
                    isTyping = false
                }
            } catch {
                print("Failed to get AI response: \(error.localizedDescription)")
                await MainActor.run {
                    messages.append(.init(role: .assistant, text: "I'm having trouble thinking of the right words right now, but I'm right here with you."))
                    isTyping = false
                }
            }
        }
    }
    
    private func speak(_ msg: ChatMessage) {
        let voiceId = getVoiceId()
        playbackManager.playSpeech(messageId: msg.id, text: msg.text, voiceId: voiceId)
    }
    
    private func getVoiceId() -> String {
        // Check if profile has a voiceAssetNote containing a Bridge Voice ID
        if let note = profile.voiceAssetNote,
           let voiceId = note.components(separatedBy: "Bridge Voice ID: ").last?.trimmingCharacters(in: .whitespacesAndNewlines),
           !voiceId.isEmpty {
            return voiceId
        }
        
        // Fallback gender based voice
        let isMale: Bool
        if let gender = profile.gender {
            isMale = gender.lowercased() == "male"
        } else {
            let relationLower = profile.relationship.rawValue.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            isMale = ["father", "dad", "grandfather", "grandpa", "brother", "husband", "uncle", "son"].contains(relationLower)
        }
        // Antoni (Empathetic Male) or Bella (Empathetic Female)
        return isMale ? "erXwobaYiN019PkySvjV" : "EXAVITQu4vr4xnSDxMaL"
    }

    private func shareViaMessages() {
        let text = conversationTranscript()
        let activityVC = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        
        // Present the share sheet
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            if let popover = activityVC.popoverPresentationController {
                popover.sourceView = rootVC.view
                popover.sourceRect = CGRect(x: rootVC.view.bounds.midX, y: rootVC.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            rootVC.present(activityVC, animated: true)
        }
    }

    private func conversationTranscript() -> String {
        if messages.isEmpty {
            return "GriefBridge — conversation with \(profile.fullName)\n\n(There are no messages yet.)"
        }
        let lines = messages.map { msg in
            let prefix = (msg.role == .user) ? "You" : profile.fullName
            return "\(prefix): \(msg.text)"
        }
        return (["GriefBridge — conversation with \(profile.fullName)", ""] + lines).joined(separator: "\n\n")
    }
}

private struct HeaderAvatar: View {
    var imageData: Data?

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(.secondarySystemBackground))
                .frame(width: 30, height: 30)
            if let imageData, let uiImage = UIImage(data: imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 30, height: 30)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct TypingDots: View {
    @State private var phase: CGFloat = 0

    var body: some View {
        HStack(spacing: 6) {
            dot(0)
            dot(1)
            dot(2)
        }
        .onAppear {
            withAnimation(.linear(duration: 1.0).repeatForever(autoreverses: false)) {
                phase = 1
            }
        }
    }

    private func dot(_ idx: Int) -> some View {
        let t = (phase + CGFloat(idx) * 0.22).truncatingRemainder(dividingBy: 1)
        let y = -4 * sin(t * CGFloat.pi * 2)
        return Circle()
            .fill(Color.secondary)
            .frame(width: 6, height: 6)
            .offset(y: y)
            .opacity(0.55 + 0.45 * (1 - abs(0.5 - t) * 2))
    }
}

private struct MessageComposeView: UIViewControllerRepresentable {
    var body: String

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            controller.dismiss(animated: true)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.messageComposeDelegate = context.coordinator
        vc.body = body
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {
        // no-op
    }
}

struct ChatMessage: Identifiable, Hashable {
    enum Role: Hashable { case user, assistant }
    enum MediaType: Hashable { case photo, video, audio }
    
    var id = UUID()
    var role: Role
    var text: String
    var mediaData: Data? = nil
    var mediaType: MediaType? = nil
}

#Preview {
    PersonalityChatView(profile: GBMemoryProfile(fullName: "Asha Rao", relationship: .parent, personalityTraits: [.warm, .wise], alwaysSaid: "Eat something, okay?"))
}
