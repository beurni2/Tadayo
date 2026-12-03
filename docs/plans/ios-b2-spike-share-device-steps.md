<!-- As sent to the founder at 12:08 UTC on 2026-12-03 with TestFlight build 10.1 (uploaded 12:07 UTC, from `main` at `561bd8f`, #180), for spike S1's device run (`docs/plans/ios-b2-spike-share.md` section 4). One sentence differs: where the sent text named build 9.1's list by the file sent on December 2, this copy points to that list in the repository. -->

# Tadayo build 10.1: spike S1's device checks (sharing a photo to Tadayo)

Build 10.1 adds the share extension's test: from Photos or TikTok, Share, then Tadayo, opens a plain test sheet ("Share (S1)") that adds one photo, with an optional caption, to a person's next day on `dev`. It isn't the real composer (that's B4); it measures how fast the sheet shows the right person and date, and whether a photo keeps uploading after the sheet closes. It points at `dev` and still has the Lab tab.

Do these after build 9.1's parts A to C (`docs/plans/ios-b2-device-checks.md`): your club formed and days chosen, so people in it have a next day. If you haven't done them yet, they work the same on 10.1, which has everything 9.1 has. Tick or cross each line and send the list back with the logs you copy. Parts A to D take about 20 minutes; E can wait.

**How to get it.** Open TestFlight. Build 10.1 appears under Tadayo 10 to 30 minutes after I say it's uploaded; tap Install. If it doesn't appear, open App Store Connect, then Tadayo, TestFlight, and add build 10.1 to your internal testing group. It replaces 9.1; your accounts and club stay, since they're on `dev`. It expires on March 3, 2027.

**Before you start.** Open Tadayo signed in as yourself, open the Friends tab once (that writes the list the share sheet reads), then go to the Home Screen.

**The log.** Each share writes its timings: in Tadayo, the Lab tab, **Spikes** at the top left, then **Share (S1)**. "Last run" starts "S1 share run, v1, from launch" (a fresh start of the share sheet) or "from view_did_load" (one the system kept from a share just before). The line to read is `first_frame`, the milliseconds until the people and dates were on screen; the target is under 500. **Copy log** copies it to paste into your reply. It holds only step names and times.

## A. How fast the sheet shows the right day (from Photos)

1. In Photos, open any photo, tap Share, then **Tadayo** (if it's not in the row, tap More and turn it on).
2. The sheet shows your club's name and each person with the exact date of their next day ("Friday, December 4"), yours marked "your own day". They match what Friends shows.
3. Tap **Close** without adding. In Tadayo: Lab, Spikes, Share (S1). Note `first_frame` and whether it says "from launch".
4. Do 1 to 3 six times in all, with a minute or more between some of them, so there are three "from launch" and three "from view_did_load" if the system gives them.

## B. Add a photo, close at once

5. In Photos, share a photo to Tadayo. Choose a person, type a short caption, and tap **Add for …** (it names the person, the day and the date).
6. As soon as the line under it says "Not added yet: adding to … It carries on if you close this.", tap **Close**. Nothing says Added before the add is committed.
7. Wait a minute, then open Tadayo: Lab, Spikes, Share (S1). "Last run" ends with `added`, and "Adds not added" says None. Copy log.

## C. From TikTok (a link: shown, not added)

8. In TikTok, open a video, tap Share, then **Tadayo** (under More if needed). The sheet says "A link from www.tiktok.com. Links can’t be added in this build." and Add can't be tapped.
9. Close. In the Lab's Share (S1), note `first_frame`. Do 8 and 9 three times.

## D. The upload carries on without the sheet, or waits

10. Share a photo, choose a person and tap Add. Right after the line says "Not added yet: adding to …", turn on Airplane Mode (Control Center), then tap Close.
11. Wait a minute, turn Airplane Mode off, and don't open Tadayo for two minutes.
12. Open Tadayo: Lab, Spikes, Share (S1). The add is either Added (the log ends with `added`, perhaps marked "(app)": the upload went on and Tadayo finished it), or listed under "Adds not added" with "Not added yet to …: no answer from Tadayo. It tries again when Tadayo next opens."; then go to the Home Screen and back, tap **Read again**, and it should be gone. Copy log either way.
13. With Airplane Mode on from the start, share a photo: the people and dates show from the last Friends read, then the line says "Tadayo can’t be reached. Close this and share again." and Add can't be tapped. Close, and turn Airplane Mode off.

## E. A day that opened first (can wait)

14. Do 10, but leave Airplane Mode on until that person's day has opened (Home shows the day itself at its 7 AM on `dev`'s clock, which runs ahead of real time). Turn it off and open Tadayo: Lab, Spikes, Share (S1). "Adds not added" shows "Not added to …: that day has opened. The photo and caption are kept; …’s next day is …". Tap **Remove**. It was never added to the next day by itself.

Push stays off in this build (spike S4 is its own).
