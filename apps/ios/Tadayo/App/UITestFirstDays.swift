#if DEBUG
    import Foundation
    import TadayoCore

    extension UITestLaunch {
        /// The calendar for `firstDays`: Sunday people in its first days (spec 05, G04), with no
        /// day open and the week's open activation proposal, which Ben still chooses in, Monday
        /// suggested and held by Ben alone, Saturday Nina's, confirmed, and every other weekday
        /// available and held by the member the server names to a caller still choosing (FQ48).
        /// So Home waits for Nina's Saturday (`H01-waiting`), as the server's Home does while a
        /// day is coming, Friends shows it as the one member's row with a date among rows by name
        /// alone (`F01-friends-first-days`' form; `TwoClubs` answers the members), each opening it
        /// by its id, Memories says the first memories are ahead (`M01-first-days`), and the
        /// club's week shows Nina's Saturday and "Choose your day" over the days nobody has
        /// confirmed. It chooses and confirms nothing: a test that taps a day gets the network
        /// failure. Its clock is `NoDaysCalendar`'s. A test seam, not product.
        struct FirstDaysCalendar: CalendarService {
            private static let sunday = ClubRef(
                id: "club_sunday", name: "Sunday people", timezone: "America/New_York",
                myMembershipID: "mem_ben")
            private static let others: [(name: String, day: Weekday)] = [
                ("Maya", .tuesday), ("Alex", .wednesday), ("Sam", .thursday), ("Debby", .friday),
            ]
            private static let nina = Person(
                membershipID: "mem_nina", displayName: "Nina", avatarVersion: nil)

            /// The server's time on these first days: 9:41 AM on Monday 16 November 2026 in New
            /// York.
            static let serverNow = Date(timeIntervalSince1970: 1_794_840_060)

            /// Nina's next day, the week's one confirmed day: Saturday 21 November 2026, opening
            /// at 7 AM in New York and closing at 1 AM, which Friends' row opens by its id (T4).
            static let ninasSaturday = Occurrence(
                id: "occ_nina_2026-11-21", clubID: sunday.id, star: nina,
                localDate: LocalDate(year: 2026, month: 11, day: 21)!,
                revealAt: Date(timeIntervalSince1970: 1_795_262_400),
                closeAt: Date(timeIntervalSince1970: 1_795_327_200), phase: .collecting)

            private func clock() -> ServerClock {
                ServerClock(serverNow: Self.serverNow, receivedAt: .now)
            }

            private func club(_ clubID: String) throws(APIFailure) -> ClubRef {
                guard clubID == Self.sunday.id else { throw .notFound }
                return Self.sunday
            }

            /// Monday, Ben's suggestion, held by Ben alone; then each other member's weekday, and
            /// Nina's Saturday, taken.
            private static var proposal: ScheduleProposal {
                let monday = ScheduleSlot(
                    weekday: .monday, state: .yours, owner: nil, holders: [], heldBy: nil,
                    firstDate: nil, suggested: true)
                let rest = others.map {
                    ScheduleSlot(
                        weekday: $0.day, state: .available, owner: nil, holders: [],
                        heldBy: Person(
                            membershipID: "mem_\($0.name.lowercased())", displayName: $0.name,
                            avatarVersion: nil),
                        firstDate: nil, suggested: false)
                }
                let saturday = ScheduleSlot(
                    weekday: .saturday, state: .taken, owner: nina, holders: [], heldBy: nil,
                    firstDate: nil, suggested: false)
                return ScheduleProposal(
                    id: "prop_sunday", version: 1, reason: .activation, daysPerMember: 1,
                    slots: [monday] + rest + [saturday], myDays: [.monday], myState: .choosing,
                    state: .open)
            }

            func home(of clubID: String) async throws(APIFailure) -> ClubHome {
                ClubHome(
                    serverClock: clock(), club: try club(clubID),
                    clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                    mode: .waiting(next: Self.ninasSaturday, recentDays: []))
            }

            func clubSchedule(of clubID: String) async throws(APIFailure) -> ClubSchedule {
                ClubSchedule(
                    week: ClubWeek(
                        serverClock: clock(), club: try club(clubID),
                        assignments: [WeekdayAssignment(weekday: .saturday, person: Self.nina)]),
                    proposal: Self.proposal)
            }

            func choose(
                _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int,
                key: IdempotencyKey
            ) async throws(APIFailure) -> ScheduleProposal { throw .network }

            func confirm(
                _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int,
                key: IdempotencyKey
            ) async throws(APIFailure) -> ScheduleProposal { throw .network }
        }
    }
#endif
