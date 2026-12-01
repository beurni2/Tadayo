#if DEBUG
    import Foundation
    import TadayoCore

    extension UITestLaunch {
        /// The calendar for `firstDays`: Sunday people in its first days (spec 05, G04), with no
        /// day open or coming (`no_days`) and the week's open activation proposal, which Ben
        /// still chooses in, Monday suggested and held by Ben alone, every other weekday available
        /// and held by the member the server names to a caller still choosing (FQ48). So Home
        /// asks Ben to choose (`H01-confirm-days`), Friends' rows have no dates
        /// (`F01-friends-first-days`), Memories says the first memories are ahead
        /// (`M01-first-days`), and the club's week shows "Choose your day" over the days nobody
        /// has confirmed. It chooses and confirms nothing: a test that taps a day gets the
        /// network failure. Its clock is `NoDaysCalendar`'s. A test seam, not product.
        struct FirstDaysCalendar: CalendarService {
            private static let sunday = ClubRef(
                id: "club_sunday", name: "Sunday people", timezone: "America/New_York",
                myMembershipID: "mem_ben")
            private static let others: [(name: String, day: Weekday)] = [
                ("Maya", .tuesday), ("Alex", .wednesday), ("Sam", .thursday), ("Debby", .friday),
                ("Nina", .saturday),
            ]

            private func clock() -> ServerClock {
                ServerClock(serverNow: Date(timeIntervalSince1970: 1_794_840_060), receivedAt: .now)
            }

            private func club(_ clubID: String) throws(APIFailure) -> ClubRef {
                guard clubID == Self.sunday.id else { throw .notFound }
                return Self.sunday
            }

            /// Monday, Ben's suggestion, held by Ben alone; then each other member's weekday.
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
                return ScheduleProposal(
                    id: "prop_sunday", version: 1, reason: .activation, daysPerMember: 1,
                    slots: [monday] + rest, myDays: [.monday], myState: .choosing, state: .open)
            }

            func home(of clubID: String) async throws(APIFailure) -> ClubHome {
                ClubHome(
                    serverClock: clock(), club: try club(clubID),
                    clubToday: LocalDate(year: 2026, month: 11, day: 16)!,
                    mode: .noDays(recentDays: []))
            }

            func clubSchedule(of clubID: String) async throws(APIFailure) -> ClubSchedule {
                ClubSchedule(
                    week: ClubWeek(serverClock: clock(), club: try club(clubID), assignments: []),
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
