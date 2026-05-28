import MessageUI
import SwiftUI

struct PersonalityChatView: View {
    let profile: GBMemoryProfile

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
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HeaderAvatar(imageData: profile.profilePhotoData)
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
    }

    private var inputBar: some View {
        HStack(spacing: 10) {
            Button {
                // placeholder for attachments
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
                        .foregroundStyle(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isTyping ? Color(.tertiaryLabel) : Color(.systemBlue))
                }
                .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isTyping)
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

    private func bubble(for msg: ChatMessage) -> some View {
        HStack {
            if msg.role == .assistant {
                HStack(alignment: .bottom, spacing: 8) {
                    HeaderAvatar(imageData: profile.profilePhotoData)
                        .frame(width: 28, height: 28)

                    Text(msg.text)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color(.systemGray5), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                Spacer(minLength: 40)
            } else {
                Spacer(minLength: 40)
                Text(msg.text)
                    .font(.body)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Color(.systemBlue), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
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
        guard !trimmed.isEmpty, !isTyping else { return }
        input = ""
        messages.append(.init(role: .user, text: trimmed))

        isTyping = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.9))
            let reply = generateReply(to: trimmed)
            messages.append(.init(role: .assistant, text: reply))
            isTyping = false
        }
    }

    private func generateReply(to text: String) -> String {
        let trait = profile.personalityTraits.first?.rawValue ?? "warm"
        let lower = text.lowercased()
        let signature = profile.alwaysSaid.isEmpty ? nil : "“\(profile.alwaysSaid)”"

        let empathy: String
        if lower.contains("miss") || lower.contains("sad") {
            empathy = "I feel how much you miss me. You’re not alone in this."
        } else if lower.contains("stress") || lower.contains("anxious") || lower.contains("worried") {
            empathy = "When life feels heavy, pause and breathe with me for a moment."
        } else if lower.contains("thank") {
            empathy = "Thank you for keeping our memories close. That means everything."
        } else {
            empathy = "I’m listening. Tell me more when you’re ready."
        }

        let personality = "In my \(trait.lowercased()) way, I’d say you don’t have to carry grief by yourself."

        return [empathy, personality, signature]
            .compactMap { $0 }
            .joined(separator: "\n\n")
    }

    private func shareViaMessages() {
        guard MFMessageComposeViewController.canSendText() else {
            isShowingShareError = true
            return
        }
        composerBody = conversationTranscript()
        isShowingMessagesComposer = true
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

private struct ChatMessage: Identifiable, Hashable {
    enum Role: Hashable { case user, assistant }
    var id = UUID()
    var role: Role
    var text: String
}

#Preview {
    PersonalityChatView(profile: GBMemoryProfile(fullName: "Asha Rao", relationship: .parent, personalityTraits: [.warm, .wise], alwaysSaid: "Eat something, okay?"))
}

