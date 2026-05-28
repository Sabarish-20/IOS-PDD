/// Mirrors `GBAccessibilityID` in the app target. Keep string values in sync.
enum GBAccessibilityID {
    // Onboarding
    static let onboardingSkip = "gb.onboarding.skip"
    static let onboardingBack = "gb.onboarding.back"
    static let onboardingNext = "gb.onboarding.next"

    // Auth
    static let authGoogle = "gb.auth.google"
    static let authEmail = "gb.auth.email"

    // Create profile
    static let createProfileFullName = "gb.createProfile.fullName"
    static let createProfileContinue = "gb.createProfile.continue"

    // Chat
    static let chatTextField = "gb.chat.input"
    static let chatSend = "gb.chat.send"

    // Voice
    static let voiceHoldToSpeak = "gb.voice.holdToSpeak"

    // Journal
    static let journalEditor = "gb.journal.editor"
    static let journalSave = "gb.journal.save"

    // Settings
    static let settingsThemePicker = "gb.settings.themePicker"
    static let settingsMemoryVaultLink = "gb.settings.memoryVault"
}
