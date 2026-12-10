extends SubViewportContainer
## Interactive 3D dinos for the home screen. The models are built from simple shapes at
## run time (no model files). Drag a dino to spin it, tap it to make it jump and roar.

const FX = preload("res://scripts/fx.gd")

## Look of each dino: body colour, belly colour, accent colour and a special feature.
const SPECIES := {
	"trex": ["5fd068", "d8f5a2", "2f9e44", "spikes"],
	"triceratops": ["4cc9c0", "d5f7ee", "ff8fab", "horns"],
	"stego": ["ff9f45", "ffe3b0", "e8590c", "plates"],
	"bronto": ["7c8cff", "dfe3ff", "5661d6", "neck"],
	"ptero": ["ef6fb0", "ffd9ec", "ffd43b", "wings"],
	"royal": ["5fd068", "d8f5a2", "ffd43b", "crown"],
	"astronaut": ["f1f3f9", "ffffff", "5ad1ff", "helmet"],
	"ninja": ["3b3f6b", "8d93c9", "ff5f7e", "band"],
	"wizard": ["a985ff", "e9dcff", "6d3fd6", "hat"],
	"rainbow": ["ff8fc7", "fff3a6", "5ad1ff", "rainbow"],
	"winter": ["9bdcff", "ffffff", "ff5f7e", "scarf"],
}
const ROARS := ["Rawr!", "Roar!", "Grr!", "Hi!", "Wheee!", "Play?"]

var ids: Array = ["trex"]      ## up to three dino ids; the first stands in the middle
var taps: int = 0              ## how many times a dino was tapped (read by the play test)
var dinos: Array = []

var _vp: SubViewport
var _cam: Camera3D
var _active = null
var _moved: float = 0.0
var _last := Vector2.ZERO
static var _mats := {}

static func mat(color: Color, rough: float = 0.5, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s/%.2f/%.2f" % [color.to_html(), rough, alpha]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color, alpha)
		m.roughness = rough
		m.rim_enabled = true
		m.rim = 0.4
		m.rim_tint = 0.5
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.74, 1.0)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -32, 0)
	sun.light_energy = 1.15
	_vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 140, 0)
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 0.35
	_vp.add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 34.0
	_cam.position = Vector3(0, 2.5, 7.4)
	_vp.add_child(_cam)
	_cam.look_at(Vector3(0, 1.72, 0))
	# glass pedestal under the middle dino
	var stage := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.75
	disc.bottom_radius = 1.95
	disc.height = 0.22
	stage.mesh = disc
	stage.material_override = mat(Color("b9a8ff"), 0.25, 0.55)
	stage.position.y = -0.11
	_vp.add_child(stage)
	var spots := [[Vector3(0, 0, 0), 1.0, 0.0], [Vector3(-2.5, 0, -0.6), 0.66, 0.5], [Vector3(2.5, 0, -0.6), 0.66, -0.5]]
	for i in mini(ids.size(), spots.size()):
		var d := Dino.new()
		d.build(str(ids[i]))
		d.position = spots[i][0]
		d.scale = Vector3.ONE * float(spots[i][1])
		d.home_yaw = float(spots[i][2])
		d.yaw = d.home_yaw
		d.phase = i * 1.7
		_vp.add_child(d)
		dinos.append(d)

## Where a dino appears inside this control.
func screen_pos(d) -> Vector2:
	return _cam.unproject_position(d.global_position + Vector3(0, 1.5 * d.scale.y, 0))

func _pick(at: Vector2):
	var best = null
	var best_d := 1e9
	for d in dinos:
		var dist: float = screen_pos(d).distance_to(at) / d.scale.y
		if dist < best_d:
			best_d = dist
			best = d
	return best if best_d < size.y * 0.5 else null

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_active = _pick(event.position)
			_moved = 0.0
			_last = event.position
			if _active != null:
				_active.held = true
		elif _active != null:
			_active.held = false
			if _moved < 14.0:
				poke(_active)
			_active = null
	elif event is InputEventMouseMotion and _active != null:
		var step: Vector2 = event.position - _last
		_last = event.position
		_moved += absf(step.x) + absf(step.y)
		_active.yaw += step.x * 0.011
		_active.spin = step.x * 0.5

func poke(d) -> void:
	taps += 1
	d.jump()
	Sfx.play("pop", 0.85 + randf() * 0.4)
	Sfx.buzz(20)
	FX.float_text(self, screen_pos(d) - Vector2(0, 150.0 * d.scale.y + 40.0), ROARS[randi() % ROARS.size()], Color("ffd66b"), 56)

class Dino extends Node3D:
	var yaw: float = 0.0
	var home_yaw: float = 0.0
	var spin: float = 0.0
	var held: bool = false
	var phase: float = 0.0
	var jumps: int = 0
	var _t: float = 0.0
	var _jump: float = -1.0
	var _rest: float = 0.0
	var _body: Node3D
	var _head: Node3D
	var _tail: Array = []
	var _arms: Array = []
	var _lids: Array = []
	var _shadow: MeshInstance3D
	var _blink_at: float = 2.0

	func _part(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO, rough: float = 0.5, alpha: float = 1.0) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = load("res://scripts/dino3d.gd").mat(color, rough, alpha)
		m.position = pos
		m.scale = scl
		m.rotation = rot
		parent.add_child(m)
		return m

	func _ball(r: float = 1.0) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 28
		s.rings = 14
		return s

	func _cone(r: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = r
		c.height = h
		c.radial_segments = 14
		return c

	func _tube(r: float, h: float) -> CapsuleMesh:
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		return c

	func build(id: String) -> void:
		var sp: Array = SPECIES.get(id, SPECIES["trex"])
		var col := Color(str(sp[0]))
		var belly := Color(str(sp[1]))
		var acc := Color(str(sp[2]))
		var feat: String = sp[3]
		var dark := col.darkened(0.18)
		var white := Color("ffffff")
		var ink := Color("1b1633")
		_shadow = MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 1.15
		sm.bottom_radius = 1.15
		sm.height = 0.02
		_shadow.mesh = sm
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.05, 0.03, 0.15, 0.35)
		_shadow.material_override = smat
		_shadow.position.y = 0.03
		add_child(_shadow)
		_body = Node3D.new()
		add_child(_body)
		_part(_body, _ball(), col, Vector3(0, 1.15, 0), Vector3(0.95, 1.05, 0.9))
		_part(_body, _ball(), belly, Vector3(0, 1.02, 0.36), Vector3(0.7, 0.8, 0.62))
		for sx in [-1.0, 1.0]:
			_part(_body, _tube(0.27, 0.8), dark, Vector3(0.46 * sx, 0.38, 0.05))
			_part(_body, _ball(), dark, Vector3(0.46 * sx, 0.12, 0.3), Vector3(0.34, 0.16, 0.5))
			for toe in [-0.16, 0.0, 0.16]:
				_part(_body, _ball(), white, Vector3(0.46 * sx + toe, 0.1, 0.74), Vector3(0.07, 0.07, 0.09), Vector3.ZERO, 0.3)
			var arm := Node3D.new()
			arm.position = Vector3(0.78 * sx, 1.5, 0.35)
			_body.add_child(arm)
			_part(arm, _tube(0.12, 0.52), col, Vector3(0, -0.12, 0.16), Vector3.ONE, Vector3(-0.9, 0, 0))
			_arms.append(arm)
		# tail: a chain of shrinking balls so it can wag
		var parent: Node3D = _body
		var at := Vector3(0, 0.78, -0.72)
		for i in 5:
			var seg := Node3D.new()
			seg.position = at
			parent.add_child(seg)
			_part(seg, _ball(), col, Vector3.ZERO, Vector3.ONE * (0.5 * pow(0.78, i)))
			_tail.append(seg)
			parent = seg
			at = Vector3(0, 0.05, -0.4 * pow(0.8, i))
		# head
		var tall: bool = feat == "neck"
		_head = Node3D.new()
		_head.position = Vector3(0, 3.15 if tall else 2.42, 0.55 if tall else 0.22)
		_body.add_child(_head)
		if tall:
			_part(_body, _tube(0.36, 1.7), col, Vector3(0, 2.25, 0.36), Vector3.ONE, Vector3(0.22, 0, 0))
		_part(_head, _ball(), col, Vector3.ZERO, Vector3(0.8, 0.74, 0.76))
		var beak: bool = feat == "wings"
		_part(_head, _ball(), acc if beak else col.lightened(0.08), Vector3(0, -0.16, 0.58), Vector3(0.52, 0.36, 0.72 if beak else 0.5))
		for sx in [-1.0, 1.0]:
			_part(_head, _ball(), white, Vector3(0.36 * sx, 0.2, 0.56), Vector3.ONE * 0.21, Vector3.ZERO, 0.2)
			_part(_head, _ball(), ink, Vector3(0.37 * sx, 0.2, 0.7), Vector3.ONE * 0.125, Vector3.ZERO, 0.15)
			_part(_head, _ball(), white, Vector3(0.33 * sx + 0.05, 0.27, 0.8), Vector3.ONE * 0.04, Vector3.ZERO, 0.1)
			_part(_head, _ball(), Color("ff8fab"), Vector3(0.56 * sx, -0.08, 0.42), Vector3(0.14, 0.1, 0.1), Vector3.ZERO, 0.7)
			_part(_head, _ball(), ink, Vector3(0.14 * sx, -0.02, 1.04 if not beak else 1.24), Vector3.ONE * 0.035)
			if not beak:
				_part(_head, _cone(0.05, 0.13), white, Vector3(0.2 * sx, -0.47, 0.84), Vector3.ONE, Vector3(PI, 0, 0), 0.3)
			var lid := _part(_head, _ball(), dark, Vector3(0.36 * sx, 0.2, 0.585), Vector3(0.225, 0.001, 0.225))
			_lids.append(lid)
		# back ridge
		var ridge := [[_head, Vector3(0, 0.72, -0.1), -0.25], [_head, Vector3(0, 0.5, -0.52), -0.95],
			[_body, Vector3(0, 1.95, -0.62), -0.75], [_body, Vector3(0, 1.45, -0.9), -1.25], [_body, Vector3(0, 0.98, -0.98), -1.6]]
		var rainbow := ["ff5f7e", "ffa24a", "ffd43b", "5fd068", "5ad1ff"]
		if feat in ["spikes", "crown", "rainbow", "scarf", "band", "helmet"]:
			for i in ridge.size():
				if (feat == "crown" or feat == "helmet") and i == 0:
					continue
				var rc := Color(str(rainbow[i])) if feat == "rainbow" else acc if feat == "spikes" else dark
				_part(ridge[i][0], _cone(0.15, 0.36), rc, ridge[i][1], Vector3.ONE, Vector3(float(ridge[i][2]), 0, 0))
		match feat:
			"plates":
				for i in ridge.size():
					_part(ridge[i][0], _cone(0.34, 0.62), acc, ridge[i][1], Vector3(0.3, 1, 1), Vector3(float(ridge[i][2]), 0, 0))
				for sx in [-1.0, 1.0]:
					_part(_tail[4], _cone(0.05, 0.3), Color("fff3d6"), Vector3(0.12 * sx, 0.1, 0), Vector3.ONE, Vector3(0, 0, -0.9 * sx))
			"horns":
				_part(_head, _ball(), acc, Vector3(0, 0.22, -0.42), Vector3(1.1, 1.0, 0.16))
				for sx in [-1.0, 1.0]:
					_part(_head, _cone(0.1, 0.55), Color("fff3d6"), Vector3(0.3 * sx, 0.72, 0.3), Vector3.ONE, Vector3(0.45, 0, -0.2 * sx), 0.3)
				_part(_head, _cone(0.08, 0.3), Color("fff3d6"), Vector3(0, 0.15, 1.0), Vector3.ONE, Vector3(0.7, 0, 0), 0.3)
			"wings":
				for sx in [-1.0, 1.0]:
					_part(_body, _ball(), acc.lerp(col, 0.4), Vector3(1.25 * sx, 1.7, -0.1), Vector3(0.85, 0.06, 0.5), Vector3(0, 0, 0.45 * sx))
				_part(_head, _cone(0.16, 0.7), acc, Vector3(0, 0.5, -0.55), Vector3.ONE, Vector3(-1.1, 0, 0))
			"crown":
				var band := CylinderMesh.new()
				band.top_radius = 0.36
				band.bottom_radius = 0.3
				band.height = 0.2
				_part(_head, band, acc, Vector3(0, 0.78, 0), Vector3.ONE, Vector3.ZERO, 0.25)
				for k in 6:
					var a := TAU * k / 6.0
					_part(_head, _cone(0.08, 0.22), acc, Vector3(sin(a) * 0.32, 0.97, cos(a) * 0.32), Vector3.ONE, Vector3.ZERO, 0.25)
				_part(_head, _ball(), Color("ff5f7e"), Vector3(0, 0.8, 0.34), Vector3.ONE * 0.07, Vector3.ZERO, 0.15)
			"helmet":
				_part(_head, _ball(), Color("e6f6ff"), Vector3(0, 0.02, 0.1), Vector3.ONE * 1.12, Vector3.ZERO, 0.05, 0.16)
				var ring := TorusMesh.new()
				ring.inner_radius = 0.62
				ring.outer_radius = 0.86
				_part(_body, ring, Color("cfd6ea"), Vector3(0, 1.95, 0.12), Vector3(1, 0.6, 1), Vector3.ZERO, 0.3)
			"band":
				var hb := TorusMesh.new()
				hb.inner_radius = 0.66
				hb.outer_radius = 0.82
				_part(_head, hb, acc, Vector3(0, 0.36, 0), Vector3(1, 0.9, 0.96), Vector3(0.12, 0, 0))
				for sx in [-1.0, 1.0]:
					_part(_head, _ball(), acc, Vector3(0.12 * sx, 0.3, -0.92), Vector3(0.07, 0.03, 0.3), Vector3(0.5, 0.3 * sx, 0))
			"hat":
				var brim := CylinderMesh.new()
				brim.top_radius = 0.75
				brim.bottom_radius = 0.75
				brim.height = 0.06
				_part(_head, brim, acc, Vector3(0, 0.62, 0), Vector3.ONE, Vector3(-0.12, 0, 0))
				_part(_head, _cone(0.48, 1.15), acc, Vector3(0, 1.2, -0.07), Vector3.ONE, Vector3(-0.12, 0, 0))
				_part(_head, _ball(), Color("ffd43b"), Vector3(0, 0.95, 0.4), Vector3.ONE * 0.09, Vector3.ZERO, 0.2)
			"scarf":
				var sc := TorusMesh.new()
				sc.inner_radius = 0.5
				sc.outer_radius = 0.8
				_part(_body, sc, acc, Vector3(0, 1.98, 0.14), Vector3(1, 0.75, 1))
				_part(_body, _ball(), acc, Vector3(0.42, 1.62, 0.72), Vector3(0.14, 0.34, 0.07), Vector3(0, 0, 0.25))
				_part(_head, _cone(0.42, 0.6), acc, Vector3(0, 0.9, -0.05), Vector3.ONE, Vector3(-0.15, 0, 0))
				_part(_head, _ball(), white, Vector3(0, 1.22, -0.1), Vector3.ONE * 0.13)

	func jump() -> void:
		if _jump < 0.0:
			_jump = 0.0
			jumps += 1

	func _process(delta: float) -> void:
		_t += delta
		var t := _t + phase
		# spin: follows the finger, coasts, then turns back to face the player
		if not held:
			yaw += spin * delta
			spin = lerpf(spin, 0.0, minf(1.0, delta * 2.5))
			_rest = _rest + delta if absf(spin) < 0.2 else 0.0
			if _rest > 1.6:
				yaw = lerp_angle(yaw, home_yaw, minf(1.0, delta * 2.0))
		else:
			_rest = 0.0
		rotation.y = yaw + sin(t * 0.7) * 0.08
		var breath := sin(t * 2.2)
		var squash := 1.0
		var lift := 0.0
		if _jump >= 0.0:
			_jump += delta / 0.62
			if _jump >= 1.0:
				_jump = -1.0
			else:
				lift = sin(_jump * PI) * 1.25
				squash = 1.0 + 0.16 * sin(_jump * TAU)
				_body.rotation.x = -sin(_jump * PI) * 0.18
		else:
			_body.rotation.x = 0.0
		_body.position.y = lift
		_body.scale = Vector3(1.0 / sqrt(squash) * (1.0 - 0.012 * breath), squash * (1.0 + 0.02 * breath), 1.0 / sqrt(squash))
		var sh := 1.0 - lift * 0.28
		_shadow.scale = Vector3(sh, 1.0, sh)
		_head.rotation = Vector3(sin(t * 1.1) * 0.05 - (0.3 if _jump >= 0.0 else 0.0), sin(t * 0.6) * 0.14, sin(t * 0.9) * 0.05)
		for i in _tail.size():
			_tail[i].rotation.y = sin(t * 3.2 - i * 0.7) * (0.16 + (0.25 if _jump >= 0.0 else 0.0))
		for i in _arms.size():
			_arms[i].rotation.x = sin(t * 2.2 + i * PI) * 0.2 - (1.4 if _jump >= 0.0 else 0.0)
		# blink
		if _t > _blink_at:
			var k := (_t - _blink_at) / 0.16
			var closed := sin(clampf(k, 0.0, 1.0) * PI)
			for lid in _lids:
				lid.scale.y = 0.001 + 0.225 * closed
			if k >= 1.0:
				_blink_at = _t + 1.8 + randf() * 3.0
