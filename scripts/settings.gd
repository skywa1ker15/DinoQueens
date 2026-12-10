extends Control
const UI = preload("res://scripts/ui.gd")

const PRIVACY := """DinoQueens Privacy Policy
Effective 10 December 2026

DinoQueens needs no account. The developer runs no servers and receives no personal information about you. The puzzles work offline.

Saved on your device only
- Your progress, coins, settings and streaks. Uninstalling the game deletes them.

Optional rewarded ads (Google AdMob)
- An ad plays only when you choose to watch one for a reward. There are no banners and no ads that interrupt play.
- To deliver and measure ads, Google's advertising software may collect your device's advertising ID, IP address (which shows your approximate location), and data about ad views and app performance.
- Where the law requires it, you are asked for your consent first. You can change your choice at any time under Settings > Ad privacy choices when that option applies to you.
- Ads are limited to content rated for general audiences.
- Players who own Pro are not shown ads.
- Google's policy: policies.google.com/privacy

Purchases (Google Play)
- Payments are handled entirely by Google Play. The game never sees your payment details; it only asks Google Play which items your account owns.

Permissions
- Internet and network state (ads and purchases), advertising ID (ads), Google Play billing, and vibration for optional touch feedback.

Sharing
- When you choose Share, the result image and text are handed to the app you pick. What happens next is covered by that app's own policy.

Children: DinoQueens is not directed at children under 13.

Changes: if this policy changes, the updated version will ship with the game and be posted on the store listing.

Contact: use the developer contact details shown on the DinoQueens Google Play listing."""

var app = null
var args: Dictionary = {}

func _ready() -> void:
	var v := UI.vbox(18)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	var top := UI.hbox(18)
	var back := UI.icon_button(UI.tex("back"), UI.PURPLE)
	back.pressed.connect(func() -> void: app.go("home"))
	top.add_child(back)
	var title := UI.label("Settings", 72, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(124, 10)
	top.add_child(pad)
	v.add_child(top)

	var card := UI.panel(UI.PANEL, 44, 34)
	var rows := UI.vbox(20)
	card.add_child(rows)
	for item in [["Sound effects", "sound"], ["Music", "music"], ["Vibration", "haptics"], ["Auto-mark X tiles", "auto_x"], ["Colour-blind patterns", "patterns"]]:
		rows.add_child(_toggle(item[0], item[1]))
	v.add_child(card)

	var how := UI.button("How to Play", UI.BLUE, 50, UI.tex("help"))
	how.pressed.connect(func() -> void: app.show_howto())
	v.add_child(how)
	var rate := UI.button("Rate DinoQueens", UI.GREEN, 50, UI.tex("star"))
	rate.pressed.connect(func() -> void: app.open_store())
	v.add_child(rate)
	var priv := UI.button("Privacy Policy", UI.PURPLE, 50, UI.tex("shield"))
	priv.pressed.connect(func() -> void: app.show_text("Privacy", PRIVACY))
	v.add_child(priv)
	if Monetize.privacy_options_required():
		var choices := UI.button("Ad privacy choices", UI.PURPLE, 50)
		choices.pressed.connect(func() -> void: Monetize.show_privacy_options())
		v.add_child(choices)
	var reset := UI.button("Reset Progress", UI.RED, 50)
	reset.pressed.connect(func() -> void:
		app.confirm("Reset progress?", "This erases your stars, coins, streak and unlocked dinos. It cannot be undone. Pro and the Theme Pack stay yours.", "Reset", func() -> void:
			Save.reset()
			app.go("home")))
	v.add_child(reset)
	v.add_child(UI.spacer())
	v.add_child(UI.label("DinoQueens v%s" % ProjectSettings.get_setting("application/config/version", "1.0.0"), 34, UI.CREAM, 6))

func _toggle(text: String, key: String) -> HBoxContainer:
	var h := UI.hbox(16)
	var l := UI.label(text, 46)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.add_child(l)
	var b := UI.button("", UI.GREEN, 44)
	b.custom_minimum_size = Vector2(210, 110)
	var paint := func() -> void:
		var on: bool = Save.flag(key)
		b.text = "ON" if on else "OFF"
		UI.restyle(b, UI.GREEN if on else UI.SLATE)
	paint.call()
	b.pressed.connect(func() -> void:
		Save.data[key] = not Save.flag(key)
		Save.flush()
		paint.call()
		if key == "music":
			Sfx.refresh_music())
	h.add_child(b)
	return h
