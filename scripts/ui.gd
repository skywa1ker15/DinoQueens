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

static var _font: Font = null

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

static func panel(color: Color = PANEL, radius: int = 40, pad: int = 28) -> PanelContainer:
	var p := PanelContainer.new()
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
