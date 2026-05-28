import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()

                VStack(spacing: 0) {
                    // 1) Top empty visual area
                    Spacer()

                    // 2) Center branding area
                    VStack(spacing: 14) {
                        GBLogo(size: 110)

                        VStack(spacing: 8) {
                            Text("GriefBridge")
                                .font(.system(.largeTitle, design: .serif).weight(.bold))

                            Text("Your loved ones never truly leave")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 22)
                        }
                    }
                    .padding(.bottom, 26)

                    // 3) Bottom authentication action area
                    VStack(spacing: 12) {
                        Button {
                            appState.completeAuth()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "g.circle.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                Text("Continue with Google")
                                    .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.primary)
                        .accessibilityIdentifier(GBAccessibilityID.authGoogle)

                        Button {
                            appState.completeAuth()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "envelope.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("Continue with Email")
                                    .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                        }
                        .buttonStyle(.bordered)
                        .tint(GBTheme.primary)
                        .accessibilityIdentifier(GBAccessibilityID.authEmail)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 10)

                    Text("By continuing, you agree to keep memories shared here respectful and private.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                        .padding(.bottom, 18)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

#Preview {
    AuthView()
        .environmentObject(AppState())
}

