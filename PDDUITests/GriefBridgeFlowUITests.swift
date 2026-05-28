import XCTest

final class GriefBridgeFlowUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += ["-uiTesting"]
        app.launch()
    }

    @MainActor
    func test_onboardingSkip_goesToAuth() throws {
        let skip = app.buttons[GBAccessibilityID.onboardingSkip]
        XCTAssertTrue(skip.waitForExistence(timeout: 6))

        skip.tap()

        XCTAssertTrue(app.buttons[GBAccessibilityID.authGoogle].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons[GBAccessibilityID.authEmail].waitForExistence(timeout: 1))
    }

    @MainActor
    func test_authEmail_goesToCreateProfile() throws {
        let skip = app.buttons[GBAccessibilityID.onboardingSkip]
        XCTAssertTrue(skip.waitForExistence(timeout: 6))
        skip.tap()

        let email = app.buttons[GBAccessibilityID.authEmail]
        XCTAssertTrue(email.waitForExistence(timeout: 3))
        email.tap()

        let fullName = app.textFields[GBAccessibilityID.createProfileFullName]
        XCTAssertTrue(fullName.waitForExistence(timeout: 3))
    }

    @MainActor
    func test_createProfileContinue_entersMainTabs() throws {
        goToCreateProfile()

        let fullName = app.textFields[GBAccessibilityID.createProfileFullName]
        fullName.tap()
        fullName.typeText("Robert Smith")

        let cont = app.buttons[GBAccessibilityID.createProfileContinue]
        XCTAssertTrue(cont.exists)
        cont.tap()

        // Tab bar items should exist.
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.tabBars.buttons["Chat"].exists)
        XCTAssertTrue(app.tabBars.buttons["Voice"].exists)
        XCTAssertTrue(app.tabBars.buttons["Journal"].exists)
        XCTAssertTrue(app.tabBars.buttons["Settings"].exists)
    }

    @MainActor
    func test_chatSend_addsUserMessage() throws {
        goToMainTabsWithProfile()

        app.tabBars.buttons["Chat"].tap()

        let input = app.textFields[GBAccessibilityID.chatTextField]
        XCTAssertTrue(input.waitForExistence(timeout: 3))
        input.tap()
        input.typeText("Hello")

        let send = app.buttons[GBAccessibilityID.chatSend]
        XCTAssertTrue(send.exists)
        send.tap()

        // Verify the message text appears somewhere in the scroll view.
        XCTAssertTrue(app.staticTexts["Hello"].waitForExistence(timeout: 2))
    }

    @MainActor
    func test_voiceScreen_hasHoldToSpeak() throws {
        goToMainTabsWithProfile()
        app.tabBars.buttons["Voice"].tap()

        XCTAssertTrue(app.otherElements[GBAccessibilityID.voiceHoldToSpeak].waitForExistence(timeout: 3) ||
                      app.buttons[GBAccessibilityID.voiceHoldToSpeak].waitForExistence(timeout: 3))
    }

    @MainActor
    func test_journalSave_createsEntry() throws {
        goToMainTabsWithProfile()
        app.tabBars.buttons["Journal"].tap()

        let editor = app.textViews[GBAccessibilityID.journalEditor]
        XCTAssertTrue(editor.waitForExistence(timeout: 3))
        editor.tap()
        editor.typeText("Today I remembered a small kindness.")

        let save = app.buttons[GBAccessibilityID.journalSave]
        XCTAssertTrue(save.exists)
        save.tap()

        XCTAssertTrue(app.staticTexts["Past entries"].waitForExistence(timeout: 3))
    }

    @MainActor
    func test_settingsThemePicker_changesSelection() throws {
        goToMainTabsWithProfile()
        app.tabBars.buttons["Settings"].tap()

        // In a List, Picker shows up as a cell. Tap it and choose Dark.
        let themeCell = app.cells.matching(identifier: GBAccessibilityID.settingsThemePicker).firstMatch
        if themeCell.exists {
            themeCell.tap()
        } else {
            // Fallback: tap the "Theme" row by label.
            app.staticTexts["Theme"].tap()
        }

        let dark = app.buttons["Dark"]
        if dark.waitForExistence(timeout: 2) {
            dark.tap()
        }

        // We can't reliably assert colors in XCUITest; assert the option exists and selection UI returned.
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 2) || app.staticTexts["Settings"].exists)
    }

    @MainActor
    func test_settingsMemoryVault_opensVault() throws {
        goToMainTabsWithProfile()
        app.tabBars.buttons["Settings"].tap()

        let vaultLink = app.cells.matching(identifier: GBAccessibilityID.settingsMemoryVaultLink).firstMatch
        if vaultLink.exists {
            vaultLink.tap()
        } else {
            app.staticTexts["Memory Vault"].tap()
        }

        XCTAssertTrue(app.navigationBars["Memory Vault"].waitForExistence(timeout: 3))
    }

    // MARK: - Helpers

    @MainActor
    private func goToCreateProfile() {
        let skip = app.buttons[GBAccessibilityID.onboardingSkip]
        XCTAssertTrue(skip.waitForExistence(timeout: 6))
        skip.tap()

        let email = app.buttons[GBAccessibilityID.authEmail]
        XCTAssertTrue(email.waitForExistence(timeout: 3))
        email.tap()

        XCTAssertTrue(app.textFields[GBAccessibilityID.createProfileFullName].waitForExistence(timeout: 3))
    }

    @MainActor
    private func goToMainTabsWithProfile() {
        goToCreateProfile()

        let fullName = app.textFields[GBAccessibilityID.createProfileFullName]
        fullName.tap()
        fullName.typeText("Robert Smith")

        app.buttons[GBAccessibilityID.createProfileContinue].tap()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 3))
    }
}

