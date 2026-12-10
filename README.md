# DinoQueens

A cozy, mascot-driven queens logic puzzle for Android, built with Godot 4.7 (GDScript, 2D, GL Compatibility renderer).

Place one dino in every row, column and colour region; dinos may never touch, even diagonally.

## Features
- 150 shipped levels (5x5 to 9x9), every one unique-solution and solvable by deduction; endless generated levels afterwards
- Daily puzzle generated on-device from the date (`hash("YYYYMMDD")`), identical for every player, no server
- Tap to mark X, drag to mark many, double-tap to place; auto-X propagation; 3 hearts; hints
- Streaks with Streak Shields, 11 collectible dinos, colour-blind pattern mode, share card
- Dark cosmic glass UI (Outfit font, gradient primary button, line icons), combo call-outs, a reacting buddy dino, particle effects
- Rewards: coins, XP levels and titles, 7-day Daily Gift, daily missions, treasure chests, session win-streak bonus
- Animated dinos (idle shader, walking dinos on home), scrolling world map with five locations, treasure stops and weekday events
- Customize screen: board colour themes, backdrops, dino team
- Plays offline. Income: opt-in rewarded ads (AdMob) and Google Play purchases (Pro, Theme Pack, coin packs); no banners or forced ads. Setup steps: `docs/MONETIZATION_SETUP.md`

## Layout
| Path | Purpose |
| --- | --- |
| `scripts/puzzle.gd` | Generator, exact uniqueness solver, deduction-based difficulty rating |
| `scripts/board.gd` | Board rendering and touch handling |
| `scripts/game.gd`, `home.gd`, `levels.gd`, `skins.gd`, `settings.gd`, `main.gd` | Screens and app shell |
| `scripts/save.gd`, `sfx.gd`, `share.gd`, `ui.gd` | Persistence and rewards, audio/haptics, share sheet, styling and glass shader |
| `scripts/fx.gd`, `buddy.gd`, `anim.gd` | One-shot effects, the companion dino, dino idle shader and walkers |
| `scripts/levels.gd`, `skins.gd` | World map and Customize screens |
| `data/levels.json` | Shipped levels (built by `tools/gen_levels.gd`) |
| `tools/` | Asset, style (`build_style.py`), audio and level builders, unit tests, automated play test, Android build script |
| `art_source/` | Original artwork the sprites and backgrounds are cut from |
| `store/` | Play listing text and graphics |
| `docs/` | Privacy policy page (GitHub Pages) and development report |

## Commands
```bash
godot --headless --path . --script tools/test_puzzle.gd   # unit tests
```
```bash
godot --headless --path . --script tools/gen_levels.gd    # rebuild data/levels.json
```
```bash
godot --path . --resolution 1080x1920 -- --playtest       # automated play-through with screenshots
```
```bash
tools/build_android.sh                                    # signed APK + AAB into build/
```
The Android build needs the upload keystore in `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. The keystore is never committed.

## Licences
- Game code and generated audio: project owner.
- Outfit font: SIL Open Font License (`assets/fonts/OFL-Outfit.txt`).
- Godot Engine: MIT.
