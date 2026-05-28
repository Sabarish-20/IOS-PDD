import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @State private var page = 0

    private let slides: [Slide] = [
        .init(title: "Preserve their voice", subtitle: "Upload audio clips to create an AI persona that speaks in their familiar voice, bringing comfort when you need it most.", symbol: "mic.fill"),
        .init(title: "Share memories together", subtitle: "Invite family members to contribute photos, stories, and videos to a shared, private memory vault.", symbol: "person.3.fill"),
        .init(title: "Heal at your own pace", subtitle: "Track your grief journey with daily reflections and find peace through guided, personalized memory milestones.", symbol: "heart.fill")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Skip") { appState.completeOnboarding() }
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .accessibilityIdentifier(GBAccessibilityID.onboardingSkip)

                Spacer()
            }
            .padding(.top, 10)

            TabView(selection: $page) {
                ForEach(Array(slides.enumerated()), id: \.offset) { idx, slide in
                    SlideView(slide: slide)
                        .tag(idx)
                        .padding(.horizontal, 22)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            HStack(spacing: 12) {
                Button {
                    if page == 0 {
                        appState.completeOnboarding()
                    } else {
                        withAnimation(.snappy) { page -= 1 }
                    }
                } label: {
                    Text(page == 0 ? "Skip" : "Back")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.secondary)
                .accessibilityIdentifier(GBAccessibilityID.onboardingBack)

                Button {
                    if page == slides.count - 1 {
                        appState.completeOnboarding()
                    } else {
                        withAnimation(.snappy) { page += 1 }
                    }
                } label: {
                    Text(page == slides.count - 1 ? "Get started" : "Next")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(GBTheme.primary)
                .accessibilityIdentifier(GBAccessibilityID.onboardingNext)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
        }
        .background(Color(.systemBackground))
    }

    struct Slide: Hashable {
        var title: String
        var subtitle: String
        var symbol: String
    }

    struct SlideView: View {
        var slide: Slide

        var body: some View {
            VStack(spacing: 18) {
                Spacer(minLength: 18)

                ZStack {
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .fill(.thinMaterial)
                        .frame(height: 220)
                        .overlay(
                            RoundedRectangle(cornerRadius: 30, style: .continuous)
                                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
                        )

                    Image(systemName: slide.symbol)
                        .font(.system(size: 78, weight: .semibold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(GBTheme.primary, GBTheme.accentPink.opacity(0.55))
                        .shadow(color: .black.opacity(0.12), radius: 16, y: 10)
                }

                VStack(spacing: 8) {
                    Text(slide.title)
                        .font(.system(.title2, design: .serif).weight(.bold))
                        .multilineTextAlignment(.center)

                    Text(slide.subtitle)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 10)
                }

                Spacer()
            }
        }
    }
}

#Preview {
    OnboardingView()
        .environmentObject(AppState())
}

