import SwiftUI

struct VoiceInteractionView: View {
    let profile: GBMemoryProfile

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

    var body: some View {
        VStack(spacing: 14) {
            header

            Spacer(minLength: 12)

            avatar

            waveform
                .padding(.top, 10)

            Text(status.rawValue)
                .font(.headline)
                .foregroundStyle(.secondary)
                .padding(.top, 6)

            if !transcript.isEmpty {
                Text(transcript)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 22)
                    .padding(.top, 8)
            } else {
                Text("Transcript will appear here.")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
            }

            Spacer()

            controls
        }
        .padding(.top, 8)
        .padding(.bottom, 18)
        .background(Color(.systemBackground))
        .onChange(of: status) { _, newValue in
            ringPulse = (newValue == .speaking)
        }
        .task {
            withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) {
                waveformPhase = 1
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text(profile.fullName)
                .font(.system(.title2, design: .serif).weight(.bold))
                .lineLimit(1)

            Text("Voice interaction")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 170, height: 170)
                .overlay(Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1))

            Circle()
                .stroke(
                    AngularGradient(
                        colors: [GBTheme.primary, GBTheme.accentPink, GBTheme.primary],
                        center: .center
                    ),
                    lineWidth: ringPulse ? 7 : 3
                )
                .frame(width: 196, height: 196)
                .blur(radius: ringPulse ? 0 : 0.2)
                .opacity(ringPulse ? 0.9 : 0.35)
                .scaleEffect(ringPulse ? 1.02 : 1.0)
                .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: ringPulse)

            if let data = profile.profilePhotoData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 150, height: 150)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 86, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var waveform: some View {
        VoiceWaveform(phase: waveformPhase, isActive: status == .speaking)
            .frame(height: 44)
            .padding(.horizontal, 28)
            .opacity(status == .speaking ? 1 : 0.35)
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
        status = .listening
        transcript = "Listening… speak now."
    }

    private func stopListening() {
        guard status == .listening else { return }
        status = .thinking
        transcript = "Processing what you shared…"
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.8))
            status = .speaking
            let reply = voiceReply()
            transcript = "You: I shared a moment with you.\n\n\(profile.fullName): \(reply)"
            try? await Task.sleep(for: .seconds(2.2))
            status = .idle
            transcript = "Ready for another message. Hold the mic to speak."
        }
    }

    private func voiceReply() -> String {
        if !profile.alwaysSaid.isEmpty {
            return "I’m here. Remember — \(profile.alwaysSaid)"
        }
        let trait = profile.personalityTraits.first?.rawValue ?? "warm"
        return "I’m here with you, in my \(trait.lowercased()) way. One breath at a time."
    }

    private func end() {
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

