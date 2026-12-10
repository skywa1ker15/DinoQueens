extends RefCounted
## Shared look & feel helpers.

const INK := Color("17142e")
const PANEL := Color(0.09, 0.075, 0.2, 0.86)
const CARD := Color("2a2160")
const GREEN := Color("8fd3ff")    # primary accent; buttons in this colour get the gradient pill
const BLUE := Color("4f8dff")
const PURPLE := Color("8b6cf6")
const ORANGE := Color("ffa24a")
const RED := Color("ff5f7e")
const SLATE := Color("5d5a8c")
const GOLD := Color("ffd66b")
const CREAM := Color("ddd3ff")    # secondary text / light lavender
const LILAC := Color("c4b5fd")    # line icons
const PALETTE := [Color("8b5cf6"), Color("5b8dff"), Color("38c6f4"), Color("2fd9c0"), Color("ff5fb0"),
	Color("ff7a59"), Color("ffb93d"), Color("c9b8ff"), Color("9be564")]

const KEY := Color(0, 1, 0, 1)   # fill colour the glass shader swaps for the frosted backdrop
const TINTS := {
	"dark": Color(0.17, 0.13, 0.38, 0.62),
	"light": Color(1, 1, 1, 0.28),
	"card": Color(0.13, 0.1, 0.31, 0.86),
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
		g += vec3(0.05) * (1.0 - UV.y);
		COLOR = vec4(g, c.a);
	}
}
"""

const BOARD_THEMES := [
	{"id": "candy", "name": "Candy", "price": 0, "colors": ["8b5cf6", "5b8dff", "38c6f4", "2fd9c0", "ff5fb0", "ff7a59", "ffb93d", "c9b8ff", "9be564"]},
	{"id": "pastel", "name": "Pastel", "price": 150, "colors": ["b8a7ff", "a7c7ff", "a5e8ff", "a8f0d8", "ffb3d9", "ffc2ad", "ffe0a3", "e6dcff", "cdf5a6"]},
	{"id": "neon", "name": "Neon", "price": 250, "colors": ["a855f7", "3b82f6", "06e5ff", "00f5a0", "ff2d95", "ff5c33", "ffd60a", "e0e7ff", "aaff00"]},
	{"id": "sunset", "name": "Sunset", "price": 300, "colors": ["6d28d9", "e11d48", "fb923c", "fde047", "f9a8d4", "38bdf8", "14b8a6", "f5f5f4", "a3e635"]},
	{"id": "jungle", "name": "Jungle", "price": 300, "colors": ["15803d", "84cc16", "facc15", "f97316", "0ea5e9", "a16207", "f472b6", "ecfccb", "14b8a6"]},
	# "pack" themes come only with the Theme Pack purchase
	{"id": "royal", "name": "Royal", "price": 0, "pack": true, "colors": ["7c3aed", "facc15", "1d4ed8", "f59e0b", "be185d", "0f766e", "fde68a", "c4b5fd", "fb7185"]},
	{"id": "galaxy", "name": "Galaxy", "price": 0, "pack": true, "colors": ["312e81", "7e22ce", "0ea5e9", "db2777", "4f46e5", "14b8a6", "f0abfc", "93c5fd", "fbbf24"]},
]

## Colours of a board theme (the selected one when `id` is empty).
static func palette(id: String = "") -> Array:
	if id == "":
		id = str(Save.data.get("board_theme", "candy"))
	if not _palettes.has(id):
		var src: Dictionary = BOARD_THEMES[0]
		for t in BOARD_THEMES:
			if t["id"] == id:
				src = t
		var out: Array = []
		for c in src["colors"]:
			out.append(Color(str(c)))
		_palettes[id] = out
	return _palettes[id]

static var _palettes := {}
static var _font: Font = null
static var _title_font: Font = null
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
		var tint: Color = TINTS[kind] if TINTS.has(kind) else Color(Color.html(kind).lerp(Color("1c1640"), 0.5), 0.78)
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
	sb.border_color = Color(0.72, 0.66, 1.0, 0.3)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 10)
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

static func glass_button(text: String, color: Color, size: int = 44, icon: Texture2D = null) -> Button:
	return button(text, color, size, icon)

## Rounded icon tile used on cards.
static func tile(icon_name: String, side: int = 92) -> PanelContainer:
	var p := panel(Color(0.77, 0.71, 1.0, 0.16), int(side * 0.3), int(side * 0.22))
	p.custom_minimum_size = Vector2(side, side)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := image(tex(icon_name), int(side * 0.56))
	t.modulate = LILAC
	p.add_child(t)
	return p

## Small gold reward tag.
static func pill(text: String, size: int = 32) -> PanelContainer:
	var p := panel(Color(1.0, 0.78, 0.3, 0.2), 22, 8)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_child(label(text, size, GOLD))
	p.add_child(m)
	return p

## Hexagon badge with a sky-to-lavender gradient (player level).
class Hex extends Control:
	func _draw() -> void:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var c := size * 0.5
		for i in 6:
			var a := TAU * i / 6.0 - PI / 2.0
			var p := c + Vector2(cos(a), sin(a)) * size.x * 0.5
			pts.append(p)
			cols.append(Color("8fd3ff").lerp(Color("cdbcff"), p.x / size.x))
		draw_polygon(pts, cols)

static func hex(text: String, side: int = 120) -> Control:
	var h := Hex.new()
	h.custom_minimum_size = Vector2(side, side)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, int(side * 0.42), INK)
	l.add_theme_font_override("font", title_font())
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.add_child(l)
	return h

static func bar(value: float, maximum: float, color: Color, height: int = 26) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = maxf(maximum, 0.001)
	pb.value = clampf(value, 0.0, maximum)
	pb.show_percentage = false
	pb.custom_minimum_size.y = height
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.add_theme_stylebox_override("background", box(Color(0.55, 0.5, 0.9, 0.2), height / 2))
	pb.add_theme_stylebox_override("fill", box(color, height / 2))
	return pb

static func font() -> Font:
	if _font == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/Outfit.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
		_font = fv
	return _font

## Heavy, widely spaced face for titles and the main button.
static func title_font() -> Font:
	if _title_font == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/Outfit.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
		fv.spacing_glyph = 3
		_title_font = fv
	return _title_font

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
	if outline >= 14:   # headings
		l.add_theme_font_override("font", title_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap_label(text: String, size: int, width: int, color: Color = Color.WHITE) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l

## Primary colour (GREEN) gives the gradient pill with dark text; anything else is tinted glass.
static func restyle(b: Button, color: Color, radius: int = 34) -> void:
	var primary := color == GREEN
	var ink := INK if primary else Color.WHITE
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		if primary or not c.begins_with("icon"):
			b.add_theme_color_override(c, ink)
		else:
			b.remove_theme_color_override(c)
	b.add_theme_color_override("font_disabled_color", Color(0.75, 0.72, 0.95, 0.5))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.4))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if primary:
		b.material = null
		b.add_theme_font_override("font", title_font())
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxTexture.new()
			sb.texture = load("res://assets/ui/cta.png")
			sb.set_texture_margin_all(64)
			sb.content_margin_left = 34
			sb.content_margin_right = 34
			sb.content_margin_top = 20
			sb.content_margin_bottom = 28
			if st == "pressed":
				sb.modulate_color = Color(0.86, 0.86, 0.92)
			b.add_theme_stylebox_override(st, sb)
	else:
		b.remove_theme_font_override("font")
		b.material = glass(color.to_html(false))
		for st in ["normal", "hover", "pressed"]:      # raised key: a dark lip that flattens when pressed
			var sb := glass_box(radius, 30)
			var down: bool = st == "pressed"
			sb.border_color = Color(0.05, 0.03, 0.17, 0.62)
			sb.border_width_bottom = 4 if down else 11
			sb.content_margin_top = 28 if down else 20
			sb.content_margin_bottom = 22 if down else 30
			sb.shadow_size = 6 if down else 12
			sb.shadow_offset = Vector2(0, 3 if down else 8)
			b.add_theme_stylebox_override(st, sb)
	var off := box(Color(0.3, 0.27, 0.5, 0.35), radius)
	off.set_border_width_all(3)
	off.border_color = Color(0.72, 0.66, 1.0, 0.14)
	off.set_content_margin_all(26)
	b.add_theme_stylebox_override("disabled", off)

static func button(text: String, color: Color, size: int = 52, icon: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	restyle(b, color)
	b.add_theme_font_size_override("font_size", size)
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
