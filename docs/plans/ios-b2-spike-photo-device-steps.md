<!-- As sent to the founder at 21:27 UTC on 2026-12-03 with TestFlight build 11.1 (`ios-release` 47203613446, uploaded at 21:26 UTC, from `main` at `c2240a4`, #181), for spike S2's device run (`docs/plans/ios-b2-spike-photo.md` section 4). The text is the sent text, unchanged. -->

# Tadayo build 11.1: spike S2's device checks (a 48-megapixel photo through the share sheet)

Build 11.1 has everything 10.1 has. Its share log now also shows the share sheet's memory and the photo's sizes, so we can see whether a 48-megapixel photo converts within the share sheet's memory and comes out as a JPEG of at most 4096 pixels with nothing personal left in it. S1's steps for build 10.1 work the same on this build. These steps don't depend on them, so you can do either first.

**You need** the 48-megapixel photo in Photos, taken with the camera's 48-megapixel setting on, or AirDropped from an iPhone that takes them (AirDrop sends the original).

**Each run** (three in all):

1. Swipe **Photos** away in the app switcher (not Tadayo), then wait two minutes, so the share sheet starts afresh.
2. In Photos, open the 48-megapixel photo, tap **Share**, then **Tadayo**. Choose **You**, or a different person each run: a friend's day only takes two photos from you, so a third would be refused. Leave the caption empty, tap **Add**, wait 10 seconds, then close the sheet.
3. Keep the phone unlocked until you've copied the log, because the share can't write to its log while the phone is locked. In Tadayo, open the **Lab** tab, then **Spikes** at the top left, then **Share (S1)**. Tap **Copy log** under "Last run" and paste it in a note.

Send me the three logs. If a log's first line says "from view_did_load" instead of "from launch", the phone kept the share sheet from the run before, so please do one more run.

**If the sheet disappears after Add**, that is a finding in itself: copy the log anyway. Its memory at Add and the photo's size are written before the conversion starts.

**What the log holds:** step names and times, then lines for memory, "shared:" (the photo's size and type) and "converted to" (the JPEG's size, which should be at most 4096 on its long edge, and "personal metadata left: none"). It holds no name, caption or id. Of what the photo carries, it shows only the photo's size and type.

The build expires on 2027-03-03, 90 days after upload. If it doesn't show in TestFlight, add build 11.1 to the internal tester group in App Store Connect.
