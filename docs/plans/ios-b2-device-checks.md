# Tadayo build 9.1: B2's device checks (the club calendar)

Build 9.1 is the first build with the club calendar: forming a club with a second person, choosing days, Home's next day, the club's week, Friends and + Add. It points at `dev` and still has the Lab tab.

Tick or cross each line and send the list back, with a word on anything that felt wrong. A screen recording helps for anything odd. Parts A to E take about 30 minutes; F to H can wait for another day.

**How to get it.** Open TestFlight on your iPhone. Build 9.1 appears under Tadayo once Apple has processed it, usually 10 to 30 minutes after I say it's uploaded. Tap Install. If it doesn't appear, open App Store Connect, then Tadayo, TestFlight, and add build 9.1 to your internal testing group (or turn on automatic distribution for that group).

**What you need.** Two accounts, each with an email address you can read: yours, and a second one. Best on two iPhones, each with build 9.1. With one iPhone, do the second person's steps after Lab tab, Log out, then log out again and sign back in as yourself; where a step says "both phones", compare by switching back.

**Dates.** `dev`'s clock runs ahead of real time, so the dates may be a day or so later than you expect. Compare the two phones with each other, not with the calendar.

**If a code doesn't arrive** within a minute or two, stop there and tell me: sign-in email on `dev` may need a setting.

**The share sheet.** Tadayo is listed in the share sheet, but in this build sharing to it closes at once and adds nothing. The share extension comes with spike S1, in a later build.

## A. Form a club (first phone: you)

1. Open Tadayo. If you're signed in from an earlier build, open the Lab tab and tap Log out. On Welcome, tap **Create a club**, sign in with your address and the six-digit code, and go through the age, name and photo screens.
2. On "Your people, together.", type a club name and tap **Continue to invitations**.
3. On "Invite your people", tap **Create an invitation**. For the person's name, type the exact name the second account will use as its own name. Tap **Create link and share**, and send the link to the second phone (Messages is fine).
4. Home on your phone says "Waiting for club confirmation".

## B. Join it (second phone)

5. On the second phone, tap the link in Messages. Tadayo should open on the invitation. If Safari opens instead, copy the link, open Tadayo, tap **I have an invite**, tap Paste, then **Continue**.
6. Sign in with the second address and code, and go through the age, name and photo screens. The invitation shows "Join" and your club's name, with its people.
7. Tap **Accept this roster**. Either the club opens on Home, or "Your acceptance is saved." shows: tap Done.
8. If it was "Your acceptance is saved." (most likely when the second account's name differs from the name in step 3), your phone's Home asks you to "Review the updated members": tap it, then **Approve roster**.
9. Both phones now show the club as started, with "The club's days" and **Choose your days** (or Choose your day) on Home. If one of them hasn't changed yet, go to the Home Screen and back into Tadayo: Home is read again when you come back.

## C. Choose days, and a contested day

10. On both phones, tap **Choose your days**. Each person chooses as many days as the screen asks.
11. Contested day: on both phones, choose the same day before confirming. Each phone should mark it **Contested** and not let you confirm it. On one phone, choose a different day instead; on the other phone the day stops being contested (if it doesn't change, tap Not now, go to the Home Screen and back into Tadayo, and open Choose your days again).
12. On both phones, confirm. Each says "Your days are confirmed." (or "Your day is confirmed.") with when the first one starts. Tap Done.
13. Both phones' Homes show **Next up**: the same person and the same exact date and time on both, with a countdown.

## D. The club's week

14. On Home, tap **Club details**, then **Schedule**. "The club's week" shows each person's day.
15. Tap your own row anywhere, including the gap before its chevron. The picker opens read-only. Tap Back: you're on the week again.
16. Tap **View local times**. "Times in your time zone" lists each day's opening. Tap Done.

## E. Friends and + Add

17. Tap the **Friends** tab. Each person with a date shows it. Tap a row: the upcoming day opens, titled with the person's weekday ("Your Monday" on your own). Tap Back: Friends is as it was.
18. On Home, tap **See captions**: the same upcoming day opens, with its header and no captions yet (captions come in a later stage).
19. On Friends, tap **See schedule**: the club's week opens. Back.
20. From each tab (Home, Friends, Memories), tap **+ Add** at the top. "Add a drop" opens over that tab, with Private draft, Open my drafts, your club, and its people with their dates. Tap Cancel: you're back on that tab as it was. Open it again and swipe it down: the same.
21. In + Add, tap the club's name (it says "Choose a club" under it). The club switcher opens. If you have another club, choose it: + Add shows that club's people. A club where nobody has a date yet shows only Private draft and Open my drafts.

## F. Another time zone (can wait)

22. Settings, General, Date & Time: turn off Set Automatically, and choose a time zone a few hours away (London, say).
23. Back in Tadayo: Home's Next up, each Friends row and each + Add row shows your date and time first, then the club's. Club details, Schedule, View local times lists the times in your new zone. Anything that still shows only the club's time?
24. Settings, General, Date & Time: turn Set Automatically back on.

## G. VoiceOver (can wait)

25. Turn on VoiceOver (Settings, Accessibility, VoiceOver, or triple-click the side button if you've set that up).
26. On Home, swipe to Next up: VoiceOver reads the person and the exact target date.
27. On Friends, each dated row is read whole, with a hint like "Open captions for Nina's Saturday." A person with no date is read by name alone, with no hint, and double-tapping does nothing.
28. In + Add, each dated row is read whole, hinted "Choose this person and date."; a person with no date by name alone.
29. Turn VoiceOver off.

## H. Largest text (can wait)

30. Settings, Accessibility, Display & Text Size, Larger Text: turn on Larger Accessibility Sizes and drag to the largest.
31. In Club details, Schedule, View local times, scroll the dates up under Done: they stay readable and Done's glass stays clear of them. Look at Home, Friends and + Add too: anything cut off or overlapping?
32. Put the text size back.

Nothing here sends a notification to anyone.
