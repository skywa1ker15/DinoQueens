extends Control
## World map: a winding trail of level stops through five locations, with treasure
## stops every ten levels and the player's dino standing on the current level.

const UI = preload("res://scripts/ui.gd")
const FX = preload("res://scripts/fx.gd")
const Anim = preload("res://scripts/anim.gd")
const Rng = preload("res://scripts/rng.gd")

const W := 1000.0          # map width in canvas units
const STEP := 178.0        # distance between level stops
const GAP := 420.0        # extra room for a location banner
const NODE := 128.0
const ISLE := 5            # level stops per floating island
const ISLE_GAP := 230.0    # sky between two islands
const GROUND := {"meadow": "74d36b", "forest": "2fa56c", "volcano": "d0685a", "cave": "6f66d1", "sky": "c6b9f7"}
const ROCK := {"meadow": "8d5c46", "forest": "5e4838", "volcano": "5c2735", "cave": "322c72", "sky": "8173c9"}
const TRAIL := {"meadow": "f6e3a6", "forest": "e2cf94", "volcano": "ffb75a", "cave": "b5dcff", "sky": "ffffff"}

var app = null
var args: Dictionary = {}

var _pos: Dictionary = {}          # level -> Vector2 (centre of the stop)
var _bands: Array = []             # [world, y_top, y_bottom]
var _isles: Array = []             # [world, y_top, y_bottom, first level]
var _height: float = 0.0
var _unlocked: int = 1
var _last: int = 150
var _canvas: Control
var _scroll: ScrollContainer

class Canvas extends Control:
	var map = null
	func _draw() -> void:
		map.paint(self)

## Small cloud that drifts across the map.
class Cloud extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var from := position.x
		var tw := create_tween().set_loops()
		tw.tween_property(self, "position:x", from + 160.0, 7.0 + randf() * 5.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(self, "position:x", from, 7.0 + randf() * 5.0).set_trans(Tween.TRANS_SINE)
	func _draw() -> void:
		for o in [Vector2(-46, 6), Vector2(0, -16), Vector2(48, 4), Vector2(4, 14), Vector2(-20, -6)]:
			draw_circle(o, 34.0, Color(1, 1, 1, 0.16))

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
	var isles: Array = []
	for w in Save.WORLDS:
		var bottom := off - STEP * 0.5
		off += GAP
		var first := int(w["from"])
		var low := off
		for lv in range(first, int(w["to"]) + 1):
			if lv > first and (lv - 1) % ISLE == 0:      # this island is full: leave a gap of sky
				isles.append([w, off - STEP + 135.0, low - 135.0, lv - ISLE])
				off += ISLE_GAP
				low = off
			spots.append([lv, off])
			off += STEP
		isles.append([w, off - STEP + 135.0, low - 135.0, int(w["to"])])
		_bands.append([w, off - STEP * 0.5, bottom])
	_height = off + 260.0
	for s in spots:
		var lv: int = s[0]
		_pos[lv] = Vector2(W * 0.5 + sin(lv * 0.82) * 270.0, _height - float(s[1]))
	for b in _bands:     # convert offsets from the bottom into y coordinates
		var top_y: float = _height - float(b[1])
		var bot_y: float = _height - float(b[2])
		b[1] = top_y
		b[2] = bot_y
	for it in isles:
		_isles.append([it[0], _height - float(it[1]), _height - float(it[2]), it[3]])

## Level stop drawn as a thick coin: the wide bottom border is its side.
func _circle(color: Color, rim: Color) -> StyleBoxFlat:
	var sb := UI.box(color, int(NODE * 0.5))
	sb.set_border_width_all(6)
	sb.border_width_bottom = 18
	sb.border_color = rim
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 10)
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
		head.position = Vector2(40, float(b[2]) - 222.0)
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

	for i in range(0, _isles.size(), 2):      # drifting clouds in the gaps
		var cl := Cloud.new()
		cl.position = Vector2(120.0 + (i * 277) % 600, float(_isles[i][1]) - ISLE_GAP * 0.5)
		_canvas.add_child(cl)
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
	var b := Button.new()
	b.name = "Stop%d" % lv
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.position = _pos[lv] - Vector2(NODE, NODE) * 0.5
	b.size = Vector2(NODE, NODE)
	b.disabled = not open
	var fill := Color("fff1b8") if current else (Color("ffcf5c") if open else Color(0.36, 0.33, 0.56))
	var rim := Color("ff9f1c") if current else (Color("d98a1f") if open else Color(0.22, 0.2, 0.4))
	var sb := _circle(fill, rim)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if open:
		b.text = str(lv)
		b.add_theme_font_override("font", UI.title_font())
		b.add_theme_font_size_override("font_size", 50)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color("5a3410"))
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

func _shade(world: Dictionary, table: Dictionary) -> Color:
	var col := Color(str(table[world["bg"]]))
	return col if _unlocked >= int(world["from"]) else col.lerp(Color(0.2, 0.18, 0.4), 0.62)

## Outline of an island's top face: a rough slab with chipped corners.
func _isle_shape(top_y: float, bot_y: float, rng) -> PackedVector2Array:
	var left: Array = []
	var right: Array = []
	var rows := maxi(2, int((bot_y - top_y) / 150.0))
	for i in rows + 1:
		left.append(30.0 + rng.below(60))
		right.append(W - 30.0 - rng.below(60))
	var pts := PackedVector2Array()
	pts.append(Vector2(float(left[0]) + 90.0, top_y + rng.below(16)))
	pts.append(Vector2(W * 0.5, top_y - 14.0 + rng.below(20)))
	pts.append(Vector2(float(right[0]) - 90.0, top_y + rng.below(16)))
	for i in rows + 1:
		pts.append(Vector2(float(right[i]), lerpf(top_y + 70.0, bot_y - 70.0, float(i) / rows)))
	pts.append(Vector2(float(right[rows]) - 90.0, bot_y - rng.below(16)))
	pts.append(Vector2(W * 0.5, bot_y + 14.0 - rng.below(20)))
	pts.append(Vector2(float(left[rows]) + 90.0, bot_y - rng.below(16)))
	for i in range(rows, -1, -1):
		pts.append(Vector2(float(left[i]), lerpf(top_y + 70.0, bot_y - 70.0, float(i) / rows)))
	return pts

func _moved(pts: PackedVector2Array, drop: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:      # lower layers are pushed down and pulled in, so the slab tapers
		out.append(Vector2(W * 0.5 + (p.x - W * 0.5) * (1.0 - drop / 700.0), p.y + drop))
	return out

func _oval(c: Control, at: Vector2, radius: float, squash: float, color: Color) -> void:
	c.draw_set_transform(at, 0.0, Vector2(1.0, squash))
	c.draw_circle(Vector2.ZERO, radius, color)
	c.draw_set_transform(Vector2.ZERO)

func _near_trail(p: Vector2, dist: float) -> bool:
	var lv := int(_level_at(p.y))
	for k in [lv - 1, lv, lv + 1]:
		if _pos.has(k) and _pos[k].distance_to(p) < dist:
			return true
	return false

func paint(c: Control) -> void:
	# ---- floating islands, lowest first
	for it in _isles:
		var w: Dictionary = it[0]
		var top_y: float = it[1]
		var bot_y: float = it[2]
		var open: bool = _unlocked >= int(w["from"])
		var ground := _shade(w, GROUND)
		var rock := _shade(w, ROCK)
		var rng := Rng.new(Rng.hash_str("%s%d" % [w["bg"], it[3]]))
		var shape := _isle_shape(top_y, bot_y, rng)
		for k in 5:      # rock teeth hanging under the island
			var x := 140.0 + rng.below(int(W) - 280)
			var half := 50.0 + rng.below(60)
			var tip := 150.0 + rng.below(110)
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - half, bot_y + 40), Vector2(x + half, bot_y + 40), Vector2(x + half * 0.2, bot_y + tip)]), rock.darkened(0.38))
		c.draw_colored_polygon(_moved(shape, 104.0), rock.darkened(0.36))
		c.draw_colored_polygon(_moved(shape, 70.0), rock.darkened(0.16))
		c.draw_colored_polygon(_moved(shape, 34.0), rock)
		c.draw_colored_polygon(_moved(shape, 12.0), ground.darkened(0.22))
		c.draw_colored_polygon(shape, ground)
		var rim := shape.duplicate()
		rim.append(shape[0])
		c.draw_polyline(rim, ground.lightened(0.28), 7.0, true)
		for k in 7:      # soft patches so the ground is not flat
			var at := Vector2(150.0 + rng.below(int(W) - 300), top_y + 110.0 + rng.below(maxi(1, int(bot_y - top_y - 220.0))))
			_oval(c, at, 60.0 + rng.below(70), 0.45, Color(ground.lightened(0.14) if k % 2 == 0 else ground.darkened(0.1), 0.55))
		var count: int = maxi(4, int((bot_y - top_y) / 120.0))
		for i in count:
			var p := Vector2(90.0 + rng.below(int(W) - 180), top_y + 110.0 + (bot_y - top_y - 190.0) * (float(i) + rng.below(100) / 100.0) / count)
			if _near_trail(p, 190.0):
				continue
			_scenery(c, str(w["bg"]), p, 1.1 + rng.below(80) / 100.0, 1.0 if open else 0.45)
		# loose rocks drifting in the gap above
		for k in 2:
			var at := Vector2(110.0 + rng.below(int(W) - 220), top_y - 70.0 - rng.below(90))
			if not _near_trail(at, 170.0):
				var r := 26.0 + rng.below(30)
				c.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(r, 0), at + Vector2(r * 0.3, r * 1.5)]), rock.darkened(0.3))
				_oval(c, at, r, 0.42, ground)
	# ---- the trail: a smooth ribbon on the islands, a plank bridge across the gaps
	var lvls: Array = _pos.keys()
	lvls.sort()
	for i in range(1, lvls.size()):
		var lv: int = lvls[i]
		var a: Vector2 = _pos[lvls[i - 1]]
		var z: Vector2 = _pos[lv]
		var before: Vector2 = _pos[lvls[maxi(0, i - 2)]]
		var after: Vector2 = _pos[lvls[mini(lvls.size() - 1, i + 1)]]
		var curve := PackedVector2Array()
		for k in 11:
			var t := k / 10.0
			curve.append(0.5 * ((2.0 * a) + (z - before) * t + (2.0 * before - 5.0 * a + 4.0 * z - after) * t * t + (3.0 * a - before - 3.0 * z + after) * t * t * t))
		var w: Dictionary = Save.world_of(lv)
		var done: bool = lv <= _unlocked
		var bridge: bool = (lv - 1) % ISLE == 0 and lv > 1      # first stop of an island
		if bridge:
			c.draw_polyline(curve, Color("5a3a22"), 62.0, true)
			c.draw_polyline(curve, Color("b9804d") if done else Color("6f6485"), 48.0, true)
			for k in range(1, 10):
				var dir := (curve[k + 1] - curve[k - 1]).normalized().orthogonal()
				c.draw_line(curve[k] - dir * 26.0, curve[k] + dir * 26.0, Color(0.25, 0.15, 0.1, 0.55), 5.0, true)
		else:
			var sand := _shade(w, TRAIL)
			c.draw_polyline(curve, Color(0, 0, 0, 0.22), 76.0, true)
			c.draw_polyline(curve, sand.darkened(0.3), 66.0, true)
			c.draw_polyline(curve, sand, 52.0, true)
			if done:
				for k in [2, 5, 8]:
					c.draw_circle(curve[k], 7.0, Color(1.0, 0.62, 0.1, 0.9))

func _level_at(y: float) -> float:
	var best := 1
	var d := INF
	for lv in _pos:
		var dd := absf(_pos[lv].y - y)
		if dd < d:
			d = dd
			best = lv
	return float(best)

## One piece of scenery with a ground shadow and a lit and a shaded side.
func _scenery(c: Control, kind: String, p: Vector2, s: float, a: float) -> void:
	_oval(c, p + Vector2(6, 4) * s, 42.0 * s, 0.32, Color(0, 0, 0, 0.2 * a))
	match kind:
		"meadow":      # bush with flowers
			for o in [[Vector2(-22, -14), 24.0, 0.0], [Vector2(20, -16), 26.0, 0.06], [Vector2(0, -32), 28.0, -0.1]]:
				c.draw_circle(p + o[0] * s, float(o[1]) * s, Color(Color("3fae58").lightened(float(o[2]) + 0.1), a))
			c.draw_circle(p + Vector2(-8, -40) * s, 12.0 * s, Color(1, 1, 1, 0.16 * a))
			for o in [Vector2(-20, -22), Vector2(16, -30), Vector2(2, -8)]:
				c.draw_circle(p + o * s, 6.5 * s, Color(1.0, 0.72, 0.88, a))
				c.draw_circle(p + o * s, 2.8 * s, Color(1.0, 0.92, 0.4, a))
		"forest":      # pine tree
			c.draw_rect(Rect2(p + Vector2(-7, -22) * s, Vector2(14, 24) * s), Color(0.42, 0.27, 0.18, a))
			for k in 3:
				var base := p + Vector2(0, -18.0 - 28.0 * k) * s
				var half := (40.0 - 9.0 * k) * s
				var tip := base + Vector2(0, -46.0 * s)
				c.draw_colored_polygon(PackedVector2Array([base + Vector2(-half, 0), base + Vector2(half, 0), tip]), Color(0.13, 0.58 + 0.07 * k, 0.4, a))
				c.draw_colored_polygon(PackedVector2Array([base, base + Vector2(half, 0), tip]), Color(0.07, 0.42 + 0.06 * k, 0.33, a))
		"volcano":     # small volcano with lava
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(-52, 0) * s, p + Vector2(-16, -62) * s, p + Vector2(16, -62) * s, p + Vector2(52, 0) * s]), Color(0.52, 0.27, 0.27, a))
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(4, 0) * s, p + Vector2(2, -62) * s, p + Vector2(16, -62) * s, p + Vector2(52, 0) * s]), Color(0.36, 0.17, 0.22, a))
			_oval(c, p + Vector2(0, -62) * s, 17.0 * s, 0.4, Color(1.0, 0.55, 0.12, a))
			_oval(c, p + Vector2(0, -62) * s, 10.0 * s, 0.4, Color(1.0, 0.9, 0.4, a))
			c.draw_line(p + Vector2(-6, -60) * s, p + Vector2(-16, -22) * s, Color(1.0, 0.6, 0.15, a), 6.0 * s, true)
			c.draw_circle(p + Vector2(0, -70) * s, 26.0 * s, Color(1.0, 0.5, 0.1, 0.14 * a))
		"cave":        # crystal cluster
			for k in 3:
				var o := p + Vector2((k - 1) * 24.0, 0) * s
				var hgt := (74.0 - 22.0 * absf(k - 1.0)) * s
				var crystal := Color("8fe3ff").lerp(Color("c79bff"), 0.5 * k)
				c.draw_colored_polygon(PackedVector2Array([o + Vector2(-13 * s, 0), o + Vector2(-9 * s, -hgt * 0.8), o + Vector2(0, -hgt), o + Vector2(9 * s, -hgt * 0.8), o + Vector2(13 * s, 0)]), Color(crystal, a))
				c.draw_colored_polygon(PackedVector2Array([o, o + Vector2(0, -hgt), o + Vector2(9 * s, -hgt * 0.8), o + Vector2(13 * s, 0)]), Color(crystal.darkened(0.25), a))
			c.draw_circle(p + Vector2(0, -40) * s, 44.0 * s, Color(0.6, 0.85, 1.0, 0.1 * a))
		_:             # marble pillar in the clouds
			c.draw_rect(Rect2(p + Vector2(-13, -70) * s, Vector2(26, 70) * s), Color(0.97, 0.95, 1.0, a))
			c.draw_rect(Rect2(p + Vector2(3, -70) * s, Vector2(10, 70) * s), Color(0.8, 0.76, 0.95, a))
			c.draw_rect(Rect2(p + Vector2(-20, -80) * s, Vector2(40, 12) * s), Color(1, 1, 1, a))
			c.draw_rect(Rect2(p + Vector2(-20, -6) * s, Vector2(40, 10) * s), Color(0.88, 0.85, 0.98, a))
			for o in [Vector2(-34, -2), Vector2(30, 0), Vector2(0, 6)]:
				c.draw_circle(p + o * s, 18.0 * s, Color(1, 1, 1, 0.55 * a))
