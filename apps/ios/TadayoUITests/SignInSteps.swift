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
    /// has gone on to the tap: in both misses #114's prints caught (iOS 26.5, `main` at `075bda7`
    /// and `ios/b2-friends` at `d4990e1b`), the tap came 0.15 seconds after the typing, and 5
    /// seconds later Send a code was enabled and idle with the whole address in the field, no
    /// failure and no code screen, nor any in the 15 seconds after. One reading fits that: a tap
    /// on Send a code while it was still disabled. (Another, a send whose code screen the stack
    /// didn't show, is what `codeFieldCame()`'s second tap tells apart.) So this waits up to 5
    /// seconds for it to be enabled, read from a snapshot every 0.2 seconds, then taps it; when it
    /// wasn't enabled at the first look, it prints how long that took and what the field held at
    /// the first look, so a run says whether it happened. One that never becomes enabled fails
    /// the test at the caller's line. What the test checks after the tap, the code field within 5
    /// seconds (`codeFieldCame()`), is unchanged.
    @MainActor func sendACode(file: StaticString = #filePath, line: UInt = #line) {
        let send = buttons["Send a code"]
        XCTAssertTrue(send.waitForExistence(timeout: 5), "Send a code", file: file, line: line)
        if (try? send.snapshot())?.isEnabled != true {
            let typed =
                (try? textFields["Email address"].snapshot()).map { "\($0.value ?? "nothing")" }
                ?? "not there"
            let start = Date()
            var enabled = false
            while !enabled, Date().timeIntervalSince(start) < 5 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.2))
                enabled = (try? send.snapshot())?.isEnabled == true
            }
            let seconds = String(format: "%.1f", Date().timeIntervalSince(start))
            let state = enabled ? "enabled" : "still not enabled"
            print(
                "SignInSteps: Send a code \(state) \(seconds) s after the first look, when the "
                    + "field held \(typed).")
            XCTAssertTrue(enabled, "Send a code enabled", file: file, line: line)
        }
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
    /// to say whether the field came late, and still fails. The check is unchanged. Where the
    /// field still hasn't come and Send a code is enabled, it taps Send a code once more and
    /// says whether the field came within 5 seconds of that: a tap that was lost would send now,
    /// and a code screen the stack didn't show after a send that went through wouldn't (the two
    /// readings left of the misses #114's prints caught: `docs/plans/ios-b1-intermittents.md`,
    /// row 4).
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
        if !came, (try? buttons["Send a code"].snapshot())?.isEnabled == true {
            buttons["Send a code"].tap()
            let again = code.waitForExistence(timeout: 5)
            print(
                again
                    ? "SignInSteps: the code field came after a second tap on Send a code."
                    : "SignInSteps: still no code field 5 s after a second tap on Send a code.")
        }
        return false
    }
}
