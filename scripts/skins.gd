extends Control
const UI = preload("res://scripts/ui.gd")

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
	var title := UI.label("Customize", 64, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.chip("coin", str(Save.geti("coins"))))
	v.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := UI.vbox(18)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	# ---- board themes (bought with coins)
	list.add_child(_heading("Board theme", "Colours of the puzzle tiles"))
	var themes := _grid()
	for t in UI.BOARD_THEMES:
		themes.add_child(_theme_card(t))
	list.add_child(themes)

	# ---- backdrops (unlocked by exploring the map)
	list.add_child(_heading("Backdrop", "Unlock more by reaching new places on the map"))
	var drops := _grid()
	for b in Save.BACKDROPS:
		drops.add_child(_backdrop_card(b[0], b[1]))
	list.add_child(drops)

	# ---- dinos
	list.add_child(_heading("Dinos", "Pick who appears on your boards"))
	var grid := _grid()
	list.add_child(grid)

	var selected := str(Save.data.get("skin", "mix"))
	grid.add_child(_card("mix", "Dino Mix", load("res://assets/ui/mascot.png"), true, "", selected == "mix"))
	for d in Save.DINOS:
		var open: bool = Save.is_unlocked(d)
		grid.add_child(_card(d["id"], d["name"], UI.dino_tex(d["id"]), open, Save.requirement(d), selected == d["id"]))

func _card(id: String, title: String, texture: Texture2D, open: bool, need: String, selected: bool) -> Button:
	var color: Color = Color("b79cff") if selected else (UI.CARD.lightened(0.12) if open else Color("3a3658"))
	var b := UI.button("", color, 36)
	UI.restyle(b, color, 34)
	b.custom_minimum_size = Vector2(320, 420)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := UI.vbox(6)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 18
	box.offset_bottom = -30
	box.offset_left = 10
	box.offset_right = -10
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var img := UI.image(texture, 220)
	if not open:
		img.modulate = Color(0.08, 0.06, 0.18, 0.75)
	box.add_child(img)
	box.add_child(UI.label(title, 38, Color.WHITE, 8))
	if open:
		box.add_child(UI.label("Selected" if selected else "Tap to select", 30, UI.GOLD if selected else UI.CREAM))
		b.pressed.connect(func() -> void:
			Save.data["skin"] = id
			Save.flush()
			app.go("skins"))
	else:
		var row := UI.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UI.image(UI.tex("lock"), 36))
		row.add_child(UI.label(need, 30, UI.CREAM))
		box.add_child(row)
		b.pressed.connect(func() -> void: app.toast("%s to unlock %s" % [need, title]))
	return b

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 18)
	return g

func _heading(title: String, sub: String) -> VBoxContainer:
	var v := UI.vbox(2)
	var t := UI.label(title, 48, Color.WHITE, 14)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var s := UI.label(sub, 30, UI.CREAM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(s)
	return v

func _shell(node_name: String, selected: bool, height: int) -> Array:
	var color: Color = Color("b79cff") if selected else UI.CARD.lightened(0.12)
	var b := UI.button("", color, 36)
	UI.restyle(b, color, 34)
	b.name = node_name
	b.custom_minimum_size = Vector2(320, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := UI.vbox(8)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 20
	box.offset_bottom = -24
	box.offset_left = 18
	box.offset_right = -18
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	return [b, box]

func _theme_card(t: Dictionary) -> Button:
	var id: String = t["id"]
	var owned: bool = Save.owns_theme(id)
	var selected: bool = str(Save.data.get("board_theme", "candy")) == id
	var parts: Array = _shell("Theme_" + id, selected, 330)
	var b: Button = parts[0]
	var box: VBoxContainer = parts[1]
	var sw := GridContainer.new()
	sw.columns = 3
	sw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.add_theme_constant_override("h_separation", 6)
	sw.add_theme_constant_override("v_separation", 6)
	var cols: Array = UI.palette(id)
	for i in 9:
		var cell := UI.panel(cols[i], 14, 0)
		cell.custom_minimum_size = Vector2(52, 52)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.add_child(cell)
	box.add_child(sw)
	box.add_child(UI.label(str(t["name"]), 38))
	if owned:
		box.add_child(UI.label("Selected" if selected else "Tap to select", 30, UI.GOLD if selected else UI.CREAM))
	elif t.get("pack", false):
		box.add_child(UI.label("Theme Pack", 30, UI.GOLD))
	else:
		var row := UI.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UI.image(UI.tex("coin"), 40))
		row.add_child(UI.label(str(t["price"]), 34, UI.GOLD))
		box.add_child(row)
	b.pressed.connect(func() -> void:
		if owned:
			Save.pick_theme(id, 0)
			app.go("skins")
		elif t.get("pack", false):
			app.go("shop")
		elif Save.geti("coins") < int(t["price"]):
			app.confirm("Not enough coins", "You need %d more coins for the %s theme." % [int(t["price"]) - Save.geti("coins"), t["name"]], "Shop",
				func() -> void: app.go("shop"))
		else:
			app.confirm("%s theme" % t["name"], "Buy this board theme for %d coins?" % t["price"], "Buy", func() -> void:
				Save.pick_theme(id, int(t["price"]))
				Sfx.play("coin")
				app.go("skins")))
	return b

func _backdrop_card(id: String, title: String) -> Button:
	var open: bool = Save.backdrop_unlocked(id)
	var selected: bool = str(Save.data.get("backdrop", "auto")) == id
	var parts: Array = _shell("Backdrop_" + id, selected, 330)
	var b: Button = parts[0]
	var box: VBoxContainer = parts[1]
	var pic := TextureRect.new()
	pic.texture = load("res://assets/bg/%s.jpg" % ("night" if id == "auto" else id))
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(0, 170)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not open:
		pic.modulate = Color(0.35, 0.35, 0.45)
	box.add_child(pic)
	box.add_child(UI.label(title, 34))
	if open:
		box.add_child(UI.label("Selected" if selected else "Tap to select", 28, UI.GOLD if selected else UI.CREAM))
		b.pressed.connect(func() -> void:
			Save.data["backdrop"] = id
			Save.flush()
			app.go("skins"))
	else:
		var need: String = Save.backdrop_need(id)
		var row := UI.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(UI.image(UI.tex("lock"), 32))
		row.add_child(UI.label(need, 26, UI.CREAM))
		box.add_child(row)
		b.pressed.connect(func() -> void: app.toast("%s to unlock the %s backdrop." % [need, title]))
	return b
