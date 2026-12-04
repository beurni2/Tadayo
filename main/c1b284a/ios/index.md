# main/c1b284a/ios

The `ios` workflow's evidence for `c1b284a9bae71b30cbc86841ac94b54dcaf1a440` (https://github.com/beurni2/Tadayo/actions/runs/47267504074).

- Xcode `27.2`, Swift `6.4.2`, simulator SDK `27.2`
- iOS `27.2` on `iPhone 17`: tests `failed`, with the snapshot tests
- iOS `26.5` on `iPhone 17`: tests `passed`, without the snapshot tests
- References: iOS `27.2` (the ios-version file)
- Tests: `failed`
- Odd draws: 3 in `logs/test-27.2.log`, below
- Carries the states this branch touches; 727 snapshot(s) not carried

Odd draws: each a screen whose drawing took a third draw or more (`ScreenSnapshot.settled`; the system's glass, `docs/LIMITATIONS.md`, 2026-11-14). One odd draw passes; a second, or no two draws alike, fails the test.

- `warning: ScreenSnapshot F01-error-refused: settled after 3 draws, SHA-256 ed69fa81 60a52574 60a52574; against the last draw, draw 1: 9609 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`
- `warning: ScreenSnapshot F01-friends: settled after 3 draws, SHA-256 4e8121b5 edfdb5ba edfdb5ba; against the last draw, draw 1: 9609 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`
- `warning: ScreenSnapshot F01-long-names: settled after 3 draws, SHA-256 9b0bd623 9bb11f17 9bb11f17; against the last draw, draw 1: 9609 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`

| State | Status | File | Render | Sheet | Snapshot |
|---|---|---|---|---|---|
| `F01-error-refused` | changed | `apps/ios/TadayoSnapshotTests/__Snapshots__/FriendsSnapshotTests/testF01ErrorRefused.F01-error-refused.png` | built from spec, awaiting render | [F01-error-refused.jpg](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/sheets/F01-error-refused.jpg) | [F01-error-refused.png](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/snapshots/F01-error-refused.png) |

Logs: [attachments-manifest.json](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/attachments-manifest.json), [build.log](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/build.log), [crashes-26.5.txt](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/crashes-26.5.txt), [crashes-27.2.txt](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/crashes-27.2.txt), [runner.txt](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/runner.txt), [simulators.txt](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/simulators.txt), [test-26.5.log](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/test-26.5.log), [test-27.2.log](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/test-27.2.log), [test-summary-26.5.json](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/test-summary-26.5.json), [test-summary-27.2.json](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/test-summary-27.2.json), [toolchain.txt](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/toolchain.txt), [xcodegen.txt](https://github.com/beurni2/Tadayo/blob/evidence/main/c1b284a/ios/logs/xcodegen.txt)
