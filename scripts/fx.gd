extends RefCounted
## One-shot visual effects: particle bursts, comic call-outs, floating text, flashes.

const UI = preload("res://scripts/ui.gd")

class Starburst extends Control:
	var fill := Color("ffd23f")
	func _draw() -> void:
		var pts := PackedVector2Array()
		var c := size * 0.5
		for i in 28:
			var r := (size.x * 0.5) if i % 2 == 0 else (size.x * 0.36)
			var a := TAU * i / 28.0
			pts.append(c + Vector2(cos(a) * r, sin(a) * r * (size.y / size.x)))
		draw_colored_polygon(pts, fill)
		pts.append(pts[0])
		draw_polyline(pts, Color("2a1b4d"), 8.0, true)

static func burst(parent: Node, pos: Vector2, colors: Array, amount: int = 16, speed: float = 520.0, texture: Texture2D = null, scale: float = 0.5) -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = 20
	p.texture = texture if texture != null else UI.dot()
	p.amount = amount
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 900)
	p.damping_min = 200.0
	p.damping_max = 400.0
	p.scale_amount_min = scale * 0.5
	p.scale_amount_max = scale
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	if not colors.is_empty():
		var g := Gradient.new()
		var offs := PackedFloat32Array()
		var cols := PackedColorArray()
		for i in colors.size():
			offs.append(float(i) / maxf(1.0, colors.size() - 1.0))
			cols.append(colors[i])
		g.offsets = offs
		g.colors = cols
		p.color_initial_ramp = g
	parent.add_child(p)
	p.emitting = true
	parent.get_tree().create_timer(1.2).timeout.connect(p.queue_free)

## Comic-book call-out ("NICE!", "x4 COMBO") that pops, wobbles and fades.
static func comic(parent: Control, pos: Vector2, text: String, fill: Color = Color("ffd23f"), width: float = 420.0) -> void:
	var b := Starburst.new()
	b.fill = fill
	b.size = Vector2(width, width * 0.62)
	b.position = pos - b.size * 0.5
	b.position.x = clampf(b.position.x, 0.0, maxf(0.0, parent.size.x - b.size.x))
	b.pivot_offset = b.size * 0.5
	b.z_index = 30
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, int(width * 0.15), Color.WHITE, 14)
	l.add_theme_constant_override("outline_size", 14)
	l.add_theme_color_override("font_outline_color", UI.INK)
	l.size = b.size
	b.add_child(l)
	parent.add_child(b)
	b.scale = Vector2(0.2, 0.2)
	b.rotation = -0.25
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.12, 1.12), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b, "rotation", -0.08, 0.14)
	tw.tween_property(b, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(0.45)
	tw.tween_property(b, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(b, "position:y", b.position.y - 60.0, 0.25)
	tw.tween_callback(b.queue_free)

static func float_text(parent: Control, pos: Vector2, text: String, color: Color = Color("ffd23f"), size: int = 52) -> void:
	var l := UI.label(text, size, color)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", UI.INK)
	l.z_index = 30
	parent.add_child(l)
	l.reset_size()
	l.position = pos - l.size * 0.5
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 110.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)

## Brief full-screen colour wash (damage, level-up).
static func flash(parent: Control, color: Color, time: float = 0.35) -> void:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.z_index = 25
	parent.add_child(r)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, time)
	tw.tween_callback(r.queue_free)

static func pulse(node: Control, amount: float = 1.06, period: float = 0.6) -> void:
	node.resized.connect(func() -> void: node.pivot_offset = node.size * 0.5)
	var tw := node.create_tween().set_loops()
	tw.tween_property(node, "scale", Vector2(amount, amount), period).set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "scale", Vector2.ONE, period).set_trans(Tween.TRANS_SINE)
