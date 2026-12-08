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
	var title := UI.label("Dino Collection", 68, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	v.add_child(top)
	v.add_child(UI.label("Pick who appears on your boards", 40, UI.CREAM, 8))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(grid)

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
