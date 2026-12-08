extends RefCounted
## Shared look & feel helpers.

const INK := Color("2a1b4d")
const PANEL := Color(0.09, 0.075, 0.2, 0.86)
const CARD := Color("2a2160")
const GREEN := Color("46c22f")
const BLUE := Color("2f9bff")
const PURPLE := Color("8e5cf2")
const ORANGE := Color("ff9a1f")
const RED := Color("f2495a")
const SLATE := Color("5d5a8c")
const GOLD := Color("ffd23f")
const CREAM := Color("fff3d6")
const PALETTE := [Color("7ddc3c"), Color("ffcf3d"), Color("4fb6ff"), Color("b678f5"), Color("ff74ad"),
	Color("ff9038"), Color("3fe0cf"), Color("ffe9bd"), Color("8f9cff")]

const KEY := Color(0, 1, 0, 1)   # fill colour the glass shader swaps for the frosted backdrop
const TINTS := {
	"dark": Color(0.09, 0.07, 0.24, 0.5),
	"light": Color(1, 1, 1, 0.28),
	"card": Color(0.13, 0.1, 0.34, 0.68),
	"dim": Color(0.03, 0.02, 0.1, 0.6),
}
const GLASS_CODE := """
shader_type canvas_item;
uniform sampler2D backdrop : filter_linear, repeat_disable;
uniform vec2 cover = vec2(1.0);
uniform vec4 tint = vec4(0.1, 0.08, 0.25, 0.5);
void fragment() {
	vec4 c = COLOR;
	if (c.g > 0.97 && c.r < 0.03 && c.b < 0.03) {
		vec3 g = texture(backdrop, (SCREEN_UV - 0.5) * cover + 0.5).rgb;
		g = mix(g, tint.rgb, tint.a);
		g += vec3(0.07) * (1.0 - SCREEN_UV.y);
		COLOR = vec4(g, c.a);
	}
}
"""

static var _font: Font = null
static var _shader: Shader = null
static var _mats := {}
static var _backdrop: Texture2D = null
static var _cover := Vector2.ONE
static var _dot: Texture2D = null

## Frosted-glass material. `kind` is a TINTS key or a colour in html form.
static func glass(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = GLASS_CODE
		var m := ShaderMaterial.new()
		m.shader = _shader
		var tint: Color = TINTS[kind] if TINTS.has(kind) else Color(Color.html(kind), 0.6)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("backdrop", _backdrop)
		m.set_shader_parameter("cover", _cover)
		_mats[kind] = m
	return _mats[kind]

static func set_backdrop(texture: Texture2D, cover: Vector2) -> void:
	_backdrop = texture
	_cover = cover
	for k in _mats:
		_mats[k].set_shader_parameter("backdrop", texture)
		_mats[k].set_shader_parameter("cover", cover)

static func glass_box(radius: int = 40, pad: int = 28) -> StyleBoxFlat:
	var sb := box(KEY, radius)
	sb.set_border_width_all(3)
	sb.border_color = Color(1, 1, 1, 0.32)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 6)
	sb.set_content_margin_all(pad)
	return sb

## Soft round sprite for particles.
static func dot() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.width = 48
		t.height = 48
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_dot = t
	return _dot

static func springy(b: Button) -> void:
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.94, 0.94), 0.06))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

## Translucent frosted button for secondary actions.
static func glass_button(text: String, color: Color, size: int = 44, icon: Texture2D = null) -> Button:
	var b := button(text, color, size, icon)
	b.material = glass(color.to_html(false))
	var sb := glass_box(34, 30)
	sb.content_margin_top = 22
	sb.content_margin_bottom = 26
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	return b

static func bar(value: float, maximum: float, color: Color, height: int = 26) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = maxf(maximum, 0.001)
	pb.value = clampf(value, 0.0, maximum)
	pb.show_percentage = false
	pb.custom_minimum_size.y = height
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.38), height / 2))
	pb.add_theme_stylebox_override("fill", box(color, height / 2))
	return pb

static func font() -> Font:
	if _font == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/Fredoka.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		_font = fv
	return _font

static func tex(nm: String) -> Texture2D:
	return load("res://assets/ui/%s.svg" % nm)

static func dino_tex(id: String) -> Texture2D:
	return load("res://assets/dinos/%s.png" % id)

static func box(color: Color, radius: int = 36, bottom: int = 0, edge: Color = Color.BLACK) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if bottom > 0:
		sb.border_width_bottom = bottom
		sb.border_color = edge
	return sb

static func label(text: String, size: int = 44, color: Color = Color.WHITE, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap_label(text: String, size: int, width: int, color: Color = Color.WHITE) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

static func restyle(b: Button, color: Color, radius: int = 34) -> void:
	var normal := box(color, radius, 12, color.darkened(0.38))
	normal.content_margin_left = 34
	normal.content_margin_right = 34
	normal.content_margin_top = 20
	normal.content_margin_bottom = 30
	var pressed := box(color.darkened(0.12), radius, 4, color.darkened(0.45))
	pressed.content_margin_left = 34
	pressed.content_margin_right = 34
	pressed.content_margin_top = 28
	pressed.content_margin_bottom = 22
	var disabled := box(Color("4a466b"), radius, 12, Color("302d4a"))
	disabled.content_margin_left = 34
	disabled.content_margin_right = 34
	disabled.content_margin_top = 20
	disabled.content_margin_bottom = 30
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static func button(text: String, color: Color, size: int = 52, icon: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	restyle(b, color)
	b.add_theme_font_size_override("font_size", size)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("a09cc0"))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 10)
	if icon != null:
		b.icon = icon
		b.add_theme_constant_override("icon_max_width", int(size * 1.3))
		b.add_theme_constant_override("h_separation", 18)
	b.pressed.connect(func() -> void: Sfx.play("tap"))
	springy(b)
	return b

static func icon_button(icon: Texture2D, color: Color, side: int = 124) -> Button:
	var b := button("", color, 40, icon)
	b.custom_minimum_size = Vector2(side, side)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(side * 0.5))
	return b

static func image(texture: Texture2D, side: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(side, side)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Frosted panel by default; pass a non-PANEL colour for a solid one.
static func panel(color: Color = PANEL, radius: int = 40, pad: int = 28, kind: String = "dark") -> PanelContainer:
	var p := PanelContainer.new()
	if color == PANEL:
		p.add_theme_stylebox_override("panel", glass_box(radius, pad))
		p.material = glass(kind)
	else:
		var sb := box(color, radius)
		sb.set_content_margin_all(pad)
		p.add_theme_stylebox_override("panel", sb)
	return p

static func hbox(sep: int = 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h

static func vbox(sep: int = 16) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Small pill showing an icon and a value.
static func chip(icon_name: String, text: String) -> PanelContainer:
	var p := panel(PANEL, 40, 14)
	var h := hbox(10)
	h.add_child(image(tex(icon_name), 54))
	var l := label(text, 42)
	l.name = "Value"
	h.add_child(l)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 18)
	m.add_child(h)
	p.add_child(m)
	return p

static func fmt_time(secs: int) -> String:
	return "%02d:%02d" % [secs / 60, secs % 60]
