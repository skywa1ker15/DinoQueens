extends Control
## The puzzle board: draws regions, marks and dinos and turns touches into moves.
## Tap = toggle X, drag = paint X marks, double-tap = place a dino.

const UI = preload("res://scripts/ui.gd")

const Anim = preload("res://scripts/anim.gd")
var _pal: Array = []

signal placed(cell: int)
signal wrong(cell: int)
signal blocked(cell: int)
signal marked(on: bool)
signal poked(cell: int)        ## a placed dino was tapped
signal hatched(cell: int)      ## an egg cracked open and its dino appeared

const EMPTY := 0
const MARK := 1
const AUTO := 2
const DOUBLE_TAP_MS := 380
const PAD := 16.0
const HATCH_MS := 300

var puzzle = null
var n: int = 0
var interactive: bool = true
var auto_x: bool = true
var patterns: bool = false
var textures: Array = []            # texture per region

var marks: PackedByteArray = PackedByteArray()
var dinos: PackedByteArray = PackedByteArray()
var placed_count: int = 0

var _sprites := {}
var _layer: Control
var _x_start := {}                  # cell -> msec when its X pops in
var _flash := {}                    # cell -> [start_msec, Color]
var _sweep_cell: int = -1
var _sweep_start: int = 0
var _anim_until: int = 0
var _shake: float = 0.0
var _last_tap_cell: int = -1
var _last_tap_time: int = 0
var _dragging: bool = false
var _drag_mode: int = -1
var _drag_last: int = -1
var _styles := {}
var _eggs := {}                     # cell -> msec when its egg landed
var _press_cell: int = -1
var _press_time: int = 0
var _intro: int = 0                 # msec when the tiles started dropping in

func setup(p, region_textures: Array) -> void:
	_pal = UI.palette()
	puzzle = p
	n = p.n
	textures = region_textures
	marks = PackedByteArray()
	marks.resize(n * n)
	dinos = PackedByteArray()
	dinos.resize(n * n)
	placed_count = 0
	_intro = Time.get_ticks_msec()
	_animate(400 + 45 * 2 * n)

func _ready() -> void:
	_layer = Control.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	resized.connect(_relayout)
	set_process(true)

# ------------------------------------------------------------------ geometry

func _side() -> float:
	return minf(size.x, size.y)

func _origin() -> Vector2:
	var s := _side()
	return Vector2((size.x - s) * 0.5 + PAD, (size.y - s) * 0.5 + PAD)

func _cell_size() -> float:
	return (_side() - PAD * 2.0) / float(maxi(n, 1))

func cell_rect(cell: int) -> Rect2:
	var cs := _cell_size()
	return Rect2(_origin() + Vector2(cell % n, cell / n) * cs, Vector2(cs, cs))

func _cell_at(pos: Vector2) -> int:
	var cs := _cell_size()
	var p := (pos - _origin()) / cs
	if p.x < 0.0 or p.y < 0.0 or p.x >= n or p.y >= n:
		return -1
	return int(p.y) * n + int(p.x)

func _relayout() -> void:
	for cell in _sprites:
		_fit_sprite(_sprites[cell], cell)
	queue_redraw()

func _fit_sprite(s: TextureRect, cell: int) -> void:
	var r := cell_rect(cell).grow(-_cell_size() * 0.04)
	s.position = r.position
	s.size = r.size
	s.pivot_offset = r.size * 0.5

# --------------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if not interactive or puzzle == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			var cell := _cell_at(event.position)
			_drag_last = cell
			_drag_mode = -1
			if cell >= 0:
				_press(cell)
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var cell := _cell_at(event.position)
		if cell >= 0 and cell != _drag_last:
			_drag_last = cell
			_last_tap_cell = -1
			_drag_over(cell)

func _press(cell: int) -> void:
	var now := Time.get_ticks_msec()
	if cell == _last_tap_cell and now - _last_tap_time <= DOUBLE_TAP_MS:
		_last_tap_cell = -1
		try_place(cell)
		return
	_last_tap_cell = cell
	_last_tap_time = now
	_press_cell = cell
	_press_time = now
	_animate(220)
	if dinos[cell] == 1:
		_bounce(cell)
		poked.emit(cell)
		return
	if marks[cell] == AUTO:
		return
	if marks[cell] == EMPTY:
		_set_mark(cell, true)
		_drag_mode = 1
	else:
		_set_mark(cell, false)
		_drag_mode = 0

func _drag_over(cell: int) -> void:
	if _drag_mode < 0 or dinos[cell] == 1 or marks[cell] == AUTO:
		return
	if _drag_mode == 1 and marks[cell] == EMPTY:
		_set_mark(cell, true)
	elif _drag_mode == 0 and marks[cell] == MARK:
		_set_mark(cell, false)

func _set_mark(cell: int, on: bool) -> void:
	marks[cell] = MARK if on else EMPTY
	if on:
		_x_start[cell] = Time.get_ticks_msec()
		_animate(200)
	marked.emit(on)
	queue_redraw()

# --------------------------------------------------------------------- moves

func _conflicts(cell: int) -> bool:
	var r := cell / n
	var c := cell % n
	var g: int = puzzle.regions[cell]
	for i in n * n:
		if dinos[i] == 0:
			continue
		var r2 := i / n
		var c2 := i % n
		if r2 == r or c2 == c or puzzle.regions[i] == g or (absi(r2 - r) <= 1 and absi(c2 - c) <= 1):
			return true
	return false

## Attempts to place a dino. Obvious rule breaks are refused for free; a wrong
## guess on an open tile is reported so the game can take a heart.
func try_place(cell: int) -> void:
	if dinos[cell] == 1:
		return
	if _conflicts(cell):
		if marks[cell] == EMPTY:
			marks[cell] = AUTO
		_flash[cell] = [Time.get_ticks_msec(), Color(1, 1, 1, 0.55)]
		_animate(450)
		blocked.emit(cell)
		return
	if puzzle.solution[cell / n] == cell % n:
		place_dino(cell, true)
		placed.emit(cell)
	else:
		marks[cell] = MARK
		_flash[cell] = [Time.get_ticks_msec(), Color(1.0, 0.15, 0.25, 0.85)]
		_animate(450)
		shake()
		wrong.emit(cell)

func place_dino(cell: int, animate: bool, glow: bool = false) -> void:
	if dinos[cell] == 1:
		return
	dinos[cell] = 1
	marks[cell] = EMPTY
	placed_count += 1
	var s := TextureRect.new()
	s.texture = textures[puzzle.regions[cell] % textures.size()]
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Anim.idle(s, 0.035, 0.03)
	_layer.add_child(s)
	_sprites[cell] = s
	_fit_sprite(s, cell)
	var now := Time.get_ticks_msec()
	if animate:      # an egg lands, wobbles and cracks; then the dino pops out
		s.scale = Vector2.ZERO
		_eggs[cell] = now
		var tw := create_tween()
		tw.tween_interval(HATCH_MS / 1000.0)
		tw.tween_callback(func() -> void:
			_eggs.erase(cell)
			hatched.emit(cell))
		tw.tween_property(s, "scale", Vector2(1.18, 1.18), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "scale", Vector2.ONE, 0.1)
		_sweep_cell = cell
		_sweep_start = now
		if glow:
			_flash[cell] = [now, Color(1.0, 0.85, 0.2, 0.9)]
	if auto_x:
		var r := cell / n
		var c := cell % n
		var g: int = puzzle.regions[cell]
		for i in n * n:
			if dinos[i] == 1 or marks[i] == AUTO:
				continue
			var r2 := i / n
			var c2 := i % n
			if r2 == r or c2 == c or puzzle.regions[i] == g or (absi(r2 - r) <= 1 and absi(c2 - c) <= 1):
				var was_marked := marks[i] == MARK
				marks[i] = AUTO
				if animate and not was_marked:
					_x_start[i] = now + 60 + 38 * maxi(absi(r2 - r), absi(c2 - c))
	_animate(900 if animate else 0)
	queue_redraw()

func shake() -> void:
	var tw := create_tween()
	var prev := 0.0
	for v in [9.0, -9.0, 6.0, -6.0, 3.0, 0.0]:
		tw.tween_method(_set_shake, prev, v, 0.025)
		prev = v

func _set_shake(v: float) -> void:
	_shake = v
	_layer.position.x = v
	queue_redraw()

func _bounce(cell: int) -> void:
	var s: TextureRect = _sprites.get(cell)
	if s == null:
		return
	var tw := create_tween()
	tw.tween_property(s, "scale", Vector2(1.15, 0.88), 0.07)
	tw.tween_property(s, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Victory wave: every dino hops in turn.
func celebrate() -> void:
	var order := _sprites.keys()
	order.sort()
	var i := 0
	for cell in order:
		var s: TextureRect = _sprites[cell]
		var base: float = s.position.y
		var tw := create_tween()
		tw.tween_interval(0.07 * i)
		tw.tween_property(s, "position:y", base - _cell_size() * 0.28, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "position:y", base, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		i += 1

func reset() -> void:
	for cell in _sprites:
		_sprites[cell].queue_free()
	_sprites.clear()
	_x_start.clear()
	_flash.clear()
	_eggs.clear()
	marks.fill(0)
	dinos.fill(0)
	placed_count = 0
	_sweep_cell = -1
	queue_redraw()

func show_solved() -> void:
	var keep := auto_x
	auto_x = false
	for r in n:
		place_dino(r * n + puzzle.solution[r], false)
	auto_x = keep

## Cell of an unplaced dino whose region has the fewest open tiles (for hints).
func hint_cell() -> int:
	var best := -1
	var best_open := 9999
	for r in n:
		var cell: int = r * n + puzzle.solution[r]
		if dinos[cell] == 1:
			continue
		var g: int = puzzle.regions[cell]
		var open := 0
		for i in n * n:
			if puzzle.regions[i] == g and marks[i] == EMPTY and dinos[i] == 0:
				open += 1
		if open < best_open:
			best_open = open
			best = cell
	return best

func get_state() -> Dictionary:
	var m := ""
	var d := ""
	for i in n * n:
		m += str(marks[i])
		d += str(dinos[i])
	return {"m": m, "d": d}

func set_state(state: Dictionary) -> bool:
	var m := str(state.get("m", ""))
	var d := str(state.get("d", ""))
	if m.length() != n * n or d.length() != n * n:
		return false
	for i in n * n:
		if d[i] == "1" and puzzle.solution[i / n] != i % n:
			return false
	var keep := auto_x
	auto_x = false
	for i in n * n:
		if d[i] == "1":
			place_dino(i, false)
	auto_x = keep
	for i in n * n:
		if dinos[i] == 0:
			marks[i] = clampi(int(m[i]), 0, 2)
	queue_redraw()
	return true

# ------------------------------------------------------------------- drawing

func _animate(ms: int) -> void:
	_anim_until = maxi(_anim_until, Time.get_ticks_msec() + ms)

func cell_center_global(cell: int) -> Vector2:
	return global_position + cell_rect(cell).get_center()

var _idle_at: int = 0

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _anim_until + 50:
		queue_redraw()
	# every few seconds one placed dino gives a little wiggle so the board feels alive
	if interactive and now > _idle_at and not _sprites.is_empty():
		_idle_at = now + 2200 + randi() % 2000
		var s: TextureRect = _sprites.values()[randi() % _sprites.size()]
		var tw := create_tween()
		for a in [-0.16, 0.14, -0.08, 0.0]:
			tw.tween_property(s, "rotation", a, 0.09)

func _style(color: Color, radius: float) -> StyleBoxFlat:
	var key := "%s/%d" % [color.to_html(), int(radius)]
	if not _styles.has(key):
		_styles[key] = UI.box(color, int(radius))
	return _styles[key]

func _draw() -> void:
	if puzzle == null:
		return
	var now := Time.get_ticks_msec()
	var side := _side()
	var frame := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
	draw_style_box(_style(Color(0.075, 0.06, 0.17, 0.94), 34), frame)
	draw_set_transform(Vector2(_shake, 0))
	var cs := _cell_size()
	var gap := maxf(3.0, cs * 0.028)
	var radius := cs * 0.17
	var lift := maxf(4.0, cs * 0.05)
	# joins between tiles of the same region, so each region reads as one shape
	for i in (n * n if now - _intro > 260 + 90 * n else 0):
		var rect := cell_rect(i)
		var col: Color = _pal[puzzle.colors[puzzle.regions[i]] % _pal.size()]
		var join := col.darkened(0.2)
		if i % n < n - 1 and puzzle.regions[i + 1] == puzzle.regions[i]:
			draw_rect(Rect2(rect.end.x - gap - radius, rect.position.y + gap, (gap + radius) * 2.0, cs - gap * 2.0), join)
		if i / n < n - 1 and puzzle.regions[i + n] == puzzle.regions[i]:
			draw_rect(Rect2(rect.position.x + gap, rect.end.y - gap - radius, cs - gap * 2.0, (gap + radius) * 2.0), join)
	# glossy candy tiles: soft shadow, darker side, bright top face, shine
	for i in n * n:
		var col: Color = _pal[puzzle.colors[puzzle.regions[i]] % _pal.size()]
		var k := clampf((float(now - _intro) - 45.0 * (i / n + i % n)) / 260.0, 0.0, 1.0)
		if k <= 0.0:
			continue
		k = 1.0 + 2.7 * pow(k - 1.0, 3) + 1.7 * pow(k - 1.0, 2)      # ease-out-back drop-in
		var rect := cell_rect(i).grow(-gap)
		rect = rect.grow(-(1.0 - k) * rect.size.x * 0.5)
		var sink := 0.0
		if i == _press_cell:
			sink = lift * clampf(1.0 - float(now - _press_time) / 180.0, 0.0, 1.0)
		draw_style_box(_style(Color(0.02, 0.01, 0.08, 0.35), radius), Rect2(rect.position + Vector2(0, lift * 0.7), rect.size))
		draw_style_box(_style(col.darkened(0.34), radius), rect)
		var top := Rect2(rect.position + Vector2(0, sink), Vector2(rect.size.x, rect.size.y - lift))
		draw_style_box(_style(col, radius), top)
		draw_style_box(_style(col.lightened(0.16), radius * 0.8), Rect2(top.position + top.size * Vector2(0.06, 0.05), top.size * Vector2(0.88, 0.62)))
		draw_style_box(_style(Color(1, 1, 1, 0.34), radius * 0.6), Rect2(top.position + top.size * Vector2(0.13, 0.09), top.size * Vector2(0.74, 0.2)))
		draw_circle(top.position + top.size * Vector2(0.2, 0.2), top.size.x * 0.045, Color(1, 1, 1, 0.7))
		draw_style_box(_style(Color(0, 0, 0, 0.08), radius * 0.6), Rect2(top.position + top.size * Vector2(0.1, 0.76), top.size * Vector2(0.8, 0.16)))
		if patterns:
			_draw_pattern(top, puzzle.colors[puzzle.regions[i]])
	# placement sweep along the row and column
	if _sweep_cell >= 0:
		var t := float(now - _sweep_start) / 420.0
		if t < 1.0:
			var a := 0.3 * (1.0 - t)
			var sr := cell_rect(_sweep_cell)
			var o := _origin()
			draw_rect(Rect2(o.x, sr.position.y, cs * n, cs), Color(1, 1, 1, a))
			draw_rect(Rect2(sr.position.x, o.y, cs, cs * n), Color(1, 1, 1, a))
		else:
			_sweep_cell = -1
	for i in n * n:
		if dinos[i] == 1 or marks[i] == EMPTY:
			continue
		var k := 1.0
		if _x_start.has(i):
			var t2 := float(now - int(_x_start[i])) / 160.0
			if t2 < 0.0:
				continue
			if t2 < 1.0:
				k = 0.5 + 0.5 * (1.0 + 2.2 * pow(t2 - 1.0, 3) + 1.2 * pow(t2 - 1.0, 2))
			else:
				_x_start.erase(i)
		var center := cell_rect(i).get_center() - Vector2(0, lift * 0.5)
		var arm := cs * 0.17 * k
		var ink := Color(0.14, 0.1, 0.28, 0.78 if marks[i] == MARK else 0.42)
		var w := maxf(4.0, cs * 0.075)
		draw_line(center - Vector2(arm, arm), center + Vector2(arm, arm), ink, w, true)
		draw_line(center + Vector2(-arm, arm), center + Vector2(arm, -arm), ink, w, true)
	for cell in _eggs:
		_draw_egg(cell, float(now - int(_eggs[cell])) / HATCH_MS)
	for cell in _flash.keys():
		var t3 := float(now - int(_flash[cell][0])) / 450.0
		if t3 >= 1.0:
			_flash.erase(cell)
			continue
		var fc: Color = _flash[cell][1]
		fc.a *= 1.0 - t3
		draw_style_box(_style(fc, radius), cell_rect(cell).grow(-gap))
	draw_set_transform(Vector2.ZERO)

## Egg that drops onto a tile, wobbles harder and harder, then cracks.
func _draw_egg(cell: int, t: float) -> void:
	var cs := _cell_size()
	var c := cell_rect(cell).get_center()
	var drop := 1.0 - clampf(t / 0.25, 0.0, 1.0)
	var wob := sin(t * 34.0) * 0.28 * clampf((t - 0.2) / 0.8, 0.0, 1.0)
	var col: Color = _pal[puzzle.colors[puzzle.regions[cell]] % _pal.size()]
	draw_set_transform(c + Vector2(_shake, cs * 0.3 - drop * cs * 0.5), wob, Vector2(1.0 + 0.12 * drop, 1.0 - 0.12 * drop))
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		var wide := 0.27 - 0.05 * maxf(0.0, -sin(a))       # narrower at the top
		pts.append(Vector2(cos(a) * wide, sin(a) * 0.34 - 0.36) * cs)
	draw_colored_polygon(pts, Color("fff6dd"))
	for spot in [Vector2(-0.1, -0.42), Vector2(0.11, -0.28), Vector2(-0.03, -0.14), Vector2(0.1, -0.52)]:
		draw_circle(spot * cs, cs * 0.045, col.darkened(0.1))
	draw_circle(Vector2(-0.1, -0.52) * cs, cs * 0.04, Color(1, 1, 1, 0.8))
	if t > 0.55:      # crack
		var crack := PackedVector2Array([Vector2(-0.24, -0.36), Vector2(-0.12, -0.3), Vector2(-0.04, -0.4), Vector2(0.06, -0.3), Vector2(0.15, -0.38), Vector2(0.25, -0.33)])
		for k in crack.size():
			crack[k] *= cs
		draw_polyline(crack, Color(0.3, 0.2, 0.25, 0.9), maxf(3.0, cs * 0.03), true)
	draw_set_transform(Vector2(_shake, 0))

func _draw_pattern(r: Rect2, kind: int) -> void:
	var ink := Color(0.1, 0.05, 0.25, 0.2)
	var c := r.get_center()
	var u := r.size.x * 0.2
	var w := maxf(2.0, r.size.x * 0.035)
	match kind:
		0:
			draw_line(c + Vector2(-u, u), c + Vector2(u, -u), ink, w, true)
		1:
			draw_circle(c, u * 0.55, ink)
		2:
			draw_line(c - Vector2(u, 0), c + Vector2(u, 0), ink, w, true)
			draw_line(c - Vector2(0, u), c + Vector2(0, u), ink, w, true)
		3:
			draw_arc(c, u * 0.8, 0.0, TAU, 20, ink, w, true)
		4:
			draw_line(c - Vector2(u, u * 0.5), c + Vector2(u, -u * 0.5), ink, w, true)
			draw_line(c - Vector2(u, -u * 0.5), c + Vector2(u, u * 0.5), ink, w, true)
		5:
			draw_rect(Rect2(c - Vector2(u, u) * 0.6, Vector2(u, u) * 1.2), ink, false, w)
		6:
			draw_line(c - Vector2(u, u), c + Vector2(u, u), ink, w, true)
		7:
			draw_circle(c - Vector2(u * 0.7, 0), u * 0.3, ink)
			draw_circle(c + Vector2(u * 0.7, 0), u * 0.3, ink)
		8:
			draw_colored_polygon(PackedVector2Array([c - Vector2(0, u), c + Vector2(u, u * 0.8), c + Vector2(-u, u * 0.8)]), ink)
