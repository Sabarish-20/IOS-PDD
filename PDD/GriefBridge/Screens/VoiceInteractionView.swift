import SwiftUI
import SwiftData
import AVFoundation
import Combine

final class AudioRecorderManager: NSObject, ObservableObject {
    private var audioRecorder: AVAudioRecorder?
    private var recordingURL: URL?

    func startRecording() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)
            
            let tempDir = FileManager.default.temporaryDirectory
            let fileURL = tempDir.appendingPathComponent("user-speech.m4a")
            self.recordingURL = fileURL
            
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 12000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            
            audioRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
            audioRecorder?.prepareToRecord()
            audioRecorder?.record()
        } catch {
            print("Failed to start recording: \(error.localizedDescription)")
        }
    }
    
    func stopRecording() -> (data: Data, mimeType: String)? {
        audioRecorder?.stop()
        guard let url = recordingURL, let data = try? Data(contentsOf: url) else {
            return nil
        }
        return (data, "audio/m4a")
    }
}

struct VoiceInteractionView: View {
    let profile: GBMemoryProfile

    @EnvironmentObject private var tabRouter: MainTabRouter
    @Query(sort: \GBMemoryItem.memoryDate, order: .reverse) private var memories: [GBMemoryItem]
    @StateObject private var recorder = AudioRecorderManager()
    @StateObject private var playbackManager = AudioPlaybackManager.shared
    
    @State private var status: Status = .idle
    @State private var transcript: String = ""
    @State private var ringPulse = false
    @State private var waveformPhase: CGFloat = 0

    enum Status: String {
        case idle = "Ready"
        case listening = "Listening..."
        case thinking = "Thinking..."
        case speaking = "Speaking..."
    }

    private var isMale: Bool {
        let relationLower = profile.relationship.rawValue.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["father", "dad", "grandfather", "grandpa", "brother", "husband", "uncle", "son"].contains(relationLower)
    }

    var body: some View {
        ZStack {
            FluidGlassBackground(isMale: isMale)
            
            VStack(spacing: 14) {
                header

                Spacer(minLength: 12)

                avatar

                waveform
                    .padding(.top, 10)

                Text(status.rawValue)
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.top, 6)

                if !transcript.isEmpty {
                    Text(transcript)
                        .font(.footnote)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                        )
                        .padding(.horizontal, 22)
                        .padding(.top, 8)
                } else {
                    Text("Transcript will appear here.")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(.white.opacity(0.08), lineWidth: 1)
                        )
                        .padding(.top, 8)
                }

                Spacer()

                controls
            }
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .onChange(of: status) { _, newValue in
            ringPulse = (newValue == .speaking)
        }
        .onChange(of: playbackManager.playingMessageId) { _, newValue in
            if status == .speaking && newValue == nil {
                withAnimation(.snappy) {
                    status = .idle
                    transcript = "Ready for another message. Hold the mic to speak."
                }
            }
        }
        .task {
            withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                waveformPhase = 1
            }
            // Request microphone permissions on launch (iOS 17+)
            if AVAudioApplication.shared.recordPermission != .granted {
                AVAudioApplication.requestRecordPermission { _ in }
            }
        }
        .onDisappear {
            playbackManager.stop()
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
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
                .foregroundColor(.white)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(profile.fullName)
                .font(.system(.title2, design: .serif).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)

            Text("Voice interaction")
                .font(.callout)
                .foregroundStyle(.white.opacity(0.7))
        }
    }

    private var avatar: some View {
        Group {
            if let data = profile.profilePhotoData, let uiImage = UIImage(data: data) {
                BreathingPhotoAvatarView(uiImage: uiImage, isSpeaking: status == .speaking)
            } else {
                SiriGlowingOrbView(isSpeaking: status == .speaking)
            }
        }
    }

    private var waveform: some View {
        VoiceWaveform(phase: waveformPhase, isActive: status == .speaking || status == .listening)
            .frame(height: 44)
            .padding(.horizontal, 28)
            .opacity(status == .speaking || status == .listening ? 1 : 0.35)
            .animation(.snappy, value: status)
    }

    private var controls: some View {
        HStack(spacing: 16) {
            Button {
                end()
            } label: {
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 54, height: 54)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)

            HoldToSpeakButton(isDisabled: status == .thinking || status == .speaking) { isHolding in
                if isHolding {
                    startListening()
                } else {
                    stopListening()
                }
            }
        }
        .padding(.horizontal, 22)
    }

    private func startListening() {
        guard status == .idle else { return }
        playbackManager.stop()
        status = .listening
        transcript = "Listening… speak now."
        recorder.startRecording()
    }

    private func stopListening() {
        guard status == .listening else { return }
        status = .thinking
        transcript = "Processing what you shared…"
        
        guard let recording = recorder.stopRecording() else {
            status = .idle
            transcript = "Failed to record audio sample. Try again."
            return
        }
        
        let base64 = recording.data.base64EncodedString()
        let mime = recording.mimeType
        
        Task {
            do {
                let reply = try await GBAPIClient.shared.generateAIVoiceResponse(
                    profile: profile,
                    memories: memories,
                    audioBase64: base64,
                    mimeType: mime
                )
                
                await MainActor.run {
                    status = .speaking
                    transcript = "\(profile.fullName): \(reply)"
                    
                    let voiceId = getVoiceId()
                    playbackManager.playSpeech(messageId: UUID(), text: reply, voiceId: voiceId)
                }
            } catch {
                print("Voice synthesis request failed: \(error.localizedDescription)")
                await MainActor.run {
                    status = .idle
                    transcript = "I'm listening, but I had trouble hearing that clearly. Hold the mic and try again."
                }
            }
        }
    }

    private func getVoiceId() -> String {
        if let note = profile.voiceAssetNote,
           let voiceId = note.components(separatedBy: "Bridge Voice ID: ").last?.trimmingCharacters(in: .whitespacesAndNewlines),
           !voiceId.isEmpty {
            return voiceId
        }
        
        let isMale: Bool
        if let gender = profile.gender {
            isMale = gender.lowercased() == "male"
        } else {
            let relationLower = profile.relationship.rawValue.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            isMale = ["father", "dad", "grandfather", "grandpa", "brother", "husband", "uncle", "son"].contains(relationLower)
        }
        return isMale ? "erXwobaYiN019PkySvjV" : "EXAVITQu4vr4xnSDxMaL"
    }

    private func end() {
        playbackManager.stop()
        status = .idle
        transcript = ""
    }
}

private struct HoldToSpeakButton: View {
    var isDisabled: Bool
    var onChange: (Bool) -> Void

    @State private var isHolding = false

    var body: some View {
        ZStack {
            Circle()
                .fill(isHolding ? GBTheme.primary.opacity(0.85) : GBTheme.primary)
                .frame(width: 72, height: 72)
                .shadow(color: GBTheme.primary.opacity(0.35), radius: 18, y: 10)

            Image(systemName: "mic.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
        }
        .opacity(isDisabled ? 0.45 : 1)
        .scaleEffect(isHolding ? 0.96 : 1)
        .animation(.snappy, value: isHolding)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isDisabled, !isHolding else { return }
                    isHolding = true
                    onChange(true)
                }
                .onEnded { _ in
                    guard isHolding else { return }
                    isHolding = false
                    onChange(false)
                }
        )
        .accessibilityLabel("Hold to speak")
        .accessibilityIdentifier(GBAccessibilityID.voiceHoldToSpeak)
        .allowsHitTesting(!isDisabled)
    }
}

private struct FluidGlassBackground: View {
    let isMale: Bool
    @State private var animate = false
    
    var body: some View {
        let colors: [Color]
        if isMale {
            // Steel Blue premium palette
            colors = [
                Color(hex: 0x1B2A38),
                Color(hex: 0x2A3E52),
                Color(hex: 0x141C24),
                Color(hex: 0x2C4C64)
            ]
        } else {
            // Lavender premium palette
            colors = [
                Color(hex: 0x2D2245),
                Color(hex: 0x3E2F5B),
                Color(hex: 0x130D1F),
                Color(hex: 0x3D2C53)
            ]
        }
        
        return ZStack {
            LinearGradient(
                colors: [colors[0], colors[2]],
                startPoint: animate ? .topLeading : .bottomLeading,
                endPoint: animate ? .bottomTrailing : .topTrailing
            )
            
            // A glowing floating orb to simulate a premium liquid reflection
            RadialGradient(
                colors: [colors[1].opacity(0.3), .clear],
                center: animate ? .topTrailing : .center,
                startRadius: 50,
                endRadius: 380
            )
            .offset(x: animate ? 80 : -80, y: animate ? -100 : 100)
            .scaleEffect(animate ? 1.2 : 0.85)
            
            RadialGradient(
                colors: [colors[3].opacity(0.25), .clear],
                center: animate ? .bottomLeading : .topLeading,
                startRadius: 40,
                endRadius: 400
            )
            .offset(x: animate ? -100 : 100, y: animate ? 120 : -120)
            .scaleEffect(animate ? 0.9 : 1.15)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 8.0).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

private struct SiriGlowingOrbView: View {
    let isSpeaking: Bool
    
    @State private var animateGlow = false
    
    var body: some View {
        ZStack {
            // 1. Concentric ambient blurred light layers
            Circle()
                .fill(RadialGradient(
                    colors: [Color(hex: 0x9B51E0).opacity(0.35), .clear],
                    center: .center,
                    startRadius: 5,
                    endRadius: 80
                ))
                .frame(width: 170, height: 170)
                .offset(x: animateGlow ? 15 : -15, y: animateGlow ? -10 : 10)
                .blur(radius: 24)
            
            Circle()
                .fill(RadialGradient(
                    colors: [Color(hex: 0x2D9CDB).opacity(0.35), .clear],
                    center: .center,
                    startRadius: 5,
                    endRadius: 80
                ))
                .frame(width: 170, height: 170)
                .offset(x: animateGlow ? -20 : 20, y: animateGlow ? 15 : -15)
                .blur(radius: 24)
                
            Circle()
                .fill(RadialGradient(
                    colors: [Color(hex: 0xEE2A7B).opacity(0.3), .clear],
                    center: .center,
                    startRadius: 5,
                    endRadius: 80
                ))
                .frame(width: 160, height: 160)
                .offset(x: animateGlow ? 10 : -10, y: animateGlow ? 20 : -20)
                .blur(radius: 20)
            
            // 2. Core liquid dynamic orb
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x3F2B96), Color(hex: 0xA8C0FF), Color(hex: 0xEE2A7B)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 130, height: 130)
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [.white.opacity(0.4), .clear, .white.opacity(0.1)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
                    .shadow(color: Color(hex: 0x3F2B96).opacity(0.4), radius: 18, y: 8)
                
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.35), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
                    .frame(width: 122, height: 122)
            }
            .scaleEffect(isSpeaking ? (animateGlow ? 1.05 : 0.96) : 1.0)
            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: animateGlow)
        }
        .frame(width: 220, height: 220)
        .onAppear {
            withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                animateGlow = true
            }
        }
    }
}

private struct BreathingPhotoAvatarView: View {
    let uiImage: UIImage
    let isSpeaking: Bool
    
    @State private var breathe = false
    @State private var speakerRipple = false
    
    var body: some View {
        ZStack {
            // Concentric Vocal Vibration Halos (rippling only when speaking)
            ForEach(0..<3) { idx in
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [GBTheme.primary.opacity(0.4), GBTheme.accentPink.opacity(0.15)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2
                    )
                    .frame(width: 156 + CGFloat(idx * 22), height: 156 + CGFloat(idx * 22))
                    .scaleEffect(isSpeaking ? (speakerRipple ? 1.15 : 0.98) : 1.0)
                    .opacity(isSpeaking ? (speakerRipple ? 0.0 : 0.7) : 0.25)
                    .animation(
                        .easeOut(duration: 1.4)
                        .repeatForever(autoreverses: false)
                        .delay(Double(idx) * 0.35),
                        value: speakerRipple
                    )
            }
            
            // Image with continuous soothing breathing animation
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 150, height: 150)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.6), .clear, GBTheme.primary.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 3
                        )
                )
                .shadow(color: GBTheme.primary.opacity(isSpeaking ? 0.35 : 0.15), radius: 14, y: 8)
                .scaleEffect(breathe ? 1.018 : 0.982)
                .animation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true), value: breathe)
        }
        .frame(width: 220, height: 220)
        .onAppear {
            breathe = true
            if isSpeaking {
                speakerRipple = true
            }
        }
        .onChange(of: isSpeaking) { _, speaking in
            if speaking {
                speakerRipple = true
            } else {
                speakerRipple = false
            }
        }
    }
}

private struct VoiceWaveform: View {
    var phase: CGFloat
    var isActive: Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<10, id: \.self) { i in
                let t = (phase + CGFloat(i) * 0.11).truncatingRemainder(dividingBy: 1)
                let base = isActive ? 0.25 : 0.1
                let amp = isActive ? 1.0 : 0.35
                let h = 10 + 26 * (base + amp * abs(sin(t * CGFloat.pi * 2)))
                Capsule()
                    .fill(LinearGradient(colors: [GBTheme.primary, GBTheme.accentPink], startPoint: .top, endPoint: .bottom))
                    .frame(width: 6, height: h)
                    .opacity(isActive ? 1 : 0.6)
            }
        }
    }
}

#Preview {
    VoiceInteractionView(profile: GBMemoryProfile(fullName: "Robert Smith"))
        .padding()
}
