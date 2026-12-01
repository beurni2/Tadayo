# api/b2-log-repeated-key/e4ad1f4/ios

The `ios` workflow's evidence for `e4ad1f4685fe92a79425cd85f9dc8b0e7a582f99` (https://github.com/beurni2/Tadayo/actions/runs/46700265312).

- Xcode `27.2`, Swift `6.4.2`, simulator SDK `27.2`
- iOS `27.2` on `iPhone 17`: tests `passed`, with the snapshot tests
- iOS `26.5` on `iPhone 17`: tests `failed`, without the snapshot tests
- References: iOS `27.2` (the ios-version file)
- Tests: `failed`
- Odd draws: 3 in `logs/test-27.2.log`, below
- Carries the states this branch touches; 691 snapshot(s) not carried

Odd draws: each a screen whose drawing took a third draw or more (`ScreenSnapshot.settled`; the system's glass, `docs/LIMITATIONS.md`, 2026-11-14). One odd draw passes; a second, or no two draws alike, fails the test.

- `warning: ScreenSnapshot G04-confirm-taken-end-xl: settled after 4 draws, SHA-256 0a7a7382 3743cbcd 0a7a7382 0a7a7382; against the last draw, draw 2: 10782 pixels in x 30 to 755, y 122 to 212, by at most 11/255`
- `warning: ScreenSnapshot G04-conflict-end-xl: settled after 4 draws, SHA-256 a6d4f3ca 811076a3 a6d4f3ca a6d4f3ca; against the last draw, draw 2: 13489 pixels in x 30 to 756, y 122 to 213, by at most 17/255`
- `warning: ScreenSnapshot G04-two-days-dark: settled after 3 draws, SHA-256 f875d525 b18afd87 b18afd87; against the last draw, draw 1: 10188 pixels in x 30 to 754, y 123 to 212, by at most 2/255`

Logs: [attachments-manifest.json](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/attachments-manifest.json), [build.log](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/build.log), [crashes-26.5.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/crashes-26.5.txt), [crashes-27.2.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/crashes-27.2.txt), [runner.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/runner.txt), [simulators.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/simulators.txt), [test-26.5.log](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/test-26.5.log), [test-27.2.log](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/test-27.2.log), [test-summary-26.5.json](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/test-summary-26.5.json), [test-summary-27.2.json](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/test-summary-27.2.json), [toolchain.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/toolchain.txt), [xcodegen.txt](https://github.com/beurni2/Tadayo/blob/evidence/api/b2-log-repeated-key/e4ad1f4/ios/logs/xcodegen.txt)
