# api/b2-log-value-types/9828a00/ios

The `ios` workflow's evidence for `9828a0000bdefff05cf3b532f4820979602ea9d6` (https://github.com/beurni2/Tadayo/actions/runs/46913326775).

- Xcode `27.2`, Swift `6.4.2`, simulator SDK `27.2`
- iOS `27.2` on `iPhone 17`: tests `failed`, with the snapshot tests
- iOS `26.5` on `iPhone 17`: tests `passed`, without the snapshot tests
- References: iOS `27.2` (the ios-version file)
- Tests: `failed`
- Odd draws: 1 in `logs/test-27.2.log`, below
- Carries the states this branch touches; 718 snapshot(s) not carried

Odd draws: each a screen whose drawing took a third draw or more (`ScreenSnapshot.settled`; the system's glass, `docs/LIMITATIONS.md`, 2026-11-14). One odd draw passes; a second, or no two draws alike, fails the test.

- `warning: ScreenSnapshot F01-error-refused: settled after 3 draws, SHA-256 60a52574 ed69fa81 ed69fa81; against the last draw, draw 1: 9609 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`

| State | Status | File | Render | Sheet | Snapshot |
|---|---|---|---|---|---|
| `G04-change` | changed | `apps/ios/TadayoSnapshotTests/__Snapshots__/DayPickerSnapshotTests/testG04Change.G04-change.png` | design/reference/screens/G04-change.png | [G04-change.jpg](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/sheets/G04-change.jpg) | [G04-change.png](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/snapshots/G04-change.png) |

Logs: [attachments-manifest.json](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/attachments-manifest.json), [build.log](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/build.log), [crashes-26.5.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/crashes-26.5.txt), [crashes-27.2.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/crashes-27.2.txt), [runner.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/runner.txt), [simulators.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/simulators.txt), [test-26.5.log](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/test-26.5.log), [test-27.2.log](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/test-27.2.log), [test-summary-26.5.json](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/test-summary-26.5.json), [test-summary-27.2.json](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/test-summary-27.2.json), [toolchain.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/toolchain.txt), [xcodegen.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-value-types/9828a00/ios/logs/xcodegen.txt)
