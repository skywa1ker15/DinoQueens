extends Control
## The companion dino on the game screen: breathes while idle, hops and cheers on
## good moves, wobbles on mistakes, and talks in a comic speech bubble.

const UI = preload("res://scripts/ui.gd")
const SIDE := 230.0

var texture: Texture2D
var _pic: TextureRect
var _bubble: PanelContainer
var _label: Label
var _say: Tween = null

func _ready() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic = UI.image(texture, int(SIDE))
	_pic.size = Vector2(SIDE, SIDE)
	_pic.pivot_offset = Vector2(SIDE * 0.5, SIDE * 0.95)
	add_child(_pic)
	load("res://scripts/anim.gd").idle(_pic, 0.03, 0.0)
	var idle := create_tween().set_loops()
	idle.tween_property(_pic, "scale", Vector2(1.04, 0.96), 0.8).set_trans(Tween.TRANS_SINE)
	idle.tween_property(_pic, "scale", Vector2(0.98, 1.03), 0.8).set_trans(Tween.TRANS_SINE)
	_bubble = PanelContainer.new()
	var sb := UI.box(UI.CREAM, 30)
	sb.set_border_width_all(5)
	sb.border_color = UI.INK
	sb.set_content_margin_all(16)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	_bubble.add_theme_stylebox_override("panel", sb)
	_bubble.z_index = 12
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UI.label("", 38, UI.INK)
	_bubble.add_child(_label)
	_bubble.modulate.a = 0.0
	add_child(_bubble)

func say(text: String) -> void:
	_label.text = text
	_bubble.reset_size()
	_bubble.position = Vector2(SIDE * 0.62, -_bubble.size.y * 0.55)
	_bubble.pivot_offset = Vector2(0, _bubble.size.y)
	if _say != null:
		_say.kill()
	_bubble.modulate.a = 1.0
	_bubble.scale = Vector2(0.3, 0.3)
	_say = create_tween()
	_say.tween_property(_bubble, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_say.tween_interval(1.5)
	_say.tween_property(_bubble, "modulate:a", 0.0, 0.25)

func cheer(text: String = "") -> void:
	var tw := create_tween()
	tw.tween_property(_pic, "position:y", -70.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_pic, "position:y", 0.0, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if text != "":
		say(text)

func sad(text: String = "") -> void:
	var tw := create_tween()
	for a in [-0.22, 0.2, -0.14, 0.1, 0.0]:
		tw.tween_property(_pic, "rotation", a, 0.07)
	if text != "":
		say(text)

func party() -> void:
	var tw := create_tween().set_loops(4)
	tw.tween_property(_pic, "position:y", -80.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_pic, "rotation", 0.15, 0.14)
	tw.tween_property(_pic, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_pic, "rotation", -0.15, 0.2)
	tw.finished.connect(func() -> void: _pic.rotation = 0.0)
	say("We did it!")
