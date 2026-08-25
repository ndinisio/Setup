//
//  SetupUITests.swift
//  SetupUITests
//
//  The flows that would make the app worthless if they broke.
//
//  Every run launches with `-uiTesting`, which puts the app on an in-memory store
//  and skips onboarding, so a test starts from the same place every time and
//  leaves nothing behind on the simulator.
//
//  Rows in this app combine their accessibility children into a single element,
//  which is right for VoiceOver — a row is read as one thing — but means a row
//  cannot be found by an exact label. These tests match on containment instead,
//  which is also closer to what they are really asserting: that the text is
//  somewhere a person can find it.
//

import XCTest

final class SetupUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: Helpers

    private func launch(seeded: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        if seeded { app.launchArguments.append("-seedSampleSetup") }
        app.launch()
        return app
    }

    /// Finds anything on screen whose accessibility label contains `text`,
    /// whether it is exposed as a cell, a button or a label.
    private func element(containing text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", text))
            .firstMatch
    }

    private func waitFor(_ element: XCUIElement, _ message: String, timeout: TimeInterval = 10) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), message)
    }

    private func assertAbsent(_ element: XCUIElement, _ message: String, timeout: TimeInterval = 3) {
        XCTAssertFalse(element.waitForExistence(timeout: timeout), message)
    }

    // MARK: Launch

    func testLaunchesOnHomeWithFourTopLevelDestinations() {
        let app = launch()

        waitFor(app.tabBars.buttons["Home"], "the tab bar should be showing")
        XCTAssertTrue(app.tabBars.buttons["My Setup"].exists)
        XCTAssertTrue(app.tabBars.buttons["Discover"].exists)
        XCTAssertTrue(app.tabBars.buttons["Search"].exists)

        // Adding is an action, not a destination, and must never become a tab.
        XCTAssertFalse(app.tabBars.buttons["Add"].exists)
    }

    func testEmptySetupOffersSomethingToDo() {
        let app = launch()

        // An empty state that only says "nothing here" wastes the screen.
        waitFor(app.buttons["Add Equipment"].firstMatch, "the empty state should offer a way in")
    }

    // MARK: Adding

    func testAddAnItemAndFindItInTheInventory() {
        let app = launch()
        let name = "Test Keyboard"

        waitFor(app.buttons["Add Equipment"].firstMatch, "the empty state should offer a way in")
        app.buttons["Add Equipment"].firstMatch.tap()

        let nameField = app.textFields["What do you call it?"]
        waitFor(nameField, "the add sheet should be showing its name field")
        nameField.tap()
        nameField.typeText(name)

        app.buttons["Save"].tap()

        app.tabBars.buttons["My Setup"].tap()
        waitFor(element(containing: name, in: app), "the saved item should appear in the inventory")
    }

    func testSaveStaysDisabledUntilThereIsAName() {
        let app = launch()

        waitFor(app.buttons["Add Equipment"].firstMatch, "the empty state should offer a way in")
        app.buttons["Add Equipment"].firstMatch.tap()

        let save = app.buttons["Save"]
        waitFor(save, "the add sheet should be showing")
        XCTAssertFalse(save.isEnabled, "an item with no name cannot be saved")
    }

    func testCancellingAnAddSavesNothing() {
        let app = launch()

        waitFor(app.buttons["Add Equipment"].firstMatch, "the empty state should offer a way in")
        app.buttons["Add Equipment"].firstMatch.tap()

        let nameField = app.textFields["What do you call it?"]
        waitFor(nameField, "the add sheet should be showing its name field")
        nameField.tap()
        nameField.typeText("Discarded Item")

        app.buttons["Cancel"].tap()
        app.tabBars.buttons["My Setup"].tap()

        // Editing works on a draft precisely so that this holds under autosave.
        assertAbsent(
            element(containing: "Discarded Item", in: app),
            "Cancel must actually cancel"
        )
    }

    // MARK: Browsing

    func testOpeningAnItemShowsAnAssessmentThatExplainsItself() {
        let app = launch(seeded: true)

        app.tabBars.buttons["My Setup"].tap()
        let row = element(containing: "MacBook Pro", in: app)
        waitFor(row, "the seeded setup should be listed")
        row.tap()

        let why = app.buttons["Why setup thinks this"]
        waitFor(why, "the detail screen should offer its reasoning")
        why.tap()

        waitFor(
            app.staticTexts["What went into this"],
            "the reasons screen should list what was considered"
        )
    }

    // MARK: Search

    func testSearchFindsAnItemByBrand() {
        let app = launch(seeded: true)

        app.tabBars.buttons["Search"].tap()

        let field = app.searchFields.firstMatch
        waitFor(field, "the search tab should offer a search field")
        field.tap()
        field.typeText("LaCie")

        // The item is called "Backup Drive" — searching the brand still finds it.
        waitFor(element(containing: "Backup Drive", in: app), "searching a brand should find the item")
    }

    func testSearchShowsTheSetupBeforeAnythingIsTyped() {
        let app = launch(seeded: true)

        app.tabBars.buttons["Search"].tap()

        // A blank search screen is a wasted screen.
        waitFor(app.staticTexts["Browse"], "search should offer the setup by category first")
    }

    // MARK: Without AI

    func testEverythingHereWorksWithoutAnAPIKey() {
        // Nothing in this test involves a key, and all of it must still work.
        let app = launch(seeded: true)

        waitFor(app.staticTexts["Recently added"], "Home should be populated with no AI configured")

        app.tabBars.buttons["Discover"].tap()
        waitFor(
            element(containing: "Setup health", in: app),
            "locally-derived findings should be offered without AI"
        )
    }

    func testSettingsIsReachableFromHomeAndDismisses() {
        let app = launch()

        let settings = app.buttons["Settings"]
        waitFor(settings, "Settings should be reachable from Home")
        settings.tap()

        waitFor(app.navigationBars["Settings"], "Settings should present")
        app.buttons["Done"].tap()

        waitFor(app.tabBars.buttons["Home"], "dismissing should return to where we were")
    }
}
