extends Control
## Home-screen playpen with the original dino art. Tap a dino to make it jump, pick one up
## and toss it, or tap the ground to drop a berry that the nearest dino runs over to eat.

const UI = preload("res://scripts/ui.gd")
const FX = preload("res://scripts/fx.gd")
const Anim = preload("res://scripts/anim.gd")

const ROARS := ["Rawr!", "Roar!", "Hi!", "Hehe!", "Play?"]
const GRAVITY := 2800.0

var ids: Array = ["trex"]      ## dino ids; the first is the big one in the middle
var pets: Array = []
var treats: Array = []         ## each: {"pos": Vector2, "vy": float, "landed": bool}
var pokes: int = 0             ## counters read by the play test
var throws: int = 0
var fed: int = 0

var _held = null
var _grab := Vector2.ZERO
var _moved: float = 0.0
var _last := Vector2.ZERO
var _last_ms: int = 0
var _vel := Vector2.ZERO
var _hint: Label

class Pet extends TextureRect:
	var side: float = 160.0
	var x: float = -1.0          # centre, in playpen coordinates
	var h: float = 0.0           # height of the feet above the ground
	var vx: float = 0.0
	var vy: float = 0.0
	var dir: float = 1.0
	var state: String = "walk"   # walk, held, air, hop
	var wait: float = 0.0
	var t: float = 0.0
	var home: float = 0.5        # resting place, 0..1 across the playpen
	var roam: float = 1.0        # how far it wanders, as a share of the width
	var jt: float = 0.0
	var hops: int = 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var places := [[0.5, 0.3, 280.0], [0.16, 1.0, 165.0], [0.84, 1.0, 165.0]]
	for i in mini(ids.size(), places.size()):
		var p := Pet.new()
		p.texture = UI.dino_tex(str(ids[i]))
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.home = places[i][0]
		p.roam = places[i][1]
		p.side = places[i][2]
		p.size = Vector2(p.side, p.side)
		p.pivot_offset = p.size * 0.5
		p.dir = 1.0 if randf() < 0.5 else -1.0
		p.t = randf() * 10.0
		add_child(p)
		Anim.idle(p, 0.04, 0.03, 2.6)
		pets.append(p)
	_hint = UI.label("Tap me  ·  Pick me up  ·  Tap the ground to feed me", 28, UI.LILAC)
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_child(_hint)

func _ground() -> float:
	return size.y - 10.0

func _centre(p) -> Vector2:
	return Vector2(p.x, _ground() - p.h - p.side * 0.5)

func _used() -> void:
	if _hint != null:
		var gone := _hint
		_hint = null
		var tw := create_tween()
		tw.tween_property(gone, "modulate:a", 0.0, 0.4)
		tw.tween_callback(gone.queue_free)

func _pet_at(at: Vector2):
	for i in range(pets.size() - 1, -1, -1):
		if _centre(pets[i]).distance_to(at) < pets[i].side * 0.48:
			return pets[i]
	return null

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_moved = 0.0
			_last = event.position
			_last_ms = Time.get_ticks_msec()
			_vel = Vector2.ZERO
			_held = _pet_at(event.position)
			if _held != null:
				_grab = event.position - _centre(_held)
				_held.state = "held"
				_held.rotation = 0.0
		else:
			var p = _held
			_held = null
			if p == null:
				if _moved < 16.0:
					drop_treat(event.position)
			elif _moved < 16.0:
				p.state = "walk"
				poke(p)
			else:
				toss(p, _vel)
	elif event is InputEventMouseMotion and _held != null:
		var step: Vector2 = event.position - _last
		var now := Time.get_ticks_msec()
		var dt := maxf(0.008, (now - _last_ms) / 1000.0)
		_last = event.position
		_last_ms = now
		_moved += step.length()
		_vel = _vel.lerp(step / dt, 0.5)
		var c: Vector2 = event.position - _grab
		_held.x = clampf(c.x, _held.side * 0.5, size.x - _held.side * 0.5)
		_held.h = maxf(0.0, _ground() - _held.side * 0.5 - c.y)
		_held.rotation = clampf(step.x * 0.02, -0.35, 0.35)
		if absf(step.x) > 2.0:
			_held.dir = signf(step.x)

func _say(p, text: String) -> void:
	FX.float_text(self, _centre(p) - Vector2(0, p.side * 0.6), text, Color("ffd66b"), 52)

func poke(p) -> void:
	_used()
	pokes += 1
	_hop(p, 1)
	Sfx.play("pop", randf_range(0.85, 1.3))
	Sfx.buzz(20)
	_say(p, ROARS[randi() % ROARS.size()])

func toss(p, velocity: Vector2) -> void:
	_used()
	throws += 1
	p.vx = clampf(velocity.x, -1700.0, 1700.0)
	p.vy = clampf(-velocity.y, -400.0, 2000.0)
	p.state = "air"
	Sfx.play("whoosh", 1.2)
	_say(p, "Wheee!")

func drop_treat(at: Vector2) -> void:
	if treats.size() >= 3:
		return
	_used()
	treats.append({"pos": Vector2(clampf(at.x, 30.0, size.x - 30.0), minf(at.y, _ground() - 20.0)), "vy": 0.0, "landed": false})
	Sfx.play("tap", 1.3)

func _hop(p, count: int) -> void:
	p.state = "hop"
	p.jt = 0.0
	p.hops = count

func _squash(p) -> void:
	var tw: Tween = p.create_tween()
	tw.tween_property(p, "scale", Vector2(1.2, 0.8), 0.07)
	tw.tween_property(p, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## The landed berry this dino should run to (each berry goes to its nearest free dino).
func _treat_for(p) -> Variant:
	for tr in treats:
		if not tr["landed"]:
			continue
		var best = null
		var best_d := INF
		for q in pets:
			if q.state == "walk" and absf(q.x - tr["pos"].x) < best_d:
				best_d = absf(q.x - tr["pos"].x)
				best = q
		if best == p:
			return tr
	return null

func _process(delta: float) -> void:
	if size.x < 100.0:
		return
	var ground := _ground()
	for tr in treats:
		if not tr["landed"]:
			tr["vy"] += GRAVITY * delta
			tr["pos"].y += tr["vy"] * delta
			if tr["pos"].y >= ground - 14.0:
				tr["pos"].y = ground - 14.0
				tr["landed"] = true
	for p in pets:
		if p.x < 0.0:
			p.x = size.x * p.home
		p.t += delta
		var half: float = p.side * 0.5
		var hop := 0.0
		match p.state:
			"held":
				pass
			"air":
				p.vy -= GRAVITY * delta
				p.h += p.vy * delta
				p.x += p.vx * delta
				if absf(p.vx) > 250.0:
					p.rotation += signf(p.vx) * 7.0 * delta
				if p.x < half or p.x > size.x - half:
					p.x = clampf(p.x, half, size.x - half)
					p.vx = -p.vx * 0.6
				if p.h <= 0.0:
					p.h = 0.0
					if p.vy < -700.0:      # bounce
						p.vy = -p.vy * 0.42
						p.vx *= 0.6
						Sfx.play("thud", 1.4, -8.0)
					else:
						p.state = "walk"
						p.rotation = 0.0
						p.wait = 0.5
					_squash(p)
			"hop":
				p.jt += delta / 0.48
				p.h = sin(minf(p.jt, 1.0) * PI) * p.side * 0.55
				if p.jt >= 1.0:
					p.h = 0.0
					p.hops -= 1
					p.jt = 0.0
					_squash(p)
					if p.hops <= 0:
						p.state = "walk"
			_:
				var snack: Variant = _treat_for(p)
				if snack != null:
					var dx: float = snack["pos"].x - p.x
					if absf(dx) < p.side * 0.22:
						treats.erase(snack)
						fed += 1
						Sfx.play("plop", 1.2)
						Sfx.buzz(20)
						FX.burst(self, _centre(p), [Color("ff8fab"), Color.WHITE], 8, 320.0, UI.tex("heart"), 0.28)
						_say(p, "Yum!")
						_hop(p, 2)
					else:
						p.dir = signf(dx)
						p.x += p.dir * 320.0 * delta
						hop = absf(sin(p.t * 13.0)) * 18.0
				elif p.wait > 0.0:
					p.wait -= delta
				else:
					p.x += p.dir * 70.0 * delta
					hop = absf(sin(p.t * 7.0)) * 12.0
					var lo: float = maxf(half, size.x * (p.home - p.roam * 0.5))
					var hi: float = minf(size.x - half, size.x * (p.home + p.roam * 0.5))
					if p.x < lo:
						p.dir = 1.0
					elif p.x > hi:
						p.dir = -1.0
					elif randf() < delta * 0.25:
						p.wait = randf_range(0.8, 2.4)
						if randf() < 0.5:
							p.dir = -p.dir
		p.flip_h = p.dir < 0.0
		p.position = Vector2(p.x - half, ground - p.side - p.h - hop + 8.0)
	queue_redraw()

func _draw() -> void:
	var ground := _ground()
	for p in pets:
		if p.x < 0.0:
			continue
		var k := 1.0 - minf(p.h / 700.0, 0.6)
		draw_set_transform(Vector2(p.x, ground + 2.0), 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, p.side * 0.36 * k, Color(0.03, 0.02, 0.12, 0.34 * k))
	draw_set_transform(Vector2.ZERO)
	for tr in treats:
		var c: Vector2 = tr["pos"]
		draw_circle(c, 15.0, Color("ff4f79"))
		draw_circle(c + Vector2(9, 3), 11.0, Color("e63965"))
		draw_circle(c + Vector2(-5, -5), 4.0, Color(1, 1, 1, 0.75))
		draw_colored_polygon(PackedVector2Array([c + Vector2(2, -12), c + Vector2(16, -24), c + Vector2(8, -10)]), Color("5fd068"))
