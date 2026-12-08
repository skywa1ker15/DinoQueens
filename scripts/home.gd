extends Control
const UI = preload("res://scripts/ui.gd")
const FX = preload("res://scripts/fx.gd")

var app = null
var args: Dictionary = {}

func _ready() -> void:
	var v := UI.vbox(18)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)

	# ---- profile bar: level badge, title, XP progress, coins
	var info: Array = Save.level_info()
	var bar := UI.panel(UI.PANEL, 52, 18)
	var bh := UI.hbox(18)
	var badge := UI.panel(UI.GOLD, 56, 0)
	badge.custom_minimum_size = Vector2(112, 112)
	badge.add_child(UI.label(str(info[0]), 60, UI.INK))
	bh.add_child(badge)
	var mid := UI.vbox(8)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := UI.label("Level %d  %s" % [info[0], Save.title()], 38)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mid.add_child(title)
	mid.add_child(UI.bar(float(info[1]), float(info[2]), Color("5ad1ff"), 24))
	bh.add_child(mid)
	var coins := UI.hbox(8)
	coins.add_child(UI.image(UI.tex("coin"), 64))
	coins.add_child(UI.label(str(Save.geti("coins")), 48, UI.GOLD, 8))
	bh.add_child(coins)
	bar.add_child(bh)
	v.add_child(bar)

	var chips := UI.hbox(16)
	chips.add_child(UI.chip("flame", str(Save.current_streak())))
	chips.add_child(UI.chip("star", str(Save.total_stars())))
	chips.add_child(UI.chip("bulb", str(Save.geti("hints"))))
	if Save.geti("freezes") > 0:
		chips.add_child(UI.chip("shield", str(Save.geti("freezes"))))
	v.add_child(chips)

	var logo := UI.image(load("res://assets/ui/logo.png"), 100)
	logo.custom_minimum_size = Vector2(0, 300)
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

	# ---- reward cards
	var cards := UI.hbox(16)
	var gift_ready: bool = Save.login_available()
	cards.add_child(_card("GiftCard", "gift", "Daily Gift", "Claim now!" if gift_ready else "Tomorrow", gift_ready, func() -> void: app.show_login()))
	var claimable: int = Save.missions_claimable()
	cards.add_child(_card("MissionsCard", "target", "Missions", "%d ready!" % claimable if claimable > 0 else "%d/3 done" % Save.missions_done(), claimable > 0, func() -> void: app.show_missions()))
	var left: int = Save.CHEST_EVERY - Save.geti("chest_prog")
	cards.add_child(_card("ChestCard", "chest", "Chest", "%d more win%s" % [left, "" if left == 1 else "s"], false, func() -> void:
		app.toast("Solve %d more puzzle%s to open the Treasure Chest." % [left, "" if left == 1 else "s"])))
	v.add_child(cards)

	var level: int = Save.geti("unlocked")
	var play := UI.button("PLAY   Level %d" % level, UI.GREEN, 68, UI.tex("play"))
	play.custom_minimum_size.y = 176
	play.pressed.connect(func() -> void: app.go("game", {"mode": "level", "level": level}))
	v.add_child(play)

	var done := Save.daily_done_today()
	var daily_text := ("Daily solved in %s" % UI.fmt_time(Save.geti("daily_time"))) if done else ("Daily Puzzle  %s" % Save.today_label())
	var daily := UI.button(daily_text, UI.BLUE, 52, UI.tex("check" if done else "calendar"))
	daily.custom_minimum_size.y = 144
	daily.pressed.connect(func() -> void: app.go("game", {"mode": "daily"}))
	v.add_child(daily)

	# ---- bottom navigation
	var nav := UI.panel(UI.PANEL, 52, 14)
	var row := UI.hbox(10)
	for item in [["Levels", "star", "levels"], ["Dinos", "dino", "skins"], ["Settings", "gear", "settings"]]:
		var b := Button.new()
		b.text = item[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.icon = UI.tex(item[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 66)
		b.add_theme_font_size_override("font_size", 34)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.custom_minimum_size.y = 136
		UI.springy(b)
		var target: String = item[2]
		b.pressed.connect(func() -> void:
			Sfx.play("tap")
			app.go(target))
		row.add_child(b)
	nav.add_child(row)
	v.add_child(nav)

	if args.get("ask_rate", false) and not Save.flag("rate_asked") and Save.geti("best_streak") >= 5:
		app.ask_rating.call_deferred()
	elif gift_ready and Save.geti("solved") > 0 and not args.get("quiet", false):
		app.show_login.call_deferred()

func _card(node_name: String, icon: String, title: String, sub: String, hot: bool, action: Callable) -> Button:
	var b := UI.glass_button("", UI.GOLD.darkened(0.25) if hot else Color("2b2466"), 30)
	b.name = node_name
	b.custom_minimum_size = Vector2(0, 220)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UI.vbox(2)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UI.image(UI.tex(icon), 92))
	box.add_child(UI.label(title, 36, Color.WHITE, 8))
	box.add_child(UI.label(sub, 30, UI.GOLD if hot else UI.CREAM, 6))
	b.add_child(box)
	b.pressed.connect(action)
	if hot:
		FX.pulse(b, 1.04, 0.55)
	return b
