extends Control
## World map: a winding trail of level stops through five locations, with treasure
## stops every ten levels and the player's dino standing on the current level.

const UI = preload("res://scripts/ui.gd")
const FX = preload("res://scripts/fx.gd")
const Anim = preload("res://scripts/anim.gd")
const Rng = preload("res://scripts/rng.gd")

const W := 1000.0          # map width in canvas units
const STEP := 178.0        # distance between level stops
const GAP := 300.0         # extra room for a location banner
const NODE := 128.0

var app = null
var args: Dictionary = {}

var _pos: Dictionary = {}          # level -> Vector2 (centre of the stop)
var _bands: Array = []             # [world, y_top, y_bottom]
var _height: float = 0.0
var _unlocked: int = 1
var _last: int = 150
var _canvas: Control
var _scroll: ScrollContainer

class Canvas extends Control:
	var map = null
	func _draw() -> void:
		map.paint(self)

func _ready() -> void:
	_unlocked = Save.geti("unlocked")
	_last = app.levels.size()
	var v := UI.vbox(16)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	var top := UI.hbox(18)
	var back := UI.icon_button(UI.tex("back"), UI.CARD)
	back.pressed.connect(func() -> void: app.go("home"))
	top.add_child(back)
	var title := UI.label("World Map", 64, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.chip("star", str(Save.total_stars())))
	v.add_child(top)

	var ev: Dictionary = Save.event()
	var banner := UI.panel(UI.PANEL, 34, 16)
	var bh := UI.hbox(14)
	bh.add_child(UI.image(UI.tex("bolt"), 48))
	bh.add_child(UI.label("Today: %s" % ev["name"], 36, UI.GOLD))
	bh.add_child(UI.label(str(ev["text"]), 32, UI.CREAM))
	banner.add_child(bh)
	v.add_child(banner)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_layout()
	_canvas = Canvas.new()
	_canvas.map = self
	_canvas.custom_minimum_size = Vector2(W, _height)
	_canvas.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_canvas)
	_populate()
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		focus_level(mini(_unlocked, _last))

func focus_level(lv: int) -> void:
	_scroll.scroll_vertical = int(_pos[lv].y - _scroll.size.y * 0.55)

# --------------------------------------------------------------------- layout

func _layout() -> void:
	var off := 240.0
	var spots: Array = []
	for w in Save.WORLDS:
		var bottom := off - STEP * 0.5
		off += GAP
		for lv in range(int(w["from"]), int(w["to"]) + 1):
			spots.append([lv, off])
			off += STEP
		_bands.append([w, off - STEP * 0.5, bottom])
	_height = off + 260.0
	for s in spots:
		var lv: int = s[0]
		_pos[lv] = Vector2(W * 0.5 + sin(lv * 0.82) * 290.0, _height - float(s[1]))
	for b in _bands:     # convert offsets from the bottom into y coordinates
		var top_y: float = _height - float(b[1])
		var bot_y: float = _height - float(b[2])
		b[1] = top_y
		b[2] = bot_y

func _circle(color: Color, rim: Color) -> StyleBoxFlat:
	var sb := UI.box(color, int(NODE * 0.5))
	sb.set_border_width_all(6)
	sb.border_color = rim
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 6)
	return sb

func _populate() -> void:
	for b in _bands:
		var w: Dictionary = b[0]
		var got := 0
		for lv in range(int(w["from"]), int(w["to"]) + 1):
			got += Save.stars_for(lv)
		var open: bool = _unlocked >= int(w["from"])
		var head := UI.panel(UI.PANEL, 40, 22)
		head.name = "World_%s" % w["bg"]
		head.position = Vector2(40, float(b[2]) - GAP + 62)
		head.size = Vector2(W - 80, 150)
		var hh := UI.hbox(18)
		var dot := UI.panel(Color(str(w["color"])), 30, 0)
		dot.custom_minimum_size = Vector2(60, 60)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hh.add_child(dot)
		var col := UI.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := UI.label(str(w["name"]), 46, Color.WHITE if open else UI.CREAM, 14)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(nm)
		var total: int = (int(w["to"]) - int(w["from"]) + 1) * 3
		var sub := UI.label("%dx%d boards  ·  %d/%d stars" % [w["n"], w["n"], got, total] if open else "Finish level %d to enter" % (int(w["from"]) - 1), 30, UI.CREAM)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(sub)
		hh.add_child(col)
		hh.add_child(UI.pill("New backdrop" if open else "Locked", 28))
		head.add_child(hh)
		_canvas.add_child(head)

	for lv in _pos:
		_canvas.add_child(_stop(lv))
	for k in range(1, _last / 10 + 1):
		_canvas.add_child(_treasure(k))

	# the player's dino stands on the current level
	var cur: int = mini(_unlocked, _last)
	var me := UI.image(UI.dino_tex(Save.team()[0]), 130)
	me.name = "Avatar"
	me.size = Vector2(130, 130)
	me.position = _pos[cur] + Vector2(-65, -NODE * 0.5 - 118)
	Anim.idle(me, 0.04, 0.03, 2.6)
	_canvas.add_child(me)
	var base_y: float = me.position.y
	var hop := me.create_tween().set_loops()
	hop.tween_property(me, "position:y", base_y - 26.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(me, "position:y", base_y, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hop.tween_interval(0.5)

	if _unlocked > _last:     # endless levels beyond the last location
		var more := UI.button("ENDLESS  ·  Level %d" % _unlocked, UI.GREEN, 44, UI.tex("l_play"))
		more.name = "EndlessBtn"
		more.position = Vector2(W * 0.5 - 330, 70)
		more.size = Vector2(660, 140)
		more.pressed.connect(func() -> void: app.go("game", {"mode": "level", "level": _unlocked}))
		_canvas.add_child(more)

func _stop(lv: int) -> Button:
	var open := lv <= _unlocked
	var current := lv == _unlocked
	var world: Dictionary = Save.world_of(lv)
	var b := Button.new()
	b.name = "Stop%d" % lv
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.position = _pos[lv] - Vector2(NODE, NODE) * 0.5
	b.size = Vector2(NODE, NODE)
	b.disabled = not open
	var fill := Color("cdbcff") if current else (Color(str(world["color"])).darkened(0.35) if open else Color(0.2, 0.18, 0.38, 0.9))
	var rim := Color.WHITE if current else (Color(str(world["color"])) if open else Color(0.6, 0.55, 0.9, 0.25))
	var sb := _circle(fill, rim)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if open:
		b.text = str(lv)
		b.add_theme_font_override("font", UI.title_font())
		b.add_theme_font_size_override("font_size", 50)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, UI.INK if current else Color.WHITE)
		UI.springy(b)
		b.pressed.connect(func() -> void:
			Sfx.play("tap")
			app.go("game", {"mode": "level", "level": lv}))
		var stars: int = Save.stars_for(lv)
		if stars > 0:
			var row := UI.hbox(0)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.position = Vector2(NODE * 0.5 - 60, NODE - 14)
			row.size = Vector2(120, 40)
			for i in 3:
				row.add_child(UI.image(UI.tex("star" if i < stars else "star_empty"), 38))
			b.add_child(row)
		if current:
			FX.pulse(b, 1.06, 0.7)
	else:
		b.icon = UI.tex("lock")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 54)
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.45))
	return b

## Treasure stop beside every 10th level.
func _treasure(k: int) -> Button:
	var lv := k * 10
	var state: String = Save.map_chest_state(k)
	var side := -1.0 if _pos[lv].x > W * 0.5 else 1.0
	var b := UI.button("", UI.GOLD.darkened(0.3) if state == "ready" else UI.CARD, 30, UI.tex("check" if state == "claimed" else "chest"))
	UI.restyle(b, UI.GOLD.darkened(0.3) if state == "ready" else UI.CARD, 40)
	b.name = "Treasure%d" % k
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 70)
	b.size = Vector2(124, 124)
	b.position = Vector2(clampf(_pos[lv].x + side * 250.0, 70.0, W - 70.0) - 62, _pos[lv].y - 62)
	if state != "ready":
		b.modulate.a = 0.55 if state == "locked" else 0.8
	b.pressed.connect(func() -> void:
		var reward: Dictionary = Save.claim_map_chest(k)
		if reward.is_empty():
			app.toast("Treasure collected." if state == "claimed" else "Finish level %d to open this treasure." % lv)
			return
		Sfx.play("chest")
		Sfx.buzz(40)
		var at: Vector2 = b.position + b.size * 0.5
		FX.burst(_canvas, at, [UI.GOLD, Color("fff2b0")], 26, 800.0, UI.tex("coin"), 0.45)
		FX.float_text(_canvas, at - Vector2(0, 90), Save.describe(reward), UI.GOLD, 46)
		b.icon = UI.tex("check")
		UI.restyle(b, UI.CARD, 40)
		b.modulate.a = 0.8
		state = "claimed")
	if state == "ready":
		FX.pulse(b, 1.08, 0.5)
	return b

# -------------------------------------------------------------------- drawing

func paint(c: Control) -> void:
	# location bands with their own colour wash and scenery
	for b in _bands:
		var w: Dictionary = b[0]
		var col := Color(str(w["color"]))
		var top_y: float = b[1]
		var bot_y: float = b[2]
		var open: bool = _unlocked >= int(w["from"])
		var sb := UI.box(Color(col, 0.16 if open else 0.06), 60)
		sb.set_border_width_all(3)
		sb.border_color = Color(col, 0.35 if open else 0.12)
		c.draw_style_box(sb, Rect2(8, top_y + 10, W - 16, bot_y - top_y - 20))
		var rng := Rng.new(Rng.hash_str(str(w["bg"])))
		var count: int = int((bot_y - top_y) / 105.0)
		for i in count:
			var y: float = top_y + 60 + (bot_y - top_y - GAP - 80) * (float(i) + (rng.below(10000) / 10000.0)) / count
			var x: float = 50.0 + (rng.below(10000) / 10000.0) * (W - 100.0)
			if absf(x - (W * 0.5 + sin(_level_at(y) * 0.82) * 290.0)) < 150.0:
				continue
			_scenery(c, str(w["bg"]), Vector2(x, y), 0.7 + (rng.below(10000) / 10000.0) * 0.7, col, 0.85 if open else 0.3)
	# the trail
	var lvls: Array = _pos.keys()
	lvls.sort()
	for i in range(1, lvls.size()):
		var a: Vector2 = _pos[lvls[i - 1]]
		var z: Vector2 = _pos[lvls[i]]
		var done: bool = int(lvls[i]) <= _unlocked
		c.draw_line(a, z, Color(0.05, 0.04, 0.14, 0.55), 30.0, true)
		var n := int(a.distance_to(z) / 30.0)
		for k in range(1, n):
			c.draw_circle(a.lerp(z, float(k) / n), 6.0, Color("8fd3ff") if done else Color(0.75, 0.7, 1.0, 0.3))

func _level_at(y: float) -> float:
	var best := 1
	var d := INF
	for lv in _pos:
		var dd := absf(_pos[lv].y - y)
		if dd < d:
			d = dd
			best = lv
	return float(best)

func _scenery(c: Control, kind: String, p: Vector2, s: float, col: Color, a: float) -> void:
	match kind:
		"meadow":      # grass tuft with a flower
			for dx in [-14.0, 0.0, 14.0]:
				c.draw_line(p, p + Vector2(dx, -30.0 - absf(dx)) * s, Color(0.45, 0.9, 0.5, a), 5.0, true)
			c.draw_circle(p + Vector2(22, -34) * s, 9.0 * s, Color(1.0, 0.75, 0.9, a))
			c.draw_circle(p + Vector2(22, -34) * s, 4.0 * s, Color(1.0, 0.9, 0.4, a))
		"forest":      # pine tree
			c.draw_rect(Rect2(p + Vector2(-6, -18) * s, Vector2(12, 22) * s), Color(0.45, 0.3, 0.2, a))
			for k in 3:
				var base := p + Vector2(0, -16.0 - 26.0 * k) * s
				var half := (34.0 - 8.0 * k) * s
				c.draw_colored_polygon(PackedVector2Array([base + Vector2(-half, 0), base + Vector2(half, 0), base + Vector2(0, -40.0 * s)]), Color(0.1, 0.62 + 0.08 * k, 0.42, a))
		"volcano":     # rock with a glowing ember
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-34, 0) * s, p + Vector2(-16, -34) * s, p + Vector2(14, -42) * s, p + Vector2(36, 0) * s]), Color(0.3, 0.16, 0.2, a))
			c.draw_circle(p + Vector2(2, -46) * s, 10.0 * s, Color(1.0, 0.5, 0.15, a * 0.5))
			c.draw_circle(p + Vector2(2, -46) * s, 5.0 * s, Color(1.0, 0.85, 0.3, a))
		"cave":        # crystal cluster
			for k in 3:
				var o := p + Vector2((k - 1) * 22.0, 0) * s
				var hgt := (58.0 - 14.0 * absf(k - 1.0)) * s
				c.draw_colored_polygon(PackedVector2Array([o + Vector2(-11 * s, 0), o + Vector2(0, -hgt), o + Vector2(11 * s, 0)]), Color(col.lerp(Color("b79cff"), 0.5 * k), a))
		_:             # cloud
			for o in [Vector2(-30, 0), Vector2(0, -14), Vector2(30, 0), Vector2(0, 6)]:
				c.draw_circle(p + o * s, 26.0 * s, Color(1, 1, 1, a * 0.3))
