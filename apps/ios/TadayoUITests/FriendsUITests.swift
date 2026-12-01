import XCTest

/// The club's week as Friends and Club details push it (`TabsView`), on the stand-in services'
/// first days (`UITestLaunch.firstDays`: Sunday people has started and Ben still chooses a day,
/// `UITestLaunch.FirstDaysCalendar`): Friends' rows have no dates and its See schedule pushes the
/// week over the tab, with the tab bar hidden; the week's Choose your day pushes the day picker;
/// Back returns to the week, loaded, and Back again to the tab as it was. Club details' Schedule
/// does the same (`docs/plans/ios-b2-friends.md` section 7; #175's round 2, finding 4). The week
/// reads again as Back shows it (`ClubWeekDestination`'s task, `ClubWeekModel.refresh`, tested in
/// `ClubWeekModelTests`); the read is quiet, so nothing here can tell it from the week kept.
final class FriendsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testFriendsSeeScheduleOpensTheWeekAndItsPicker() {
        let app = signedIn()
        app.tabBars.buttons["Friends"].tap()
        XCTAssertTrue(app.staticTexts["Choose who it’s for."].waitForExistence(timeout: 5))
        // The first days: each member by name alone, with nothing to tap (T49).
        XCTAssertTrue(element("Ben, you", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("Nina", in: app).exists)
        XCTAssertFalse(button(beginning: "Ben, you", in: app).exists, "no row is a button")
        let seeSchedule = app.buttons["See schedule"]
        XCTAssertTrue(seeSchedule.exists)

        seeSchedule.tap()
        walkTheWeekAndItsPicker(app)

        back(in: app)
        XCTAssertTrue(
            eventually { shows(seeSchedule) && tabBarShows(app) }, "Friends as it was")
        XCTAssertTrue(app.tabBars.buttons["Friends"].isSelected)
        XCTAssertTrue(element("Ben, you", in: app).exists)
    }

    @MainActor func testClubDetailsScheduleOpensTheSameWeek() {
        let app = signedIn()
        let selector = app.buttons["Switch club. Sunday people selected."]
        openClubDetails(app)
        let schedule = button(beginning: "Schedule,", in: app)
        XCTAssertTrue(schedule.waitForExistence(timeout: 5))

        schedule.tap()
        walkTheWeekAndItsPicker(app)

        back(in: app)
        XCTAssertTrue(schedule.waitForExistence(timeout: 5))
        back(in: app)
        XCTAssertTrue(eventually { shows(selector) && tabBarShows(app) }, "Home as it was")
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
    }

    // MARK: Helpers

    /// From the week as it's pushed: the week loaded with its Choose your day and the tab bar
    /// hidden; Choose your day pushes the picker; Back returns to the week, loaded.
    @MainActor private func walkTheWeekAndItsPicker(
        _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let heading = app.staticTexts["The club’s week"]
        XCTAssertTrue(heading.waitForExistence(timeout: 5), "the week", file: file, line: line)
        let choose = app.buttons["Choose your day"]
        XCTAssertTrue(
            choose.waitForExistence(timeout: 5), "the week's Choose your day", file: file,
            line: line)
        XCTAssertTrue(
            eventually { !tabBarShows(app) }, "the tab bar hidden", file: file, line: line)

        choose.tap()
        XCTAssertTrue(
            app.navigationBars["Your day"].waitForExistence(timeout: 5), "the picker", file: file,
            line: line)
        XCTAssertTrue(app.buttons["Not now"].exists, "the picker's Not now", file: file, line: line)
        XCTAssertTrue(
            eventually { !shows(choose) }, "the week under the picker", file: file, line: line)

        back(in: app)
        XCTAssertTrue(
            eventually { shows(choose) && heading.exists }, "the week again, loaded", file: file,
            line: line)
        XCTAssertFalse(app.navigationBars["Your day"].exists, file: file, line: line)
        XCTAssertFalse(tabBarShows(app), "the tab bar still hidden", file: file, line: line)
    }

    /// Signed in on the stand-in services' named account, at the tabs with Sunday people
    /// selected.
    @MainActor private func signedIn() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-TadayoUITestFirstDays"]
        app.launch()
        app.leaveWelcome()
        XCTAssertTrue(app.textFields["Email address"].waitForExistence(timeout: 10))
        app.typeText("ben@example.com")
        app.buttons["Send a code"].tap()
        XCTAssertTrue(app.codeFieldCame())
        app.typeText("123456")
        app.buttons["Verify code"].tap()
        XCTAssertTrue(
            app.buttons["Switch club. Sunday people selected."].waitForExistence(timeout: 10))
        return app
    }

    /// The switcher from the tab's header, then its Club details.
    @MainActor private func openClubDetails(_ app: XCUIApplication) {
        let selector = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH %@", "Switch club.")
        ).firstMatch
        XCTAssertTrue(selector.waitForExistence(timeout: 5))
        selector.tap()
        XCTAssertTrue(app.staticTexts["Your clubs"].waitForExistence(timeout: 5))
        app.buttons["Club details"].tap()
    }

    /// Whether `condition` holds within `timeout` seconds, read every 0.2 s.
    @MainActor private func eventually(_ timeout: TimeInterval = 5, _ condition: () -> Bool)
        -> Bool
    {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        return condition()
    }

    /// On screen and where a tap reaches it: not under a pushed screen or a sheet.
    @MainActor private func shows(_ element: XCUIElement) -> Bool {
        element.exists && element.isHittable
    }

    @MainActor private func tabBarShows(_ app: XCUIApplication) -> Bool {
        shows(app.tabBars.buttons["Home"])
    }

    /// The system's Back, the pushed screen's bar's first button.
    @MainActor private func back(in app: XCUIApplication) {
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
    }

    @MainActor private func button(beginning label: String, in app: XCUIApplication) -> XCUIElement
    {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    /// Any element VoiceOver reads as `label`, whatever its kind.
    @MainActor private func element(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
            .firstMatch
    }
}
