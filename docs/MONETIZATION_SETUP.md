---
ultron_type: guide
ultron_category: projects/dinoqueens
ultron_destination: Projects/DinoQueens
ultron_tags: [dinoqueens, monetization, admob, play-billing, release-checklist]
---

# DinoQueens - turning income on

Version 1.4.0 ships with the ad and purchase code in place, but it uses **Google's public demo ad IDs**. Demo IDs show test ads and earn nothing. Nothing below can be done from the build machine: it needs your own Google accounts.

## 1. AdMob (rewarded ads)
1. Create an AdMob account (admob.google.com) and add an Android app. Copy its **App ID** (`ca-app-pub-...~...`).
2. Create one **Rewarded** ad unit. Copy its **ad unit ID** (`ca-app-pub-.../...`).
3. In `project.godot`, section `[monetize]`, replace `admob_app_id` and `rewarded_unit_id` with those two values.
4. AdMob > Privacy & messaging: create and publish a **European regulations (GDPR) message** and a **US states message**. Without a published message the in-game consent step shows nothing and EEA/UK players get no ads.
5. AdMob > App settings: set the maximum ad content rating you want (the build already asks for G-rated ads only).
6. After the app is live on Play, link it in AdMob and add `app-ads.txt` to your developer website.
7. Never tap your own live ads. While testing, register your phone as a test device in AdMob.

## 2. Google Play (purchases)
1. Play Console needs a payments profile (merchant account).
2. Upload the 1.4.0 AAB to an internal testing track first: products can only be created once a build with the billing permission exists.
3. Monetise > Products > In-app products: create these five **exactly** with these IDs, then activate them:

| Product ID | Type in the game | Suggested price |
| --- | --- | --- |
| `pro_unlock` | one-time, kept forever | $2.99 |
| `theme_pack` | one-time, kept forever | $1.99 |
| `coins_500` | can be bought again | $0.99 |
| `coins_1500` | can be bought again | $1.99 |
| `coins_4000` | can be bought again | $3.99 |

Prices shown in the game come from Play, so you can change them in Play Console at any time without a new build.
4. Add yourself under Settings > License testing to buy without being charged.

## 3. Rebuild and test on a real phone
```bash
tools/build_android.sh
```
Checklist on the device (this has **not** been done yet): consent message appears where required; a rewarded ad loads and pays its reward (hint, continue, double coins, shop coins, streak rescue); cancelling an ad pays nothing; each product can be bought; coins arrive once; Pro and Theme Pack survive reinstall (Shop > Restore purchases); a refunded purchase is taken back.

## 4. Play Console declarations that changed
See `store/listing.md`: contains ads = yes, in-app purchases = yes, Data safety answers, advertising ID declaration, target audience 13+, and the updated privacy policy (`docs/privacy-policy.html`) must be re-published at its URL.

## Where the code lives
- `scripts/monetize.gd` - all ad and purchase logic (GDScript).
- `android_plugin/` - small Kotlin bridge to Google's SDKs; rebuild with `tools/build_plugin.sh`.
- `addons/dino_monetize/` - adds the bridge and SDKs to Android exports.
- `scripts/shop.gd` - the Shop screen.
