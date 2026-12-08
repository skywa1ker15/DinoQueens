# DinoQueens 1.0.0 - Development and Testing Report

Date: 8 December 2026 · Engine: Godot 4.7.1 (GDScript, GL Compatibility) · Package: `io.github.skywa1ker15.dinoqueens`

## 1. What was built

| Area | Delivered |
| --- | --- |
| Core rules | One dino per row, column and colour region; no touching, including diagonals |
| Controls | Tap = X, drag = paint/erase X, double-tap = place dino, auto-X ripple, 3 hearts |
| Content | 150 shipped levels (30x 5x5, 25x 6x6, 25x 7x7, 40x 8x8, 30x 9x9), ordered by measured difficulty; endless generated 9x9 levels after 150 |
| Daily puzzle | Generated on-device from `hash("YYYYMMDD")`; 7x7 to 9x9 depending on weekday; identical for every player; cached for the day |
| Level quality gate | Exact solver proves a single solution; a deduction solver proves no guessing is needed and scores difficulty |
| Retention | Daily streak, Streak Shields (earned every 7 days, max 2), hints earned by play, 11 collectible dinos unlocked by stars, streaks and dailies |
| Feedback | Spring pop on placement, row/column sweep, staggered X pop-in, red flash and shake on mistakes, confetti and dino hop on win, 9 synthesised sound effects, music loop, haptics |
| Accessibility | Colour-blind pattern mode, touch targets above 48 dp, toggles for sound, music, vibration and auto-X |
| Sharing | 1080x1350 result card plus caption through the Android share sheet |
| Compliance | Target API 36, min API 24, edge-to-edge with safe-area insets, back-button handling, in-app privacy policy, single normal permission (`VIBRATE`), no network access |
| Store kit | Listing text, 512 icon, adaptive and monochrome launcher icons, feature graphic, 6 phone screenshots, privacy policy page |

Art comes from the three supplied images: the dinos, mascot and logo are cut from the style sheet, and the jungle and sky pictures are the backgrounds. UI icons, audio and levels were made for this project. The font is Fredoka (SIL OFL).

## 2. Decisions that differ from the planning documents

| Plan said | Shipped | Why |
| --- | --- | --- |
| Rewarded ads, $2.99 Pro unlock, $1.99 skin packs | No ads and no purchases in 1.0.0; hints and skins are earned by playing | Ads and billing need your AdMob app ID and Play Console product IDs. Shipping without them also keeps the "offline, zero data collected" promise true |
| Zero permissions | `VIBRATE` | Needed for the haptics the UX research asks for. It is a normal permission with no prompt and no Data safety impact |
| APK under 20 MB | APK 61.5 MB (two CPU architectures); AAB 61.5 MB, from which Play serves one architecture per device | Godot 4's stock Android runtime is about 25 MB per architecture. Getting lower needs a custom-compiled engine |
| Native in-app review prompt | A "rate us" dialog that opens the Play listing, shown once after a 5-day streak | The native review sheet needs the Play Core library |
| Mystery "?" cells, 10x10 and 12x12 boards | Not included | Scale-phase items in the plan |

## 3. Testing

### Automated logic tests (`tools/test_puzzle.gd`)
1,145 checks, 0 failures. Covers 185 generated puzzles across 5x5 to 9x9 (unique solution, valid answer, connected regions, deterministic regeneration, save/load round trip), 31 consecutive daily puzzles, detection of an ambiguous board and rejection of corrupt level data. Re-run after the final code change: still 1,145 / 0.

Generation time on this machine: 9x9 averages 114 ms, worst case 367 ms. Phones will be slower, so generation runs on a background thread behind a loading message.

### Shipped level check
All 150 levels in `data/levels.json` reload with exactly one solution.

### Play test (one run, after the build)
One automated play-through of the real UI at 1080x1920, driven by synthetic touches (`tools/playtest.gd`), on Linux with software OpenGL. **43 checks, 0 failures.** Full log: `docs/playtest/playtest_log.txt`. Screenshots: `docs/playtest/pt0.png` to `pt2.png`.

Covered: first-run tutorial; tap, slow second tap, drag-mark and drag-erase; correct placement and auto-X; free refusal of a ruled-out tile; heart loss on a wrong guess; pause via back button with timer stopped; win flow, stars and unlock of the next level; leaving and resuming a level; hints and the 2-star cap; three mistakes leading to the fail screen and a clean retry; a 9x9 board in colour-blind mode; on-device daily generation and its determinism; streak recording; share card rendering; levels, collection, settings and privacy screens; streak and Streak Shield rules; save-file round trip.

### After the play test
Two changes were made and the build was repeated, with no second play test:
1. Share caption said "1 Days"; it now says "1 Day". Verified by the compile check and unit tests only.
2. The APK now compresses its native libraries (159 MB down to 61.5 MB). Packaging only.

### Build verification

| Check | Result |
| --- | --- |
| Package / version | `io.github.skywa1ker15.dinoqueens`, 1.0.0 (code 1) |
| SDK levels | min 24, target 36, compile 36 |
| Permissions | `android.permission.VIBRATE` only |
| Architectures | arm64-v8a, armeabi-v7a |
| APK signature | Verified (v2), upload key SHA-256 `883f19f4...09c9bd88` |
| AAB signature | `jar verified` |
| 16 KB page size | zipalign check passes; arm64 library segments aligned to 0x4000 |
| Level data packaged | `levels.json` present in APK and AAB |

## 4. Not tested

- **The APK has not been run on an Android device or emulator.** This environment has no hardware virtualisation, so the play test exercised the same project in the Linux build of the engine. Install the APK on a phone before uploading.
- **Share sheet on Android.** The card image is rendered and verified; the hand-off to Android uses Godot's Java bridge and Godot's built-in FileProvider and has never executed.
- **Vibration, display cut-out insets and the Android back gesture** only run on a device.
- **Audio by ear.** The effects and music are generated from code and were never listened to.

## 5. Before you publish

1. Sideload `DinoQueens-1.0.0.apk` and check the items in section 4.
2. Keep `dinoqueens-upload.keystore` and its password somewhere safe. They are not in the repository. Enrol in Play App Signing when you upload the AAB.
3. Host `docs/privacy-policy.html` (GitHub Pages needs a public repository or a paid plan) and paste the URL into Play Console.
4. Fill in the listing from `store/listing.md`, including Data safety (no data collected), content rating and "no ads".
5. New personal developer accounts must run a closed test with 12 testers for 14 days before production access.
6. Confirm the package name is the one you want. It cannot be changed after the first upload.
