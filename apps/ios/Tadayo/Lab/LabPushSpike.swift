#if LAB
    import SwiftUI
    import TadayoCore
    import TadayoDesign
    import UIKit
    import UserNotifications

    /// Spike S4's workbench (`docs/plans/ios-b2-spike-push.md` section 3.3): the only place this
    /// build asks for notifications (T50: "when explaining day-ready alerts"), with a line that
    /// explains them above Ask for notifications, then where the push stands in plain lines, with
    /// Copy log. Those lines hold no id, no name, no token, no secret and no text of a push (T52):
    /// the registration's zone is said only as this iPhone's or another. Like the rest of the Lab
    /// it is no screen of the product: its words and layout are plain labels.
    struct LabPushSpike: View {
        let center: PushCenter
        @State private var asking = false

        var body: some View {
            let log = LabPushLog(center: center, zone: TimeZone.current.identifier)
            Form {
                Section("Notifications") {
                    Text(verbatim: LabPushLog.explanation)
                    Button("Ask for notifications") {
                        Task {
                            asking = true
                            await center.ask()
                            asking = false
                        }
                    }
                    .disabled(asking)
                }
                Section("Where it stands") {
                    ForEach(Array(log.lines.enumerated()), id: \.offset) { _, line in
                        Text(verbatim: line)
                    }
                    Button("Copy log") { UIPasteboard.general.string = log.text }
                }
            }
            .navigationTitle("Push (S4)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Read again") { Task { await center.wake() } }
            }
            .task { await center.readPermission() }
        }
    }

    /// The page's lines, from what the push centre, the registrar and the root say.
    struct LabPushLog: Equatable {
        static let explanation =
            "Tadayo tells you when a day is ready, never between 11 PM and 8 AM."

        var authorization: UNAuthorizationStatus?
        var tokenGiven = false
        var tokenRefused = false
        /// Nil with no registrar: a graph with none.
        var registration: DeviceRegistrar.Status?
        var pendingRemovals = 0
        /// This iPhone's zone now, which the registration's is compared with and never shown.
        var zone: String
        var arrival: PushCenter.Arrival?
        var opened: RootModel.PushOpened?

        init(
            authorization: UNAuthorizationStatus? = nil, tokenGiven: Bool = false,
            tokenRefused: Bool = false, registration: DeviceRegistrar.Status? = nil,
            pendingRemovals: Int = 0, zone: String, arrival: PushCenter.Arrival? = nil,
            opened: RootModel.PushOpened? = nil
        ) {
            self.authorization = authorization
            self.tokenGiven = tokenGiven
            self.tokenRefused = tokenRefused
            self.registration = registration
            self.pendingRemovals = pendingRemovals
            self.zone = zone
            self.arrival = arrival
            self.opened = opened
        }

        @MainActor init(center: PushCenter, zone: String) {
            self.init(
                authorization: center.authorization, tokenGiven: center.tokenGiven,
                tokenRefused: center.tokenRefused, registration: center.devices?.status,
                pendingRemovals: center.devices?.pendingRemovals ?? 0, zone: zone,
                arrival: center.lastArrival, opened: center.root?.pushOpened)
        }

        var text: String { lines.joined(separator: "\n") }

        var lines: [String] {
            var lines = [
                "Notifications: \(permission)", "Token: \(token)",
                "Registration: \(registered)", "Removals not ended: \(pendingRemovals).",
            ]
            guard let arrival else {
                lines.append("Last push: none in this launch.")
                return lines
            }
            let kind = arrival.namesADay ? "a day's push" : "a push this build doesn't open"
            let how =
                switch arrival.way {
                case .inTheOpenApp: "arrived in the open app"
                case .opened: "opened"
                }
            lines.append(
                "Last push: \(kind), delivered \(Self.time(arrival.deliveredAt)), \(how) "
                    + "\(Self.time(arrival.handledAt)).")
            guard arrival.way == .opened, arrival.namesADay, let opened else { return lines }
            lines.append("Its club: \(club(opened.club))")
            lines.append("Home: \(day(opened.day))")
            return lines
        }

        private var permission: String {
            switch authorization {
            case nil: "not read yet."
            case .notDetermined?: "not asked yet."
            case .denied?: "not allowed."
            case .authorized?: "allowed."
            case .provisional?: "allowed quietly (provisional)."
            case .ephemeral?: "allowed for now (ephemeral)."
            default: "a state this build doesn't know."
            }
        }

        private var token: String {
            if tokenRefused { return "iOS couldn't give one." }
            return tokenGiven ? "iOS gave one (not shown)." : "none yet."
        }

        private var registered: String {
            switch registration {
            case nil: "no registrar in this build."
            case .noSignIn?: "no sign-in."
            case .keychainUnavailable?:
                "the keychain can't be read or written yet; tried again on the next return to Tadayo."
            case .waitingForAccount?: "waiting for the account's age and name."
            case .waitingForToken?: "waiting for a token from iOS."
            case .withdrawn?:
                "notifications are off; the registration made earlier stays at the server until "
                    + "the logout."
            case .waitingForRemovals?: "waiting for an earlier sign-in's removal to end."
            case .registering?: "registering."
            case .registered(let registration)?:
                "registered \(Self.time(registration.registeredAt)) by the server's clock, "
                    + "\(registration.environment.rawValue), "
                    + (registration.timezone.lowercased() == zone.lowercased()
                        ? "in this iPhone's zone." : "in another zone than this iPhone's.")
            case .ended?: "this sign-in has ended at the server; nothing more goes for it."
            case .stopped(let failure)?: "refused (\(failure)); nothing more in this launch."
            case .retrying?: "no answer, or a busy server; tried again after a delay."
            }
        }

        private func club(_ club: RootModel.PushOpened.Club) -> String {
            switch club {
            case .waiting: "waiting for the club list."
            case .selected: "in the list, and selected."
            case .notListed: "not in the list; Home stayed as it was."
            case .notOpened: "nothing opened: no account's tabs were showing."
            }
        }

        private func day(_ day: RootModel.PushOpened.Day) -> String {
            switch day {
            case .notRead: "not read yet."
            case .thatDay: "that day, open."
            case .anotherDay: "another day of the club, open."
            case .noDay: "no day of the club open."
            }
        }

        private static func time(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = "'at' HH:mm:ss 'UTC on' d MMMM yyyy"
            return formatter.string(from: date)
        }
    }
#endif
