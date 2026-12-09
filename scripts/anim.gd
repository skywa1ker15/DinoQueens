extends RefCounted
## Procedural dino animation: a vertex shader makes any sprite breathe and sway from
## its feet, and Walker lets a dino stroll, hop and react to taps.

const UI = preload("res://scripts/ui.gd")
const CODE := """
shader_type canvas_item;
uniform float phase = 0.0;
uniform float speed = 2.4;
uniform vec2 sway = vec2(0.0);    // x: sideways lean in px at the head, y: breathing stretch in px
void vertex() {
	float h = 1.0 - UV.y;
	float t = TIME * speed + phase;
	VERTEX.x += sin(t) * sway.x * h;
	VERTEX.y -= (sin(t * 2.0) * 0.5 + 0.5) * sway.y * h;
}
"""

static var _shader: Shader = null

## Gives `t` a looping idle. `lean` and `breath` are fractions of the sprite's height.
static func idle(t: TextureRect, lean: float = 0.03, breath: float = 0.025, speed: float = 2.4) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("phase", randf() * TAU)
	m.set_shader_parameter("speed", speed * randf_range(0.85, 1.15))
	t.material = m
	var fit := func() -> void: m.set_shader_parameter("sway", Vector2(t.size.y * lean, t.size.y * breath))
	t.resized.connect(fit)
	fit.call()

## A dino that walks back and forth along the bottom of its parent and jumps when tapped.
class Walker extends Control:
	const SIDE := 150.0
	var texture: Texture2D
	var start: float = 0.5      # starting position, 0..1 across the parent
	var _pic: TextureRect
	var _x: float = -1.0
	var _dir: float = 1.0
	var _pause: float = 0.0
	var _t: float = 0.0
	var _jump: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic = UI.image(texture, int(SIDE))
		_pic.size = Vector2(SIDE, SIDE)
		_pic.mouse_filter = Control.MOUSE_FILTER_STOP
		_pic.gui_input.connect(_on_input)
		add_child(_pic)
		load("res://scripts/anim.gd").idle(_pic, 0.04, 0.03, 3.0)
		_dir = 1.0 if randf() < 0.5 else -1.0
		_t = randf() * 10.0

	func _on_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and _jump <= 0.0:
			_jump = 0.55
			Sfx.play("pop", randf_range(0.9, 1.3))
			Sfx.buzz(15)

	func _process(delta: float) -> void:
		var area: Vector2 = get_parent().size
		if area.x < SIDE:
			return
		if _x < 0.0:
			_x = (area.x - SIDE) * start
		_t += delta
		var hop := 0.0
		if _pause > 0.0:
			_pause -= delta
		else:
			_x += _dir * 70.0 * delta
			hop = absf(sin(_t * 7.0)) * 12.0
			if _x <= 0.0 or _x >= area.x - SIDE:
				_dir = -_dir
				_x = clampf(_x, 0.0, area.x - SIDE)
			elif randf() < delta * 0.25:
				_pause = randf_range(0.8, 2.4)
				if randf() < 0.5:
					_dir = -_dir
		if _jump > 0.0:
			_jump -= delta
			hop += sin((1.0 - _jump / 0.55) * PI) * 110.0
		_pic.flip_h = _dir < 0.0
		_pic.position = Vector2(_x, area.y - SIDE - hop + 6.0)
