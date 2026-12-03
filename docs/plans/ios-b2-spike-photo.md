# B2: Spike S2, the photo pipeline, the iPhone's half (`ios/b2-spike-photo`)

The ios lane's half of spike S2 (`docs/MILESTONES.md`, "Spikes", S2; ADR-014; ADR-024; `docs/plans/ios-b2-calendar.md` section 6, order 2). Made from `main` at `561bd8f` (#180, spike S1's ios half). Sources: spec 23 and 33; D09; ADR-014; `docs/plans/B0.md` section 4 and F9; `docs/plans/api-b2-spike-prepare.md` (the server's half, on `main` since #111); `docs/plans/ios-b2-spike-share.md` (the share extension this spike runs through); T11, T12, T52.

## 0. Where this sits, and the readings

1. **What the spike must show** (`docs/MILESTONES.md`, S2): "A 48-megapixel photo from an iPhone camera reaches the server as a JPEG of at most 4096 px with no GPS. The worker validates it and makes the renditions within the chosen Fly machine's memory, with the time measured (ADR-014)." The first sentence is this lane's: the device's conversion. The second is the api lane's: the worker's preparation on `dev`, timed by its own line (`docs/plans/api-b2-spike-prepare.md` section 6), read through `ops`.
2. **Through the share extension.** S1's build already converts a shared photo in the extension (`PhotoConversion`: ImageIO's thumbnail at 4096 on the long edge, turned upright, JPEG at 0.85, no metadata copied) and puts it at its signed upload URL. The extension is where memory is tightest (ADR-014's context: "The share extension has a small memory limit"), so it is where a 48-megapixel photo is the real question. The app's own path, the photo picker's compatible representation (ADR-014), comes with B4's composer and is not measured here.
3. **What S1's log can't yet say.** S1's log has `add` and `converted`, so the conversion's time is there. It doesn't say what came out (the pixel size, the bytes, the format), what went in (the source's pixel size and type), whether anything personal is left in the file, or how much memory the extension used. A conversion that runs out of memory ends the extension with no line at all, so the memory at Add has to be written before the conversion starts.
4. **Nothing personal in the log** (T52, and `docs/plans/B0.md` section 4: "nothing from the EXIF of S2's photo"). The log gains numbers and type names only: pixel sizes, megapixels, bytes, MiB, the source's type identifier (`public.heic`) and the names of any personal metadata found left in the converted file, never their values. The camera, the lens, the time taken and the place are never read into the log; the check reads the converted file only, after it's written.
5. **Finding the worker's line.** The api lane's line names the upload by its opaque id. The Lab's log holds no id (S1's rule), so the line is found by time: the log's run starts at its `started_at`, the Lab shows the run's start as a UTC time, and only the founder adds on `dev`. The api lane reads the line through an `ops` entry, on the founder's yes if that entry needs one.

## 1. Done when

- On the founder's iPhone, the 48-megapixel photo (`docs/plans/B0.md`, F9), shared from Photos to Tadayo and added, reaches `dev`: the Lab's log shows the source's size and type, the JPEG's size at most 4096 on its long edge, no personal metadata left, the conversion's time, and the extension's memory at Add, after converting and at its peak, against what the system allowed it.
- The api lane's worker line for that upload, read from `dev`, says `ready`, with its time and peak memory.
- The report `docs/spikes/S2-photo.md`, one page, with both halves' numbers, what failed and what B3 and B4 change because of it.

## 2. What is built

1. **`TadayoCore`** (Linux tests first, section 3): `ShareTimings` gains two optional records, so a file from S1's build still reads: `memory`, a reading at Add and one after converting (bytes in use, the process's peak so far, and what the system still allows before it ends the process), and `conversion`, what went in and what came out (the source's pixel size and type identifier, the converted file's pixel size, content type and bytes, and the names of personal metadata found left). The log prints them after the marks, in MiB and megapixels to one decimal, and the run's start as a UTC time.
2. **`apps/ios/Shared`**: `PhotoConversion.convert` gives back the facts beside the photo, and reads the converted file again for what's left: a GPS or IPTC dictionary, Apple's maker notes, Exif's times taken and digitised, its lens and body serial, TIFF's make, model, software and time. `MemoryUse` reads the process's physical footprint and its lifetime peak (`task_info`, `TASK_VM_INFO`) and what the system still allows (`os_proc_available_memory`, iOS 13 and later).
3. **`TadayoShare`**: at Add, the memory reading is written before the conversion starts; once the photo is converted, the `converted` mark, the second reading and the facts.
4. **The Lab**: nothing new; `LabShareSpike` shows the log, which now carries the new lines.
5. **Records**: S1's device steps as sent with build 10.1, kept in `docs/plans/ios-b2-spike-share-device-steps.md` (S1's plan, section 4, points to them), and S2's in this plan's section 4.

## 3. Tests written first

- `ShareTimingsTests` (`TadayoCore`, Linux): the log's new lines, in order after the marks, with MiB and megapixels to one decimal and "none" when nothing personal is left; the start as a UTC time; a file without the two records (S1's) still reads, and one with them keeps them.
- `PhotoConversionTests` (`TadayoTests`, CI): the 48-megapixel source with a place, a time and a camera gives back its own size and type, the JPEG's size and bytes, and nothing personal left; the same check run on the source names the GPS dictionary, the time taken and the camera, so the check is seen to find them.
- `MemoryUseTests` (`TadayoTests`, CI): a reading has bytes in use and a peak no lower; the simulator's allowance may read zero, so it isn't checked there.

## 4. Device steps (sent with the TestFlight build, on the founder's yes)

After S1's steps with build 10.1 (`docs/plans/ios-b2-spike-share-device-steps.md`), with the 48-megapixel photo in Photos (F9): share it from Photos to Tadayo, choose a person, Add, close at once; open the Lab's Share (S1) a minute later and copy the log; three runs, each with Tadayo swiped away first. If the sheet disappears after Add, that is the finding: copy the log all the same (its memory at Add is there). Then the api lane reads the worker's lines at the log's start times. Written in full when the build is near.

## 5. Not in this spike

The app's photo picker path (B4). Several photos in one share (B4's C04). A PNG over 20 MiB after conversion (S1's plan, section 6, R2-7): screenshots are far smaller, `createUpload` refuses one over D09's 20 MiB, and B4's composer says why; this spike records the size of what it converts, nothing more. Changing ADR-014's cap or quality.

## 6. Risks

- **The extension may be ended by the system** while converting a 48-megapixel photo, if ImageIO decodes more than the thumbnail needs. The log's memory at Add and the absence of `converted` show it; the fix would be in B4's plan (a smaller decode, or the conversion moved to the app).
- **ProRAW or other large originals.** A DNG of the same size is several times larger and slower to read; the source type in the log says which kind was shared.
- **The footprint's peak is the process's**, from its start, not the conversion's alone: the reading at Add gives the baseline, so the conversion's share is the difference.
