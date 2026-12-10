extends Control
const UI = preload("res://scripts/ui.gd")
const FX = preload("res://scripts/fx.gd")
const Anim = preload("res://scripts/anim.gd")

var app = null
var args: Dictionary = {}

func _ready() -> void:
	var v := UI.vbox(22)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)

	# ---- profile bar (level hexagon, XP) + settings
	var info: Array = Save.level_info()
	var top := UI.hbox(18)
	var bar := UI.panel(UI.PANEL, 56, 20)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bh := UI.hbox(22)
	bh.add_child(UI.hex(str(info[0]), 116))
	var mid := UI.vbox(12)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	var line := UI.hbox(8)
	var lvl := UI.label("LEVEL %d" % info[0], 34, Color.WHITE, 14)
	lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	line.add_child(lvl)
	line.add_child(UI.label("%d / %d XP" % [info[1], info[2]], 32, UI.CREAM))
	mid.add_child(line)
	mid.add_child(UI.bar(float(info[1]), float(info[2]), UI.GREEN, 18))
	bh.add_child(mid)
	bar.add_child(bh)
	top.add_child(bar)
	var gear := UI.icon_button(UI.tex("l_gear"), UI.CARD, 124)
	gear.name = "SettingsBtn"
	gear.add_theme_color_override("icon_normal_color", UI.LILAC)
	gear.pressed.connect(func() -> void: app.go("settings"))
	var shop := UI.icon_button(UI.tex("coin"), UI.CARD, 124)
	shop.name = "ShopBtn"
	shop.pressed.connect(func() -> void: app.go("shop"))
	if Save.ad_coins_left() > 0 and Monetize.can_reward():
		FX.pulse(shop, 1.05, 0.7)
	top.add_child(shop)
	top.add_child(gear)
	v.add_child(top)

	var chips := UI.hbox(14)
	chips.add_child(UI.chip("coin", str(Save.geti("coins"))))
	chips.add_child(UI.chip("flame", str(Save.current_streak())))
	chips.add_child(UI.chip("star", str(Save.total_stars())))
	chips.add_child(UI.chip("bulb", str(Save.geti("hints"))))
	var ev: Dictionary = Save.event()
	var evp := UI.pill("%s  ·  %s" % [ev["name"], ev["text"]], 28)
	evp.name = "EventPill"
	evp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if Save.geti("freezes") > 0:
		chips.add_child(UI.chip("shield", str(Save.geti("freezes"))))
	v.add_child(chips)
	v.add_child(evp)

	# ---- brand
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stage)
	var mascot := UI.image(load("res://assets/ui/mascot.png"), 100)
	mascot.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(mascot)
	Anim.idle(mascot, 0.03, 0.025, 1.8)
	var bob := create_tween().set_loops()
	bob.tween_interval(3.2)
	bob.tween_property(mascot, "position:y", -46.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bob.tween_property(mascot, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# team dinos wander along the bottom of the stage; tap one to make it jump
	var team: Array = Save.team()
	team.shuffle()
	for i in mini(3, team.size()):
		var w = Anim.Walker.new()
		w.name = "Walker%d" % i
		w.texture = UI.dino_tex(team[i])
		w.start = 0.15 + 0.35 * i
		stage.add_child(w)
	var logo := UI.image(load("res://assets/ui/logo.png"), 100)
	logo.custom_minimum_size = Vector2(0, 230)
	v.add_child(logo)
	var tag := UI.label("THINK  ·  PLACE  ·  ROAR", 30, UI.LILAC)
	var tf := FontVariation.new()
	tf.base_font = UI.font()
	tf.spacing_glyph = 12
	tag.add_theme_font_override("font", tf)
	v.add_child(tag)

	# ---- primary action
	var level: int = Save.geti("unlocked")
	var resume: bool = Save.data["progress"].has("level:%d" % level)
	var size_n: int = 9
	if level <= app.levels.size():
		size_n = int(app.levels[level - 1].get("n", 9))
	var play := UI.button("", UI.GREEN, 60)
	play.name = "PlayBtn"
	play.custom_minimum_size.y = 216
	var ph := UI.hbox(30)
	ph.set_anchors_preset(Control.PRESET_FULL_RECT)
	ph.offset_left = 44
	ph.offset_bottom = -8
	ph.alignment = BoxContainer.ALIGNMENT_BEGIN
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob := UI.panel(UI.INK, 40, 34)
	knob.custom_minimum_size = Vector2(132, 132)
	knob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tri := UI.image(UI.tex("l_play"), 60)
	tri.modulate = UI.LILAC
	knob.add_child(tri)
	ph.add_child(knob)
	var pt := UI.vbox(0)
	pt.alignment = BoxContainer.ALIGNMENT_CENTER
	var big := UI.label("CONTINUE" if resume else "PLAY", 76, UI.INK, 14)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pt.add_child(big)
	var small := UI.label("Level %d  ·  %dx%d" % [level, size_n, size_n], 38, Color("2c2a52"))
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pt.add_child(small)
	ph.add_child(pt)
	play.add_child(ph)
	play.pressed.connect(func() -> void: app.go("game", {"mode": "level", "level": level}))
	v.add_child(play)

	# ---- two feature cards
	var row := UI.hbox(22)
	var claimable: int = Save.missions_claimable()
	var done_m: int = Save.missions_done()
	var m_extra: Control = UI.pill("%d ready to claim" % claimable) if claimable > 0 else UI.bar(float(done_m), 3.0, UI.GREEN, 14)
	row.add_child(_card("MissionsCard", "l_target", "Missions", "%d/3 done today" % done_m, m_extra, claimable > 0,
		func() -> void: app.show_missions()))
	var solved: bool = Save.daily_done_today()
	var d_sub: String = ("Solved in %s" % UI.fmt_time(Save.geti("daily_time"))) if solved else Save.today_label()
	var d_extra: Control = UI.pill("Streak %d" % Save.current_streak()) if solved else UI.pill("+30 coins")
	row.add_child(_card("DailyCard", "l_calendar", "Daily", d_sub, d_extra, false,
		func() -> void: app.go("game", {"mode": "daily"})))
	v.add_child(row)

	# ---- four small cards
	var gift_ready: bool = Save.login_available()
	var left: int = Save.chest_every() - Save.geti("chest_prog")
	var owned := 0
	for d in Save.DINOS:
		if Save.is_unlocked(d):
			owned += 1
	var grid := UI.hbox(18)
	grid.add_child(_mini("LevelsCard", "l_map", "Map", "%d/%d" % [mini(level - 1, app.levels.size()), app.levels.size()], false,
		func() -> void: app.go("levels")))
	grid.add_child(_mini("DinosCard", "l_brush", "Style", "%d/%d" % [owned, Save.DINOS.size()], false,
		func() -> void: app.go("skins")))
	grid.add_child(_mini("GiftCard", "l_gift", "Gift", "Claim!" if gift_ready else "Tomorrow", gift_ready,
		func() -> void: app.show_login()))
	grid.add_child(_mini("ChestCard", "l_chest", "Chest", "%d/%d" % [Save.geti("chest_prog"), Save.chest_every()], false,
		func() -> void: app.toast("Solve %d more puzzle%s to open the Treasure Chest." % [left, "" if left == 1 else "s"])))
	v.add_child(grid)

	var back_gift: Dictionary = {} if args.get("quiet", false) else Save.comeback()
	if args.get("ask_rate", false) and not Save.flag("rate_asked") and Save.geti("best_streak") >= 5:
		app.ask_rating.call_deferred()
	elif not back_gift.is_empty():
		app.show_comeback.call_deferred(back_gift)
	elif Save.repair_offer_due() and not args.get("quiet", false):
		app.show_repair.call_deferred()
	elif gift_ready and Save.geti("solved") > 0 and not args.get("quiet", false):
		app.show_login.call_deferred()

func _shell(node_name: String, height: int, hot: bool, action: Callable) -> Button:
	var b := UI.button("", Color("3a2f7a") if hot else UI.CARD, 30)
	UI.restyle(b, Color("3a2f7a") if hot else UI.CARD, 52)
	b.name = node_name
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(action)
	if hot:
		FX.pulse(b, 1.03, 0.6)
	return b

func _card(node_name: String, icon: String, title: String, sub: String, extra: Control, hot: bool, action: Callable) -> Button:
	var b := _shell(node_name, 330, hot, action)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 34)
	var box := UI.vbox(10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UI.tile(icon, 96))
	var t := UI.label(title, 50, Color.WHITE, 14)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(t)
	var s := UI.label(sub, 32, UI.CREAM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(s)
	extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(extra)
	m.add_child(box)
	b.add_child(m)
	return b

func _mini(node_name: String, icon: String, title: String, sub: String, hot: bool, action: Callable) -> Button:
	var b := _shell(node_name, 216, hot, action)
	var box := UI.vbox(6)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var im := UI.image(UI.tex(icon), 68)
	im.modulate = UI.LILAC
	box.add_child(im)
	box.add_child(UI.label(title, 36))
	box.add_child(UI.label(sub, 30, UI.GOLD if hot else UI.CREAM))
	b.add_child(box)
	return b
