# ios/b2-spike-push/6a6f3a2/ios

The `ios` workflow's evidence for `6a6f3a23d64c40254b1bab1ede214285715e120e` (https://github.com/beurni2/Tadayo/actions/runs/47239878891).

- Xcode `27.2`, Swift `6.4.2`, simulator SDK `27.2`
- iOS `27.2` on `iPhone 17`: tests `passed`, with the snapshot tests
- iOS `26.5` on `iPhone 17`: tests `passed`, without the snapshot tests
- References: iOS `27.2` (the ios-version file)
- Tests: `passed`
- Odd draws: 3 in `logs/test-27.2.log`, below
- Carries the states this branch touches; 728 snapshot(s) not carried

Odd draws: each a screen whose drawing took a third draw or more (`ScreenSnapshot.settled`; the system's glass, `docs/LIMITATIONS.md`, 2026-11-14). One odd draw passes; a second, or no two draws alike, fails the test.

- `warning: ScreenSnapshot G04-change: settled after 3 draws, SHA-256 615e932d 1a9f4adb 1a9f4adb; against the last draw, draw 1: 5704 pixels in x 30 to 755, y 122 to 214, by at most 2/255`
- `warning: ScreenSnapshot F01-friends-travelling: settled after 3 draws, SHA-256 5bd46e21 17d9873d 17d9873d; against the last draw, draw 1: 9609 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`
- `warning: ScreenSnapshot F01-friends-unconfirmed: settled after 3 draws, SHA-256 0333b1fb aa11d99d aa11d99d; against the last draw, draw 1: 9609 pixels in x 118 to 668, y 1535 to 1662, by at most 17/255`

Logs: [attachments-manifest.json](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/attachments-manifest.json), [build.log](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/build.log), [crashes-26.5.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/crashes-26.5.txt), [crashes-27.2.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/crashes-27.2.txt), [runner.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/runner.txt), [simulators.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/simulators.txt), [test-26.5.log](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/test-26.5.log), [test-27.2.log](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/test-27.2.log), [test-summary-26.5.json](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/test-summary-26.5.json), [test-summary-27.2.json](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/test-summary-27.2.json), [toolchain.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/toolchain.txt), [xcodegen.txt](https://github.com/beurni2/Tadayo/blob/evidence/ios/b2-spike-push/6a6f3a2/ios/logs/xcodegen.txt)
