# ios/b2-home-no-days-past/6483279/ios

The `ios` workflow's evidence for `6483279cd0b4a29e118e7f4faa7bd5a643bc6ff5` (https://github.com/beurni2/Tadayo/actions/runs/46248559237).

- Xcode `27.2`, Swift `6.4.2`, simulator SDK `27.2`
- iOS `27.2` on `iPhone 17`: tests `passed`, with the snapshot tests
- iOS `26.5` on `iPhone 17`: tests `passed`, without the snapshot tests
- References: iOS `27.2` (the ios-version file)
- Tests: `passed`
- Odd draws: 3 in `logs/test-27.2.log`, below
- Carries the states this branch touches; 583 snapshot(s) not carried

Odd draws: each a screen whose drawing took a third draw or more (`ScreenSnapshot.settled`; the system's glass, `docs/LIMITATIONS.md`, 2026-11-14). One odd draw passes; a second, or no two draws alike, fails the test.

- `warning: ScreenSnapshot F01-access-lost: settled after 3 draws, SHA-256 a540dde9 0c6fd1c6 0c6fd1c6; against the last draw, draw 1: 9455 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`
- `warning: ScreenSnapshot H01-access-lost: settled after 3 draws, SHA-256 cc6ff385 10f27cd6 10f27cd6; against the last draw, draw 1: 9038 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`
- `warning: ScreenSnapshot M01-access-lost: settled after 3 draws, SHA-256 b51e7d01 438f2ce3 438f2ce3; against the last draw, draw 1: 9175 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`

| State | Status | File | Render | Sheet | Snapshot |
|---|---|---|---|---|---|
| `H01-no-days-past-dark` | committed | `apps/ios/TadayoSnapshotTests/__Snapshots__/TabsSnapshotTests/testH01NoDaysPast.H01-no-days-past-dark.png` | no render of its own: judged against book p26 (design/reference/INVENTORY.md) | [H01-no-days-past-dark.jpg](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/sheets/H01-no-days-past-dark.jpg) | [H01-no-days-past-dark.png](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/snapshots/H01-no-days-past-dark.png) |
| `H01-no-days-past-xl` | committed | `apps/ios/TadayoSnapshotTests/__Snapshots__/TabsSnapshotTests/testH01NoDaysPast.H01-no-days-past-xl.png` | no render of its own: judged against book p26 (design/reference/INVENTORY.md) | [H01-no-days-past-xl.jpg](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/sheets/H01-no-days-past-xl.jpg) | [H01-no-days-past-xl.png](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/snapshots/H01-no-days-past-xl.png) |
| `H01-no-days-past` | committed | `apps/ios/TadayoSnapshotTests/__Snapshots__/TabsSnapshotTests/testH01NoDaysPast.H01-no-days-past.png` | built from spec, awaiting render | [H01-no-days-past.jpg](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/sheets/H01-no-days-past.jpg) | [H01-no-days-past.png](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/snapshots/H01-no-days-past.png) |

Logs: [attachments-manifest.json](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/attachments-manifest.json), [build.log](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/build.log), [crashes-26.5.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/crashes-26.5.txt), [crashes-27.2.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/crashes-27.2.txt), [runner.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/runner.txt), [simulators.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/simulators.txt), [test-26.5.log](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/test-26.5.log), [test-27.2.log](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/test-27.2.log), [test-summary-26.5.json](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/test-summary-26.5.json), [test-summary-27.2.json](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/test-summary-27.2.json), [toolchain.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/toolchain.txt), [xcodegen.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-home-no-days-past/6483279/ios/logs/xcodegen.txt)
