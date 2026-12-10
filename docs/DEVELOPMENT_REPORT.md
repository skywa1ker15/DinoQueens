# DinoQueens - Development and Testing Report

Current version: **1.5.1** (original dino art back on the home screen as an interactive playpen, section 11; island map and livelier gameplay, section 10; monetization and retention, section 9; animated dinos, world map and customization, section 8; restyle, section 7; rewards, section 6). Sections 1 to 5 describe the 1.0.0 release.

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

## 6. Version 1.1.0 - visual upgrade and reward system

### Visuals
| Area | Change |
| --- | --- |
| Glass UI | Panels, chips, dialogs, toasts and the bottom navigation are frosted glass: a shader swaps each panel's fill for a pre-blurred copy of the background, tinted, with a light rim and soft shadow. Dialogs dim the screen with translucent frosted glass |
| Layout | Home has a profile bar (player level, title, XP bar, coins), three reward cards (Daily Gift, Missions, Chest), primary PLAY and Daily buttons and a bottom navigation bar. The game HUD uses glass pills for title, hearts, coins, dino count and timer |
| Motion | Screens scale and fade in, buttons spring when pressed, claimable cards pulse, light motes drift over the background, placed dinos wiggle at random |
| VFX | Sparkle burst in the region colour on every placement, red screen flash plus heart shards and "-1" on a mistake, white flash, "SOLVED!" burst and confetti on a win, coin showers for rewards |
| Comic call-outs | Consecutive correct placements build a combo with pop-up bursts: NICE!, GREAT!, SUPER!, RAWR-SOME!, DINO-MITE! |
| Buddy | A dino from your team stands beside the Hint button, breathes, hops and cheers on good moves, wobbles and says "Oops!" on mistakes and dances on a win, with comic speech bubbles |
| SFX | Five new effects (coin, pop, whoosh, chest, level-up); placement pitch rises with the combo |

### Reward system
| Loop | Rule |
| --- | --- |
| Coins | Paid on every win: 10 + 2 x board size + 5 x stars + 2 x best combo (+30 for the daily). Replays of solved puzzles pay a quarter. New players start with 100 |
| Longer sessions | Each win in a row since opening the app adds 10% coins, up to +50%; a failed level resets it. A treasure chest opens every 5 solves (80 to 150 coins, a hint, sometimes a Streak Shield). A "play for 10 minutes" mission exists |
| XP and levels | Every win gives XP; each player level pays 50 coins and a hint and progresses through 8 titles from Hatchling to Dino Queen |
| Come back tomorrow | 7-day Daily Gift track (30 to 200 coins, hints, a Streak Shield on day 7). Missing a day does not reset it. Three daily missions are dealt from a pool of seven by date; finishing all three opens a bonus chest. The existing daily streak is unchanged |
| Coin sinks | Buy a hint for 40 coins when you have none; continue a failed level once for 60 coins with one heart |

Everything stays offline and free: coins cannot be bought and there are no ads. Chest contents are random but nothing is paid for, so there is no paid loot box.

### Testing for 1.1.0
- Unit tests: 1,145 checks, 0 failures (puzzle engine unchanged).
- Play test (one run): **69 checks, 0 failures**, no script errors. Log: `docs/playtest/playtest_log_1.1.0.txt`. Screenshots: `docs/playtest/v110_gameplay.jpg`, `v110_rewards.jpg`.
- New checks cover: combo tracking, coins and XP on a win, chest progress, the Daily Gift pop-up and claim, level-up, session win streak and its reset, buying a hint, Continue (once only), the missions dialog and claiming, and the rules for the gift track, missions, bonus chest, 5-solve chest, level-up reward and coin floor.
- After the play test one line was added (the win-streak label now refreshes on the fail screen). Verified by the compile check only.

### Not tested in 1.1.0
- Still never run on an Android device. The glass shader and particles ran on desktop OpenGL (same GL Compatibility renderer); performance on low-end phones is unmeasured.
- The new sounds were not listened to.
- Reward balance (coin amounts, prices) is a first guess and has had no real players.

## 7. Version 1.2.0 - restyle to the supplied art style guide

The reference screenshot was used for style only (palette, shapes, type, layout rhythm); no artwork, name or logo was taken from it.

| Element in the guide | Applied in DinoQueens |
| --- | --- |
| Deep purple / navy / teal cosmic backdrop with stars | Two generated gradient backdrops (`night` for menus and levels, `dusk` for the daily) replace the jungle and sky pictures in-game; 70 slow star particles drift over them |
| Thin-bordered translucent cards with large radii | All panels, cards, dialogs and secondary buttons are dark-violet glass with a 3 px lavender rim |
| Pastel lavender-to-sky gradient main button with dark text and a dark icon tile | One primary action per screen uses the gradient pill (PLAY / CONTINUE, NEXT LEVEL, TRY AGAIN, RESUME, CLAIM, ON toggles, current level) |
| Clean geometric sans, heavy spaced capitals for titles | Fredoka replaced by Outfit (SIL OFL): weight 600 for text, weight 800 with letter spacing for headings; cartoon text outlines removed |
| Hexagon level badge, XP numbers and bar, separate gear button | Home profile bar rebuilt the same way; Settings moved from the bottom bar to the gear |
| Two large feature cards, then a row of four small cards | Missions and Daily cards (icon tile, title, status, gold reward pill or progress bar), then Levels, Dinos, Gift, Chest |
| Lavender line icons, gold reward tags | Seven new line icons; reward amounts shown in gold pills |
| Bright candy block colours | Board palette changed to violet, blue, cyan, teal, pink, coral, amber, lavender, lime |

Kept on purpose: the dino characters, mascot, logo, the comic call-outs and coloured currency icons (coin, heart, star, flame), since they are the game's identity. The launcher icon, splash and store feature graphic still use the jungle art.

### Testing for 1.2.0
- Unit tests: 1,145 checks, 0 failures.
- Play test, first run: 66 passed, 4 failed. All four were one mistake in the test script (it looked for the home-screen gear while on the collection screen), so Settings was not exercised.
- Three small changes followed (test order fixed; coin icon on mission claim buttons kept in colour; Hint button tint changed), and the play test was run a second time to cover Settings: **70 checks, 0 failures**, no script errors. Log: `docs/playtest/playtest_log_1.2.0.txt`. Screenshots: `docs/playtest/v120_home_game.jpg`, `v120_menus.jpg`.
- Section 4 and the 1.1.0 "not tested" list still apply: nothing has run on an Android device.

## 8. Version 1.3.0 - animated dinos, world map, customization

### Dino animation
| Where | What moves |
| --- | --- |
| Every dino sprite | A vertex shader makes the sprite breathe and sway from its feet, each with its own phase and speed, so no two move in step |
| Home | The mascot idles and hops; up to three dinos from your team walk back and forth with a hopping gait, pause, turn round, and jump with a sound when tapped |
| In game | Placed dinos idle on the board (plus the existing pop-in, wiggle and win hop); the buddy idles between its cheer, wobble and dance reactions |
| Map | Your dino stands on the current level and bounces |

The art is still single still images, so this is whole-body motion. Limbs, tails and eyes do not move separately; that would need new layered artwork.

### World map (replaces the level grid)
- A scrolling trail of 150 stops through five locations: Hatchling Meadow, Fern Forest, Volcano Ridge, Crystal Cave and Sky Islands. Each has its own colour, drawn scenery (grass and flowers, pines, glowing rocks, crystals, clouds) and a banner with board size and stars earned.
- Stops show their number and stars; the current stop glows and pulses; later stops are locked. The map opens centred on the current level. Past level 150 an Endless button appears.
- **Treasure stops:** one beside every 10th level (15 in total), each paying a chest once when you pass it.
- **Events:** one per weekday, the same for everyone and fully offline. Dino Party (double coins), Brain Boost (double XP), Treasure Trail (chest every 3 wins), Coin Rush (+50% coins). Shown on the home screen, the map and the win dialog.

### Customization (the Customize screen, from the Style card)
- **Board themes:** Candy (free), Pastel (150 coins), Neon (250), Sunset (300), Jungle (300). Purchase asks for confirmation.
- **Backdrops:** "Follow the map" (each level uses its location's backdrop, the daily uses Dusk) or a fixed choice from Night, Dusk, Meadow, Forest, Volcano, Crystal Cave and Sky Islands. Location backdrops unlock when you reach that location.
- **Dinos:** the existing collection and team picker.

### Testing for 1.3.0
- Unit tests: 1,145 checks, 0 failures.
- Play test (one run): **87 checks, 0 failures**, no script errors. Log: `docs/playtest/playtest_log_1.3.0.txt`. Screenshots: `docs/playtest/v130_home_map.jpg`, `v130_map_customize.jpg`, `v130_game.jpg`.
- New checks: home walker present and jumps when tapped; idle animation attached to placed dinos; map opens with the avatar and correct locked/unlocked stops; treasure pays once; tapping a stop opens that level with its location backdrop; theme purchase with confirmation and exact coin cost; backdrop selection and override; event table validity; level-to-location mapping; locked backdrops and treasures; purchase refused without coins.
- No code changed after the play test.

### Not tested in 1.3.0
- Still never run on an Android device. Motion was checked through state and still screenshots, not watched as video.
- Walking dinos flip to face their direction of travel; the source sprites do not all face the same way, so some may walk backwards.
- Theme prices and event strengths are first guesses.

## 9. Version 1.4.0 - monetization and retention

Sections 1 to 8 describe an offline game with no ads and one permission. From 1.4.0 that is no longer true: the game contains Google's ads and billing libraries and uses the network for them.

### Income model (from the supplied monetization plan)
- **Opt-in rewarded ads only.** No banners, no interstitials, nothing that interrupts play. An ad is offered for: a free hint when hints run out, one free continue after losing all hearts, doubling a win's coins, +50 coins in the Shop (3 a day), and rescuing a lost Daily streak.
- **DinoQueens Pro** (one-time): every one of those rewards without an ad, and double Daily Gift coins.
- **Theme Pack** (one-time): all board themes plus two exclusive ones (Royal, Galaxy).
- **Coin packs**: 500, 1,500 and 4,000 coins.
- Prices are read from Google Play at run time; none is hard-coded in the game.

### How it is built
- `android_plugin/`: a 260-line Kotlin bridge written for this game (AdMob rewarded ads 24.9.0, UMP consent 3.2.0, Play Billing 8.3.0). It compiled against the real Google libraries.
- `scripts/monetize.gd`: consent, then ad loading with retry back-off; purchase, consume and acknowledge flows; ownership always follows what Google Play reports (so restore works and refunds are taken back). If the bridge is missing (desktop) or nothing is loaded, the game shows no ad offers and the Shop disables buying.
- Consent: Google's consent message runs before any ad request; Settings shows "Ad privacy choices" where the law requires it. Pro owners never trigger an ad request at start-up.
- Ad content is capped at G-rated.

### Retention additions
- **Welcome-back gift** after 2 or more days away (50 coins a day away, up to 300, plus a hint).
- **Streak rescue**: a Daily streak of 3+ days lost in the last few days can be restored once offered, by ad or 150 coins.
- **First win of the day**: +25 coins.
- **Shop button** on the home screen pulses when free coins are available.

### Testing for 1.4.0
- Unit tests: 1,145 checks, 0 failures.
- Play test (one run): **119 checks, 0 failures**, no script errors. Log: `docs/playtest/playtest_log_1.4.0.txt`. Screenshots: `docs/playtest/v140_shop_ads.jpg`, `v140_purchases_retention.jpg`.
- The 32 new checks cover: no offers and no prices when ads/store are unavailable; each rewarded placement pays exactly once; daily cap on free coins; coin pack delivery; Theme Pack and Pro delivery and "owned" state; Pro hint without ad and doubled gift; refund, pending and restore handling from a purchase list; purchases surviving Reset Progress; welcome-back gift; streak rescue; first-win bonus.
- **These checks ran on desktop with a test double in place of Google's ad and billing services** (it only exists inside the editor and is refused in exported builds). They prove the game's own logic, not Google's side.
- After the play test one product display name was changed ("Dino Queens Pro" to "DinoQueens Pro"); compile check only.
- Release files: versionCode 5, 1.4.0, min SDK 24, target SDK 36, same upload key, 16 KB aligned, AAB signature verified. The APK contains the bridge, the three Google libraries, the AdMob app ID entry and the new permissions (Internet, network state, advertising ID, billing).

### Not done / not verified in 1.4.0
- **No real ad has been shown and no real purchase made.** That needs an Android phone, an AdMob account and Play Console products. The build still uses Google's demo ad IDs, which earn nothing. Steps: `docs/MONETIZATION_SETUP.md`.
- Still never run on an Android device.
- Purchases are checked on the device only (there is no server), which is normal for a small offline game but can be bypassed on rooted phones.
- No push or local notifications; they would need another native component.
- Prices, reward sizes and caps are first guesses and should be tuned with real player data.
- "AAA" is not a claim this report can make: art is still single-image sprites and the game has had no device or player testing.

## 10. Version 1.5.0 - 3D dinos, island map, livelier gameplay

Made in answer to four pieces of feedback, using the three supplied pictures as style references only (no art was copied from them).

### Home screen: interactive 3D dinos
- The mascot picture and the 2D walkers are gone. The home screen now shows up to three real 3D dinos (the selected one in the middle on a glass pedestal, two unlocked friends beside it).
- Drag a dino to spin it; it coasts and then turns back to face you. Tap it and it jumps, squashes, waves its arms and calls out. They also breathe, blink, look around and wag their tails.
- All 11 dinos have a 3D version with their own colours and feature (crown, horns, plates, long neck, wings, helmet, headband, wizard hat, rainbow spikes, scarf and hat).
- The models are **built from simple shapes in code** (`scripts/dino3d.gd`), not sculpted model files: none exist for this game and none could be downloaded. They are a rounded toy style and do not match the 2D sprites exactly.

### World map: floating islands
- The flat coloured bands are replaced by 30 floating islands (5 stops each) with rock sides, hanging rock teeth, lit edges, ground patches and drifting clouds.
- The trail is a smooth ribbon on each island and a plank bridge across each gap. Stops are raised gold coins; the current one is brighter and pulses.
- Scenery is redrawn with light and shadow: bushes with flowers, pines, small volcanoes with lava, crystals, marble pillars.

### Gameplay
- **Eggs:** a placed dino arrives as an egg that drops, wobbles, cracks and hatches.
- **Tap a placed dino** and it bounces, says something and throws hearts.
- **Combo timer:** a bar under the combo label drains after each dino. Place the next one before it empties to keep the combo; each combo placement pays a few coins straight away. A mistake or an empty bar ends the combo.
- **Shield** (30 coins): blocks the next wrong guess on that board.
- Tiles drop in one after another when a board opens, and sink when pressed.

### UI
- Board tiles are glossy raised blocks with shine and shadow.
- Buttons are raised keys with a dark lower lip that flattens when pressed; panels have deeper shadows.
- Hint and Shield sit side by side under the combo bar.

### Testing for 1.5.0
- Unit tests: 1,145 checks, 0 failures.
- Play test (one run): **130 checks: 129 passed, 1 failed.** Log: `docs/playtest/playtest_log_1.5.0.txt`. Screenshots: `docs/playtest/v150_home_game.jpg`, `v150_map.jpg`.
- The one failure, "a placed dino starts as an egg", was a mistake in the check: it compared the hidden dino's size with exactly zero, and the engine stores zero as 0.00001. The egg itself worked (next check, "the egg hatches into the dino", passed, and the egg is in the screenshot). The check was corrected; the play test was **not** run again.
- New checks cover: 3D dinos present, tap makes one jump, drag spins without counting as a tap, 30 islands with 150 stops, egg then hatch, combo timer start, combo bonus coins, combo ending when time runs out, tapping a placed dino, shield purchase, shield absorbing one mistake only.
- **Changed after the play test:** the screenshots showed plank bridges drawn one stop too late (inside islands instead of across the gaps). This was a one-line fix in the map drawing, confirmed by rendering the map alone (`docs/playtest/v150_map_bridges_fixed.jpg`), not by a second play test.
- During development the 3D models, the map and the board were also rendered on their own a few times to look at them. These were single-screen pictures, not play-throughs.

### Not done / not verified in 1.5.0
- Still never run on an Android device. 3D on the home screen costs more than 2D; it should be fine on any phone from the last several years, but frame rate is unmeasured.
- Motion (eggs, jumps, spinning) was checked through game state and still pictures, not watched as video.
- In-game dinos, the map avatar and the buddy are still the 2D sprites; only the home screen is 3D.
- Store screenshots in `store/screenshots/` still show the older look.
- Combo time, combo coins and the shield price are first guesses.

## 11. Version 1.5.1 - original dinos, interactive playpen

The code-built 3D dinos from 1.5.0 were rejected on looks and have been removed (`scripts/dino3d.gd` deleted). The home screen uses the original dino art again, with more to do (`scripts/playpen.gd`):
- The selected dino stands large in the middle; up to two other unlocked dinos wander beside it.
- **Tap** a dino: it jumps and calls out.
- **Pick it up and let go:** it follows your finger, then flies off with the speed of your flick, spins, bounces off the edges and the ground, and lands on its feet.
- **Tap the ground:** a berry drops (up to three). The nearest dino runs over, eats it, and does a happy double hop with hearts.
- Ground shadows shrink as a dino rises. A one-line tip shows until the first interaction.

Everything else from section 10 (island map, eggs, combo timer, shield, glossy tiles, raised buttons) is unchanged. The statements in section 10 about 3D dinos no longer apply.

### Testing for 1.5.1
- Unit tests: 1,145 checks, 0 failures.
- Play test (one run): **134 checks, 0 failures**, no script errors. Log: `docs/playtest/playtest_log_1.5.1.txt`. This run also covered the two things corrected after the 1.5.0 play test (egg check, bridge position).
- New checks: playpen present; tap makes a dino jump; a dino can be picked up; letting go tosses it; it lands upright; tapping the ground drops a berry; the dino runs to it and eats it.
- One single-screen picture of the home screen was rendered before the play test to look at it (`docs/playtest/v151_home_playpen.jpg`).
- No code changed after the play test.

### Not verified
- Still never run on an Android device; the feel of dragging and flicking with a real finger is untested.
- The dino sprites do not all face the same way, so some walk or run backwards.

