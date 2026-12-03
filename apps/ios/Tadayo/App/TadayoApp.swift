import SwiftUI
import TadayoCore
import TadayoDesign

/// The app's entry point: sign-in and the profile route by the session and the account
/// (`RootModel`). Hosting a test bundle, it builds nothing and shows the canvas.
@main
struct TadayoApp: App {
    @UIApplicationDelegateAdaptor(TadayoAppDelegate.self) private var delegate
    @State private var launch = AppLaunch.make()

    var body: some Scene {
        WindowGroup {
            #if LAB
                // Spike S6: the Lab records what kind of link opened the app, never the link.
                RootView(launch: launch).labLinkReceipts()
            #else
                RootView(launch: launch)
            #endif
        }
    }
}

struct RootView: View {
    let launch: AppLaunch
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        switch launch {
        case .live(let graph):
            RoutedView(root: graph.root)
                .task {
                    // Spike S4: a push tapped before the graph was made opens once the root
                    // starts, and the permission is read (`PushCenter`).
                    PushCenter.shared.configure(root: graph.root, devices: graph.devices)
                    await graph.root.start()
                    // Spike S1: the adds the share extension left (`ShareFinisher`).
                    await ShareFinisher.shared.finishAll()
                }
                .onChange(of: scenePhase) { _, new in
                    // Spike S4: back in the app, the removals past their delay and a changed
                    // zone go, and the permission is read again (a change in Settings).
                    guard new == .active else { return }
                    graph.devices?.woke()
                    Task { await PushCenter.shared.readPermission() }
                }
        case .inert, .unconfigured:
            Palette.canvas.ignoresSafeArea()
        }
    }
}

/// The screen for each route. While the keychain is read for a session, the canvas alone, as
/// Tadayo's launch screen shows it (its colour is `LaunchBackground`, canvas's two values, in
/// `project.yml`), so a launch with no sign-in goes straight to sign-in with nothing said. Once a
/// sign-in is found, and while Leave sign-in runs, the canvas with an indicator over what is
/// going on (`RootWait`: `global-launch`, `global-leaving`). A failure says what failed, with
/// Retry (`RootFailure`). The tabs show the club list for the account.
struct RoutedView: View {
    let root: RootModel
    @Environment(\.scenePhase) private var scenePhase
    /// Whether the app went to the background since Home was last read on coming back: only a
    /// return from there reads Home again, not Control Center or a system sheet over the app.
    @State private var leftTheApp = false

    var body: some View {
        switch root.route {
        case .signIn:
            if let signIn = root.signIn { SignInFlow(model: signIn) }
        case .confirmAge:
            if let profile = root.profile {
                AgeScreen(model: profile, leave: { await root.leave() })
            }
        case .profile:
            if let profile = root.profile {
                ProfileScreen(model: profile, leave: { await root.leave() })
            }
        case .failed(let failure):
            RootFailure(kind: .account(failure), retry: { await root.retry() })
        case .leaveFailed:
            RootFailure(kind: .leave, retry: { await root.retry() })
        case .signInNotKept:
            RootFailure(kind: .keep, retry: { await root.retry() })
        case .tabs:
            TabsView(
                clubs: root.clubs, selected: root.selectedClub, home: root.home,
                accepted: root.acceptedInvitations, name: root.account?.displayName ?? "",
                retry: { await root.retry() }, retryHome: { await root.loadHome() },
                select: { await root.select($0) }, details: { root.clubDetails() },
                createClub: { root.createClub() }, arrival: { root.arrivalCreate() },
                invitations: { root.invitations(for: $0) },
                proposedRoster: { root.proposedRoster(of: $0) },
                linkEntry: { root.linkEntry() }, invitation: root.invitation,
                openAccepted: { await root.openAccepted($0) },
                closeInvitation: { root.closeInvitation() }, dayPicker: { root.dayPicker() },
                refreshHome: { await root.refreshHome() }, clubWeek: { root.clubWeek($0) },
                weekPicker: { root.dayPicker(from: $0) }, friends: { root.friends() },
                pickerRoster: { root.addRoster() }, logOut: { await root.leave() }
            )
            .onChange(of: scenePhase) { _, new in
                // Back in the app from the background: Home is read again, keeping what shows
                // until it answers (`RootModel.refreshHome`; T1), and the adds the share
                // extension left are run on (spike S1). While the app only stays inactive, its
                // timer still reads Home at the opening and the close.
                switch new {
                case .background:
                    leftTheApp = true
                case .active where leftTheApp:
                    leftTheApp = false
                    Task { await root.refreshHome() }
                    Task { await ShareFinisher.shared.finishAll() }
                default:
                    break
                }
            }
        case .starting:
            Palette.canvas.ignoresSafeArea()
        case .reading:
            RootWait(kind: .loading)
        case .leaving:
            RootWait(kind: .leaving)
        }
    }
}
