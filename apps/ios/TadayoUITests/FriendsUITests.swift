import XCTest

/// The club's week and Nina's Saturday as Friends, Club details and Home push them (`TabsView`), on
/// the stand-in services' first days (`UITestLaunch.firstDays`: Sunday people has started, Ben
/// still chooses a day and Nina's Saturday is coming, `UITestLaunch.FirstDaysCalendar`):
/// - Friends' rows with no date are names alone, and its See schedule pushes the week over the
///   tab, with the tab bar hidden; the week's Choose your day pushes the day picker; Back returns
///   to the week, loaded, and Back again to the tab as it was. Club details' Schedule does the
///   same (`docs/plans/ios-b2-friends.md` section 7; #175's round 2, finding 4). The week reads
///   again as Back shows it (`ClubWeekDestination`'s task, `ClubWeekModel.refresh`, tested in
///   `ClubWeekModelTests`); the read is quiet, so nothing here can tell it from the week kept.
/// - Home's See captions and Nina's row on Friends each push Nina's Saturday, its own date, by
///   the occurrence's id (T4; `TabsView.openUpcoming(_:on:)`, `UpcomingDayScreen`), and Back
///   returns to the tab as it was (#177's round 2, finding S4).
/// - The header's + Add opens the picker over the tab (C01, `AddPicker`): Private draft, Open my
///   drafts, the club, Nina's dated row a button and the members with no day names alone, never
///   choosable (T49); Cancel closes it on the tab it was opened from
///   (`docs/plans/ios-b2-add-picker.md` section 6).
final class FriendsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor func testFriendsSeeScheduleOpensTheWeekAndItsPicker() {
        let app = signedIn()
        app.tabBars.buttons["Friends"].tap()
        XCTAssertTrue(app.staticTexts["Choose who it’s for."].waitForExistence(timeout: 5))
        // The first days: each member with no day by name alone, with nothing to tap (T49);
        // Nina's row, dated, is `testHomesSeeCaptionsAndNinasRowOpenNinasSaturday`'s.
        XCTAssertTrue(element("Ben, you", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("Debby", in: app).exists)
        XCTAssertFalse(button(beginning: "Ben, you", in: app).exists, "Ben's row isn't a button")
        XCTAssertFalse(button(beginning: "Debby", in: app).exists, "Debby's row isn't a button")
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

    @MainActor func testHomesSeeCaptionsAndNinasRowOpenNinasSaturday() {
        let app = signedIn()
        let seeCaptions = app.buttons["See captions"]
        XCTAssertTrue(seeCaptions.waitForExistence(timeout: 10), "Home waiting for Nina's day")

        seeCaptions.tap()
        walkNinasSaturday(app)
        XCTAssertTrue(eventually { shows(seeCaptions) && tabBarShows(app) }, "Home as it was")
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)

        app.tabBars.buttons["Friends"].tap()
        let nina = button(beginning: "Nina.", in: app)
        XCTAssertTrue(nina.waitForExistence(timeout: 5), "Nina's row, dated, a button")
        nina.tap()
        walkNinasSaturday(app)
        XCTAssertTrue(eventually { shows(nina) && tabBarShows(app) }, "Friends as it was")
        XCTAssertTrue(app.tabBars.buttons["Friends"].isSelected)
        XCTAssertTrue(element("Ben, you", in: app).exists)
    }

    @MainActor func testAddOffersTheDatedMembersAndCancelReturnsToTheTab() {
        let app = signedIn()
        let seeCaptions = app.buttons["See captions"]
        XCTAssertTrue(seeCaptions.waitForExistence(timeout: 10), "Home waiting for Nina's day")

        app.buttons["+ Add"].tap()
        XCTAssertTrue(app.navigationBars["Add a drop"].waitForExistence(timeout: 5), "the picker")
        XCTAssertTrue(app.staticTexts["Who is it for?"].exists)
        XCTAssertTrue(app.buttons["Private draft"].exists)
        XCTAssertTrue(app.buttons["Open my drafts"].exists)
        XCTAssertTrue(
            app.buttons["Sunday people"].waitForExistence(timeout: 10),
            "the club panel, once the picker's own read of the roster has answered")
        // Nina's Saturday, by its date, the one row to choose; Ben and Debby, with no day, by
        // name alone with nothing to tap (handoff 12's frame 18; T49).
        XCTAssertTrue(button(beginning: "Nina.", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("Ben, you", in: app).exists)
        XCTAssertTrue(element("Debby", in: app).exists)
        XCTAssertFalse(button(beginning: "Ben, you", in: app).exists, "Ben's row isn't a button")
        XCTAssertFalse(button(beginning: "Debby", in: app).exists, "Debby's row isn't a button")

        app.navigationBars["Add a drop"].buttons["Cancel"].tap()
        XCTAssertTrue(
            eventually { !app.navigationBars["Add a drop"].exists }, "the picker closed")
        XCTAssertTrue(eventually { shows(seeCaptions) && tabBarShows(app) }, "Home as it was")
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
    }

    // MARK: Helpers

    /// From Nina's Saturday as it's pushed: its title, its own date (21 November, in whichever
    /// order the phone's region writes it) and Add for Nina on the pushed screen, the tab bar
    /// hidden; Back closes it. Home holds an Add for Nina and its own date line too, and Friends
    /// Nina's dated row, so each is looked for where a tap reaches it.
    @MainActor private func walkNinasSaturday(
        _ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let bar = app.navigationBars["Nina’s Saturday"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "Nina's Saturday", file: file, line: line)
        XCTAssertTrue(
            eventually { anyShows(labelled: ["November", "21"], in: app) }, "21 November",
            file: file, line: line)
        XCTAssertTrue(
            eventually { anyShows(labelled: ["Add for Nina"], in: app) }, "Add for Nina",
            file: file, line: line)
        XCTAssertTrue(
            eventually { !tabBarShows(app) }, "the tab bar hidden", file: file, line: line)

        back(in: app)
        XCTAssertTrue(eventually { !bar.exists }, "Nina's Saturday closed", file: file, line: line)
    }

    /// Whether any element whose label holds each of `parts` is on screen where a tap reaches it.
    @MainActor private func anyShows(labelled parts: [String], in app: XCUIApplication) -> Bool {
        let each = parts.map { NSPredicate(format: "label CONTAINS %@", $0) }
        let all = NSCompoundPredicate(andPredicateWithSubpredicates: each)
        return app.descendants(matching: .any).matching(all).allElementsBoundByIndex
            .contains { $0.isHittable }
    }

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
