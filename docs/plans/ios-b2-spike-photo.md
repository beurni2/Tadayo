# B2: Spike S2, the photo pipeline, the iPhone's half (`ios/b2-spike-photo`)

The ios lane's half of spike S2 (`docs/MILESTONES.md`, "Spikes", S2; ADR-014; ADR-024; `docs/plans/ios-b2-calendar.md` section 6, order 2). Made from `main` at `561bd8f` (#180, spike S1's ios half). Sources: spec 23 and 33; D09; ADR-014; `docs/plans/B0.md` section 4 and F9; `docs/plans/api-b2-spike-prepare.md` (the server's half, on `main` since #111); `docs/plans/ios-b2-spike-share.md` (the share extension this spike runs through); T11, T12, T52.

## 0. Where this sits, and the readings

1. **What the spike must show** (`docs/MILESTONES.md`, S2): "A 48-megapixel photo from an iPhone camera reaches the server as a JPEG of at most 4096 px with no GPS. The worker validates it and makes the renditions within the chosen Fly machine's memory, with the time measured (ADR-014)." The first sentence is this lane's: the device's conversion. The second is the api lane's: the worker's preparation on `dev`, timed by its own line (`docs/plans/api-b2-spike-prepare.md` section 6), read through `ops`.
2. **Through the share extension.** S1's build already converts a shared photo in the extension (`PhotoConversion`: ImageIO's thumbnail at 4096 on the long edge, turned upright, JPEG at 0.85, no metadata copied) and puts it at its signed upload URL. The extension is where memory is tightest (ADR-014's context: "The share extension has a small memory limit"), so it is where a 48-megapixel photo is the real question. The app's own path, the photo picker's compatible representation (ADR-014), comes with B4's composer and is not measured here.
3. **What S1's log can't yet say.** S1's log has `add` and `converted`, so the conversion's time is there. It doesn't say what came out (the pixel size, the bytes, the format), what went in (the source's pixel size and type), whether anything personal is left in the file, or how much memory the extension used. A conversion that runs out of memory ends the extension with no line at all, so the memory at Add has to be written before the conversion starts.
4. **Nothing personal in the log** (T52, and `docs/plans/B0.md` section 4: "nothing from the EXIF of S2's photo"). The log gains numbers and type names only: pixel sizes, megapixels, bytes, MiB, the source's type identifier (`public.heic`) and the names of any metadata found in the converted file beyond what ImageIO writes of its own (its ImageIO key or XMP tag, such as `{GPS}` or `{TIFF}.Make`), never their values. The camera, the lens, the time taken and the place are never read into the log; the check reads the converted file only, after it's written.
5. **Finding the worker's line.** The api lane's line names the upload by its opaque id. The Lab's log holds no id (S1's rule), so the line is found by time: the log's run starts at its `started_at`, the Lab shows the run's start as a UTC time, and only the founder adds on `dev`. The api lane reads the line through an `ops` entry, on the founder's yes if that entry needs one.

## 1. Done when

- On the founder's iPhone, the 48-megapixel photo (`docs/plans/B0.md`, F9), shared from Photos to Tadayo and added, reaches `dev`: the Lab's log shows the source's size and type, the JPEG's size at most 4096 on its long edge, no personal metadata left, the conversion's time, and the extension's memory at Add, after converting and at its peak while converting, against what the system allowed it.
- The api lane's worker line for that upload, read from `dev`, says `ready`, with its time and peak memory.
- The report `docs/spikes/S2-photo.md`, one page, with both halves' numbers, what failed and what B3 and B4 change because of it.

## 2. What is built

1. **`TadayoCore`** (Linux tests first, section 3): `ShareTimings` gains three optional records, so a file from S1's build still reads: `memory`, a reading at Add and one after converting (bytes in use, the process's peak so far, after converting the most read while converting, and what the system still allows before it ends the process); `original`, the photo shared (its pixel size and type identifier, from its header, written before the conversion starts); and `conversion`, what came out (the converted file's pixel size, content type and bytes, and the names of any metadata left). The log prints them after the marks, in MiB and megapixels to one decimal, and the run's start as a UTC time. `PeakSampler` reads a value at once and then every 10 ms on a thread of its own until it's stopped, and gives the most it read: the process's own peak (`ledger_phys_footprint_peak`) is its lifetime's, which an earlier share in a process the system kept may have set.
2. **`apps/ios/Shared`**: `PhotoConversion.convert(_:into:opened:)` gives the source's size and type to `opened` before the thumbnail is made, and the converted photo's pixel size beside it. `metadataLeft(in:)` reads the converted file again and names, by an allowlist, anything beyond what ImageIO writes of its own (sizes, colour, orientation, resolution, JFIF's and PNG's own fields): a dictionary not on the list whole (`{GPS}`, `{IPTC}`, `{MakerApple}`, `{ExifAux}`), a key not on the list by its dictionary (`{Exif}.DateTimeOriginal`, `{TIFF}.Make`, `{TIFF}.HostComputer`), and an XMP tag by its prefix (`XMP xmp:CreatorTool`), except Exif's and TIFF's allowed fields mirrored there; `not checked` when the file can't be read. `MemoryUse` reads the process's physical footprint and its lifetime peak (`task_info`, `TASK_VM_INFO`) and what the system still allows (`os_proc_available_memory`, iOS 13 and later), and the footprint alone for the sampler.
3. **`TadayoShare`**: at Add, the memory reading is written before the conversion starts, then the photo's size and type from the thread the photo is read on, and the sampler runs while it converts; once the photo is converted, the `converted` mark, the second reading with the sampled peak, then the check for metadata left and what came out, after the mark, so the conversion's time holds the conversion alone.
4. **The Lab**: nothing new; `LabShareSpike` shows the log, which now carries the new lines.
5. **Records**: S1's device steps as sent with build 10.1, kept in `docs/plans/ios-b2-spike-share-device-steps.md` (S1's plan, section 4, points to them), and S2's in this plan's section 4.

## 3. Tests written first

- `ShareTimingsTests` (`TadayoCore`, Linux): the log's new lines, in order after the marks, with MiB and megapixels to one decimal and "none" when nothing is left; the start as a UTC time; a run the system ended while converting shows the reading at Add and the photo shared, and no `converted`; a file without the new records (S1's) still reads, and one with them keeps them, the sampled peak only where it was read.
- `PeakSamplerTests` (`TadayoCore`, Linux): a rise that fell before the end is the most; the first reading is taken at once and the last at the end; no reading gives none; reading stops at the end. The waits suspend, never block a thread.
- `PhotoConversionTests` (`TadayoTests`, CI): the 48-megapixel source with a place, a time and a camera gives its own size and type before converting, and the JPEG's size and bytes with nothing left; the same check run on the source names `{GPS}`, `{Exif}.DateTimeOriginal`, `{TIFF}.Make` and `{TIFF}.Model`, so the check is seen to find them; a PNG likewise; a file that isn't an image reads `not checked`.
- `MemoryUseTests` (`TadayoTests`, CI): 64 MiB of random bytes written raise the footprint by at least 48 MiB, with the peak no lower; a sampler around 64 MiB held and given back keeps the rise; the task's port is given back after each reading. The simulator's allowance reads zero, so it's checked only on the device.

## 4. Device steps (sent with the TestFlight build, on the founder's yes)

After S1's steps with build 10.1 (`docs/plans/ios-b2-spike-share-device-steps.md`), or before them if the founder prefers: they don't depend on each other. On the build made from `main` after this merges, with the 48-megapixel photo in Photos (F9):

1. Swipe Tadayo away in the app switcher, and wait a minute, so the share extension starts afresh.
2. In Photos, open the 48-megapixel photo, tap Share, then Tadayo. Choose a person with a next day, leave the caption empty, and tap Add. Leave the sheet open for 10 seconds, then close it.
3. Keep the phone unlocked until the log is copied: while it's locked, the share can't write its times to the log (its file is protected then). Open Tadayo: Lab, Spikes, Share (S1), and tap **Copy log** under "Last run". Paste it in a note. After the marks, the log now says the extension's memory and the photo's sizes and type, never anything read from the photo itself.
4. Do 1 to 3 three times, then send the three logs.

If the sheet disappears after Add, that is the finding: copy the log all the same. Its memory at Add and the photo shared are written before the conversion starts, and no `converted` line follows.

**How the logs are read.** "shared:" is the original's size and type (`public.heic`, or `com.adobe.raw-image` for ProRAW). "converted to" must be at most 4096 on its long edge, `image/jpeg`, with "personal metadata left: none". The conversion's time is `converted` less `add`. "at most while converting" is the conversion's own peak, read every 10 ms; less the reading at Add's "in use", it is what the conversion took. "at most so far" is the process's since it started, which is an earlier share's when the log's first line says `from view_did_load` (the system kept the extension's process), so it's read only for runs `from launch`. "more allowed" at Add, against the conversion's share, is the headroom. The api lane reads the worker's lines on `dev` at each log's start time.

## 5. Not in this spike

The app's photo picker path (B4). Several photos in one share (B4's C04). A PNG over 20 MiB after conversion (S1's plan, section 6, R2-7): screenshots are far smaller, `createUpload` refuses one over D09's 20 MiB, and B4's composer says why; this spike records the size of what it converts, nothing more. Changing ADR-014's cap or quality.

## 6. Risks

- **The extension may be ended by the system** while converting a 48-megapixel photo, if ImageIO decodes more than the thumbnail needs. The log's memory at Add and the absence of `converted` show it; the fix would be in B4's plan (a smaller decode, or the conversion moved to the app).
- **ProRAW or other large originals.** A DNG of the same size is several times larger and slower to read; the source type in the log says which kind was shared.
- **The footprint's peak is the process's**, from its start, not the conversion's alone, and a process the system kept from an earlier share carries that share's: the sampler's peak while converting is the conversion's, and the reading at Add is its baseline. A rise shorter than 10 ms between two readings can be missed; a decode's buffers last far longer.
