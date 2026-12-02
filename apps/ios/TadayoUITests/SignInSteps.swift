import Foundation
import XCTest

extension XCUIApplication {
    /// Welcome's Already here? Sign in, to A02-email: a launch with no sign-in opens on Welcome
    /// (`A01-welcome`), so each test that signs in begins here (`docs/plans/ios-b1-welcome.md`
    /// section 6), and so does one that comes back to sign-in after Leave sign-in. A02-email takes
    /// the focus as it's pushed, as A02-code does, so this waits for the keyboard too: what's typed
    /// next goes to the address.
    @MainActor func leaveWelcome(file: StaticString = #filePath, line: UInt = #line) {
        let signIn = buttons["Already here? Sign in"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 10), "Welcome", file: file, line: line)
        signIn.tap()
        XCTAssertTrue(
            textFields["Email address"].waitForExistence(timeout: 5), "A02-email", file: file,
            line: line)
        XCTAssertTrue(
            keyboards.firstMatch.waitForExistence(timeout: 5), "A02-email's keyboard", file: file,
            line: line)
    }

    /// Taps Send a code once it can send, as a person sees it enabled before tapping it. It is
    /// disabled until the model holds a plausible address (`SignInModel.canSend`), and a tap on it
    /// then does nothing. Typed into the app as keys, the address can reach the model after XCTest
    /// has gone on to the tap. Three misses #114's prints caught fit that, all on iOS 26.5 in
    /// `ApproveUITests.signedIn()`, in the first or second UI test of that pass (`main` at
    /// `891e160` and `075bda7`, `ios/b2-friends` at `d4990e1b`): the tap came 0.11 to 0.15 seconds
    /// after the typing, and 5 seconds later Send a code was enabled and idle with the whole
    /// address in the field, no failure and no code screen, nor any in the 15 seconds after. More
    /// than one reading fits them, and nothing in the log tells them apart: a tap while Send a code
    /// was still disabled, a tap the app never received, or a send whose code screen the stack
    /// didn't show (`docs/plans/ios-b1-intermittents.md`, row 4). This removes the first: it reads
    /// Send a code from a snapshot at once, waiting for it to exist only if it isn't there yet, and
    /// while it isn't enabled, reads it again every 0.2 seconds for up to 5 seconds, then taps it.
    /// Each call prints one line: whether it was enabled at the first look, how long it took if
    /// not, and what the field held just after that look, so each run says whether the wait was
    /// needed. One that never becomes enabled fails the test at the caller's line. What the test
    /// checks after the tap, the code field within 5 seconds (`codeFieldCame()`), is unchanged.
    @MainActor func sendACode(file: StaticString = #filePath, line: UInt = #line) {
        let send = buttons["Send a code"]
        var first = try? send.snapshot()
        if first == nil {
            XCTAssertTrue(send.waitForExistence(timeout: 5), "Send a code", file: file, line: line)
            first = try? send.snapshot()
        }
        let typed =
            (try? textFields["Email address"].snapshot()).map { "\($0.value ?? "nothing")" }
            ?? "not there"
        guard first?.isEnabled != true else {
            print(
                "SignInSteps: Send a code enabled at the first look, when the field held \(typed).")
            send.tap()
            return
        }
        let start = Date()
        var enabled = false
        while !enabled, Date().timeIntervalSince(start) < 5 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
            enabled = (try? send.snapshot())?.isEnabled == true
        }
        let seconds = String(format: "%.1f", Date().timeIntervalSince(start))
        let state = enabled ? "enabled" : "still not enabled"
        print(
            "SignInSteps: Send a code not enabled at the first look, when the field held "
                + "\(typed); \(state) \(seconds) s later.")
        XCTAssertTrue(enabled, "Send a code enabled", file: file, line: line)
        send.tap()
    }

    /// Whether the code screen's field came within 5 seconds of Send a code (or Return in the
    /// address), as each of these waits asked before. The stand-in services' send answers at once
    /// (`UITestLaunch.FakeAuth`); where the field came, it came within about 2 seconds, and twice
    /// on iOS 26.5 (`SignInUITests` on 2026-11-20, `ClubDetailsUITests` on 2026-11-23) it hadn't
    /// come after 5. Whether it came late or not at all, and why, the log couldn't say. So on a
    /// miss this prints what was on screen: the app's tree first, with any link's fragment hidden
    /// (T7, T52), then Send a code's state and frame and the keyboard's frame, each read from a
    /// snapshot, which throws where a query would fail the test, so a screen that changes while
    /// it's read still prints and fails at the caller's line. Then it waits 15 seconds more only
    /// to say whether the field came late, and still fails. The check is unchanged.
    @MainActor func codeFieldCame() -> Bool {
        let code = textFields["Six-digit code"]
        if code.waitForExistence(timeout: 5) { return true }
        let tree = debugDescription.replacingOccurrences(
            of: "#[A-Za-z0-9_-]+", with: "#…", options: .regularExpression)
        print("SignInSteps: no code field 5 s after the send.")
        print("SignInSteps: the app's tree:\n\(tree)")
        let send =
            (try? buttons["Send a code"].snapshot()).map {
                "enabled \($0.isEnabled), frame \($0.frame)"
            } ?? "not there"
        let keyboard = (try? keyboards.firstMatch.snapshot()).map { "frame \($0.frame)" }
        print("SignInSteps: Send a code \(send); the keyboard \(keyboard ?? "not there").")
        let late = Date()
        let came = code.waitForExistence(timeout: 15)
        let seconds = String(format: "%.1f", Date().timeIntervalSince(late))
        print(
            came
                ? "SignInSteps: the code field came \(seconds) s later."
                : "SignInSteps: still no code field \(seconds) s later.")
        return false
    }
}
