extends Control
const UI = preload("res://scripts/ui.gd")

var app = null
var args: Dictionary = {}

func _ready() -> void:
	var v := UI.vbox(22)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)

	var chips := UI.hbox(18)
	chips.add_child(UI.chip("star", str(Save.total_stars())))
	chips.add_child(UI.chip("flame", str(Save.current_streak())))
	chips.add_child(UI.chip("bulb", str(Save.geti("hints"))))
	if Save.geti("freezes") > 0:
		chips.add_child(UI.chip("shield", str(Save.geti("freezes"))))
	v.add_child(chips)

	var logo := UI.image(load("res://assets/ui/logo.png"), 100)
	logo.custom_minimum_size = Vector2(0, 400)
	v.add_child(logo)

	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stage)
	var mascot := UI.image(load("res://assets/ui/mascot.png"), 100)
	mascot.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(mascot)
	var bob := create_tween().set_loops()
	bob.tween_property(mascot, "position:y", -22.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bob.tween_property(mascot, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var level: int = Save.geti("unlocked")
	var play := UI.button("PLAY   Level %d" % level, UI.GREEN, 68, UI.tex("play"))
	play.custom_minimum_size.y = 180
	play.pressed.connect(func() -> void: app.go("game", {"mode": "level", "level": level}))
	v.add_child(play)

	var done := Save.daily_done_today()
	var daily_text := ("Daily solved in %s" % UI.fmt_time(Save.geti("daily_time"))) if done else ("Daily Puzzle  %s" % Save.today_label())
	var daily := UI.button(daily_text, UI.BLUE, 52, UI.tex("check" if done else "calendar"))
	daily.custom_minimum_size.y = 150
	daily.pressed.connect(func() -> void: app.go("game", {"mode": "daily"}))
	v.add_child(daily)

	var row := UI.hbox(18)
	for item in [["Levels", "star", UI.ORANGE, "levels"], ["Dinos", "dino", UI.PURPLE, "skins"], ["Settings", "gear", UI.SLATE, "settings"]]:
		var b := UI.button(item[0], item[2], 38, UI.tex(item[1]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 76)
		b.custom_minimum_size.y = 190
		var target: String = item[3]
		b.pressed.connect(func() -> void: app.go(target))
		row.add_child(b)
	v.add_child(row)

	if args.get("ask_rate", false) and not Save.flag("rate_asked") and Save.geti("best_streak") >= 5:
		app.ask_rating.call_deferred()
