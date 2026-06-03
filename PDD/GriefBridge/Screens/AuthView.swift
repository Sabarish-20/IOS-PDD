import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var appState: AppState
    
    @State private var isRegistering = false
    @State private var username = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage = ""
    
    var body: some View {
        NavigationStack {
            ZStack {
                // Background Gradient
                LinearGradient(
                    colors: [
                        Color(.systemBackground),
                        GBTheme.primary.opacity(0.08),
                        GBTheme.accentPink.opacity(0.05),
                        Color(.systemBackground)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 28) {
                        Spacer(minLength: 40)
                        
                        // Header / Branding
                        VStack(spacing: 16) {
                            GBLogo(size: 100)
                                .shadow(color: GBTheme.primary.opacity(0.18), radius: 14, y: 8)
                            
                            VStack(spacing: 6) {
                                Text("GriefBridge")
                                    .font(.system(.largeTitle, design: .serif).weight(.bold))
                                
                                Text(isRegistering ? "Create your private sanctuary" : "Welcome back to your memories")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 22)
                            }
                        }
                        .animation(.smooth(duration: 0.45), value: isRegistering)
                        
                        // Input fields card (Glassmorphic)
                        VStack(spacing: 18) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Username")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 4)
                                
                                HStack {
                                    Image(systemName: "person.fill")
                                        .foregroundStyle(GBTheme.primary.opacity(0.7))
                                        .frame(width: 24)
                                    
                                    TextField("Enter your username", text: $username)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                        .accessibilityIdentifier("authUsernameTextField")
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 50)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.12), lineWidth: 1))
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Password")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 4)
                                
                                HStack {
                                    Image(systemName: "lock.fill")
                                        .foregroundStyle(GBTheme.primary.opacity(0.7))
                                        .frame(width: 24)
                                    
                                    SecureField("Enter your password", text: $password)
                                        .accessibilityIdentifier("authPasswordSecureField")
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 50)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.12), lineWidth: 1))
                            }
                            
                            if !errorMessage.isEmpty {
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 6)
                                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            }
                            
                            // Primary Submit Action Button
                            Button {
                                performAuthAction()
                            } label: {
                                HStack {
                                    if isLoading {
                                        ProgressView()
                                            .tint(.white)
                                            .padding(.trailing, 8)
                                    }
                                    
                                    Text(isRegistering ? "Create Account" : "Sign In")
                                        .font(.headline)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(GBTheme.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .shadow(color: GBTheme.primary.opacity(0.22), radius: 10, y: 6)
                            .disabled(username.isEmpty || password.count < 6 || isLoading)
                            .accessibilityIdentifier(isRegistering ? "authSignUpButton" : "authSignInButton")
                        }
                        .padding(24)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 1))
                        .padding(.horizontal, 20)
                        
                        // Toggle Auth Mode
                        Button {
                            withAnimation(.snappy) {
                                errorMessage = ""
                                isRegistering.toggle()
                            }
                        } label: {
                            Text(isRegistering ? "Already have an account? Sign In" : "New to GriefBridge? Register")
                                .font(.callout.weight(.medium))
                                .foregroundStyle(GBTheme.primary)
                        }
                        .disabled(isLoading)
                        .padding(.top, 4)
                        
                        Spacer(minLength: 30)
                        
                        Text("By continuing, you agree to keep memories shared here respectful and private.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 38)
                            .padding(.bottom, 20)
                    }
                }
            }
            .navigationBarHidden(true)
        }
    }
    
    private func performAuthAction() {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPass = password.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !trimmedUser.isEmpty, trimmedPass.count >= 6 else {
            errorMessage = "Please enter a username and a password (min 6 characters)."
            return
        }
        
        isLoading = true
        errorMessage = ""
        
        Task {
            do {
                if isRegistering {
                    try await appState.signUp(username: trimmedUser, password: trimmedPass)
                } else {
                    try await appState.signIn(username: trimmedUser, password: trimmedPass)
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }
}

#Preview {
    AuthView()
        .environmentObject(AppState())
}
