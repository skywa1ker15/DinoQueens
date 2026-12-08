extends Control
const UI = preload("res://scripts/ui.gd")

const PRIVACY := """DinoQueens Privacy Policy
Effective 8 December 2026

DinoQueens is an offline puzzle game. It does not collect, store, transmit or sell any personal information.

- No account or sign-up is needed.
- The game makes no network connections and contains no advertising or analytics software.
- Your progress, settings and streaks are saved only on your device. Uninstalling the game deletes them.
- The only permission used is vibration, for optional touch feedback.
- When you choose Share, the result image and text are handed to the app you pick. What happens next is covered by that app's own policy.

Children: the game is suitable for all ages and collects no data from anyone.

Changes: if this policy ever changes, the updated version will ship with the game and be posted on the store listing.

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
	var reset := UI.button("Reset Progress", UI.RED, 50)
	reset.pressed.connect(func() -> void:
		app.confirm("Reset progress?", "This erases your stars, streak and unlocked dinos. It cannot be undone.", "Reset", func() -> void:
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
