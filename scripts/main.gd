extends Control
## App shell: background, screen switching, modals, toasts and the back button.

const UI = preload("res://scripts/ui.gd")
const SCREENS := {
	"home": preload("res://scripts/home.gd"),
	"levels": preload("res://scripts/levels.gd"),
	"game": preload("res://scripts/game.gd"),
	"skins": preload("res://scripts/skins.gd"),
	"settings": preload("res://scripts/settings.gd"),
}
const PACKAGE := "io.github.skywa1ker15.dinoqueens"

var levels: Array = []
var screen: Control = null
var screen_name: String = ""
var _bg: TextureRect
var _holder: MarginContainer
var _modal_layer: Control
var _modals: Array = []
var _toast: PanelContainer = null
var _bgs := {}

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = UI.font()
	theme.default_font_size = 44
	_bgs = {"jungle": load("res://assets/bg/jungle.jpg"), "sky": load("res://assets/bg/sky.jpg")}
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.18, 0.3)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_holder = MarginContainer.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_holder)
	_modal_layer = Control.new()
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_modal_layer)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels.json"))
	if parsed is Array:
		levels = parsed
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	Save.collect_new_unlocks()
	Sfx.refresh_music()
	go("home")
	if not Save.flag("seen_howto"):
		Save.data["seen_howto"] = true
		Save.flush()
		show_howto()
	if OS.get_cmdline_user_args().has("--playtest"):
		add_child(load("res://tools/playtest.gd").new())

func _apply_safe_area() -> void:
	var top := 20
	var bottom := 20
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		if win.y > 0 and safe.size.y > 0:
			var k := get_viewport_rect().size.y / float(win.y)
			top += int(maxf(0.0, safe.position.y) * k)
			bottom += int(maxf(0.0, win.y - safe.end.y) * k)
	_holder.add_theme_constant_override("margin_left", 28)
	_holder.add_theme_constant_override("margin_right", 28)
	_holder.add_theme_constant_override("margin_top", top)
	_holder.add_theme_constant_override("margin_bottom", bottom)

func go(target: String, args: Dictionary = {}) -> void:
	close_all_modals()
	var old := screen
	screen = SCREENS[target].new()
	screen.app = self
	screen.args = args
	screen_name = target
	_bg.texture = _bgs["sky"] if (target == "game" and args.get("mode", "") == "daily") else _bgs["jungle"]
	_holder.add_child(screen)
	screen.modulate.a = 0.0
	create_tween().tween_property(screen, "modulate:a", 1.0, 0.18)
	if old != null:
		old.queue_free()

# --------------------------------------------------------------------- modals

func show_modal(content: Control, on_back: Callable = Callable()) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.1, 0.74)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var card := PanelContainer.new()
	var sb := UI.box(UI.CARD, 52)
	sb.set_border_width_all(6)
	sb.border_color = Color("6a58c9")
	sb.set_content_margin_all(48)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size.x = 880
	card.add_child(content)
	center.add_child(card)
	_modal_layer.add_child(root)
	_modals.append({"root": root, "back": on_back})
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.15)
	await get_tree().process_frame
	if is_instance_valid(card):
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.86, 0.86)
		create_tween().tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func close_modal() -> void:
	if _modals.is_empty():
		return
	var m: Dictionary = _modals.pop_back()
	m["root"].queue_free()

func close_all_modals() -> void:
	while not _modals.is_empty():
		close_modal()

func has_modal() -> bool:
	return not _modals.is_empty()

func toast(text: String) -> void:
	if _toast != null and is_instance_valid(_toast):
		_toast.queue_free()
	_toast = UI.panel(Color(0.05, 0.04, 0.14, 0.94), 36, 26)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_child(UI.wrap_label(text, 40, 760))
	add_child(_toast)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast.position.y -= 330
	_toast.modulate.a = 0.0
	var t := _toast
	var tw := create_tween()
	tw.tween_property(t, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.2)
	tw.tween_property(t, "modulate:a", 0.0, 0.3)
	tw.tween_callback(t.queue_free)

func _modal_title(text: String) -> Label:
	return UI.label(text, 68, UI.GOLD, 14)

func show_howto() -> void:
	var v := UI.vbox(22)
	v.add_child(_modal_title("How to Play"))
	var rules := [
		["dino", "Place one dino in every row and every column."],
		["star", "Every colour region gets exactly one dino."],
		["shield", "Dinos never touch - not even diagonally."],
		["check", "Tap a tile to mark it with an X. Drag to mark many."],
		["play", "Double-tap a tile to place a dino."],
		["heart", "A wrong dino costs a heart. You have three!"],
	]
	for r in rules:
		var h := UI.hbox(22)
		h.add_child(UI.image(UI.tex(r[0]), 72))
		var l := UI.wrap_label(r[1], 40, 640)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		h.add_child(l)
		v.add_child(h)
	var b := UI.button("Got it!", UI.GREEN, 56)
	b.pressed.connect(close_modal)
	v.add_child(b)
	show_modal(v)

func show_text(title: String, body: String) -> void:
	var v := UI.vbox(22)
	v.add_child(_modal_title(title))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(780, 900)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var l := UI.wrap_label(body, 34, 760)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_child(l)
	v.add_child(sc)
	var b := UI.button("Close", UI.PURPLE, 52)
	b.pressed.connect(close_modal)
	v.add_child(b)
	show_modal(v)

func confirm(title: String, body: String, yes_text: String, on_yes: Callable) -> void:
	var v := UI.vbox(26)
	v.add_child(_modal_title(title))
	v.add_child(UI.wrap_label(body, 42, 760))
	var h := UI.hbox(24)
	var no := UI.button("Cancel", UI.SLATE, 48)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.pressed.connect(close_modal)
	var yes := UI.button(yes_text, UI.RED, 48)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes.pressed.connect(func() -> void:
		close_modal()
		on_yes.call())
	h.add_child(no)
	h.add_child(yes)
	v.add_child(h)
	show_modal(v)

func open_store() -> void:
	OS.shell_open("https://play.google.com/store/apps/details?id=" + PACKAGE)

func ask_rating() -> void:
	Save.data["rate_asked"] = true
	Save.flush()
	var v := UI.vbox(26)
	v.add_child(_modal_title("Enjoying DinoQueens?"))
	v.add_child(UI.image(load("res://assets/ui/mascot.png"), 300))
	v.add_child(UI.wrap_label("A quick rating helps other dino lovers find the game.", 42, 760))
	var rate := UI.button("Rate DinoQueens", UI.GREEN, 52, UI.tex("star"))
	rate.pressed.connect(func() -> void:
		close_modal()
		open_store())
	v.add_child(rate)
	var later := UI.button("Maybe later", UI.SLATE, 44)
	later.pressed.connect(close_modal)
	v.add_child(later)
	show_modal(v)

# ----------------------------------------------------------------------- back

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_back()

func go_back() -> void:
	if not _modals.is_empty():
		var cb: Callable = _modals.back()["back"]
		if cb.is_valid():
			cb.call()
		else:
			close_modal()
		return
	if screen != null and screen.has_method("on_back"):
		screen.on_back()
	elif screen_name != "home":
		go("home")
	else:
		get_tree().quit()
