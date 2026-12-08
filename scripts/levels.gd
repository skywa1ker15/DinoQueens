extends Control
const UI = preload("res://scripts/ui.gd")

const WORLDS := [
	["Hatchling Meadow", 1, 30, 5],
	["Fern Forest", 31, 55, 6],
	["Volcano Ridge", 56, 80, 7],
	["Crystal Cave", 81, 120, 8],
	["Sky Islands", 121, 150, 9],
]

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
	var title := UI.label("Levels", 72, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.chip("star", str(Save.total_stars())))
	v.add_child(top)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := UI.vbox(20)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var unlocked: int = Save.geti("unlocked")
	var worlds: Array = WORLDS.duplicate()
	if unlocked > 150:
		worlds.append(["Endless Expanse", 151, unlocked, 9])
	var focus: Control = null
	for w in worlds:
		var head := UI.panel(UI.PANEL, 34, 22)
		var hh := UI.hbox(16)
		var nm := UI.label("%s" % w[0], 50, UI.GOLD, 10)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hh.add_child(nm)
		hh.add_child(UI.label("%dx%d" % [w[3], w[3]], 42, UI.CREAM))
		head.add_child(hh)
		list.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 16)
		list.add_child(grid)
		for lv in range(int(w[1]), int(w[2]) + 1):
			var b := _level_button(lv, unlocked)
			grid.add_child(b)
			if lv == unlocked:
				focus = b
	if focus != null:
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(focus):
			scroll.ensure_control_visible(focus)

func _level_button(lv: int, unlocked: int) -> Button:
	var open := lv <= unlocked
	var stars: int = Save.stars_for(lv)
	var color: Color = UI.SLATE
	if open:
		color = UI.GREEN if lv == unlocked else UI.PURPLE
	var b := UI.button("", color, 40)
	UI.restyle(b, color, 28)
	b.custom_minimum_size = Vector2(188, 196)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.disabled = not open
	var box := UI.vbox(2)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 14
	box.offset_bottom = -22
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	if open:
		box.add_child(UI.label(str(lv), 60, UI.INK if lv == unlocked else Color.WHITE))
		var row := UI.hbox(2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 3:
			row.add_child(UI.image(UI.tex("star" if i < stars else "star_empty"), 44))
		box.add_child(row)
		b.pressed.connect(func() -> void: app.go("game", {"mode": "level", "level": lv}))
	else:
		box.add_child(UI.image(UI.tex("lock"), 76))
	return b
