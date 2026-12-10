extends Control
## App shell: background, screen switching, modals, toasts and the back button.

const UI = preload("res://scripts/ui.gd")
const FX = preload("res://scripts/fx.gd")
const SCREENS := {
	"home": preload("res://scripts/home.gd"),
	"levels": preload("res://scripts/levels.gd"),
	"game": preload("res://scripts/game.gd"),
	"skins": preload("res://scripts/skins.gd"),
	"settings": preload("res://scripts/settings.gd"),
	"shop": preload("res://scripts/shop.gd"),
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
var _motes: CPUParticles2D
var _bg_name: String = "night"

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = UI.font()
	theme.default_font_size = 44
	for b in Save.BACKDROPS:
		if b[0] != "auto":
			_bgs[b[0]] = load("res://assets/bg/%s.jpg" % b[0])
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
	_motes = CPUParticles2D.new()   # slow drifting light motes behind the UI
	_motes.texture = UI.dot()
	_motes.amount = 70
	_motes.lifetime = 9.0
	_motes.preprocess = 9.0
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.direction = Vector2(0.3, -1)
	_motes.spread = 25.0
	_motes.gravity = Vector2.ZERO
	_motes.initial_velocity_min = 6.0
	_motes.initial_velocity_max = 22.0
	_motes.scale_amount_min = 0.08
	_motes.scale_amount_max = 0.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(0.8, 0.88, 1, 0), Color(0.8, 0.88, 1, 0.9), Color(0.8, 0.88, 1, 0.9), Color(0.8, 0.88, 1, 0)])
	_motes.color_ramp = fade
	add_child(_motes)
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
	var view := get_viewport_rect().size
	_motes.position = view * 0.5
	_motes.emission_rect_extents = view * 0.5
	_sync_backdrop()
	_holder.add_theme_constant_override("margin_left", 28)
	_holder.add_theme_constant_override("margin_right", 28)
	_holder.add_theme_constant_override("margin_top", top)
	_holder.add_theme_constant_override("margin_bottom", bottom)

func _sync_backdrop() -> void:
	var tex: Texture2D = _bgs[_bg_name]
	var view := get_viewport_rect().size
	var ta := float(tex.get_width()) / float(tex.get_height())
	var va := view.x / maxf(view.y, 1.0)
	var cover := Vector2(va / ta, 1.0) if va < ta else Vector2(1.0, ta / va)
	UI.set_backdrop(tex, cover)

func go(target: String, args: Dictionary = {}) -> void:
	close_all_modals()
	var old := screen
	screen = SCREENS[target].new()
	screen.app = self
	screen.args = args
	screen_name = target
	_bg_name = str(Save.data.get("backdrop", "auto"))
	if _bg_name == "auto" or not _bgs.has(_bg_name) or not Save.backdrop_unlocked(_bg_name):
		_bg_name = "night"
		if target == "game":
			_bg_name = "dusk" if args.get("mode", "") == "daily" else str(Save.world_of(int(args.get("level", 1)))["bg"])
	_bg.texture = _bgs[_bg_name]
	if old != null:
		Sfx.play("whoosh", 1.0)
	_sync_backdrop()
	_holder.add_child(screen)
	screen.modulate.a = 0.0
	screen.pivot_offset = get_viewport_rect().size * 0.5
	screen.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel()
	tw.tween_property(screen, "modulate:a", 1.0, 0.2)
	tw.tween_property(screen, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if old != null:
		old.queue_free()

# --------------------------------------------------------------------- modals

func show_modal(content: Control, on_back: Callable = Callable()) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(UI.KEY, 0.88)
	dim.material = UI.glass("dim")
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.glass_box(56, 48))
	card.material = UI.glass("card")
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
	_toast = UI.panel(UI.PANEL, 36, 26, "card")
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
	return UI.label(text, 64, Color.WHITE, 14)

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

# -------------------------------------------------------------------- rewards

func _refresh_home() -> void:
	if screen_name == "home":
		go("home")
	else:
		close_modal()

func _celebrate(reward: Dictionary) -> void:
	Sfx.play("coin")
	Sfx.buzz(30)
	var c := get_viewport_rect().size * 0.5
	FX.burst(self, c, [UI.GOLD, Color("fff2b0")], 26, 900.0, UI.tex("coin"), 0.5)
	FX.float_text(self, c - Vector2(0, 120), Save.describe(reward), UI.GOLD, 60)

## Gift for coming back after a few days away (already granted by Save.comeback()).
func show_comeback(reward: Dictionary) -> void:
	var v := UI.vbox(26)
	v.add_child(_modal_title("Welcome back!"))
	v.add_child(UI.image(load("res://assets/ui/mascot.png"), 300))
	v.add_child(UI.wrap_label("The dinos missed you. Here is a little something:", 42, 760))
	v.add_child(UI.label(Save.describe(reward), 54, UI.GOLD, 14))
	var ok := UI.button("THANKS!", UI.GREEN, 56)
	ok.custom_minimum_size.y = 150
	ok.pressed.connect(_refresh_home)
	v.add_child(ok)
	show_modal(v, _refresh_home)
	_celebrate(reward)

## Offer to buy back a Daily streak that ended in the last few days.
func show_repair() -> void:
	Save.mark_repair_asked()
	var days: int = Save.lost_streak()
	var v := UI.vbox(24)
	v.add_child(_modal_title("Save your streak?"))
	var row := UI.hbox(12)
	row.add_child(UI.image(UI.tex("flame"), 110))
	row.add_child(UI.label("%d days" % days, 72, UI.GOLD, 14))
	v.add_child(row)
	v.add_child(UI.wrap_label("Your Daily streak has ended. Bring it back and keep it going with today's puzzle.", 40, 760))
	var done := func() -> void:
		Save.repair_streak()
		Sfx.play("unlock")
		toast("Streak restored. Solve today's Daily to keep it!")
		_refresh_home()
	if Monetize.can_reward():
		var ad := UI.button("RESTORE FREE" if not Monetize.needs_ad() else "WATCH AD TO RESTORE", UI.GREEN, 48)
		ad.name = "RepairAdBtn"
		ad.custom_minimum_size.y = 150
		ad.pressed.connect(func() -> void: Monetize.reward(done))
		v.add_child(ad)
	if Save.geti("coins") >= Save.REPAIR_PRICE:
		var pay := UI.button("Restore  %d" % Save.REPAIR_PRICE, UI.GOLD.darkened(0.3), 48, UI.tex("coin"))
		pay.name = "RepairCoinBtn"
		pay.pressed.connect(func() -> void:
			if Save.spend(Save.REPAIR_PRICE):
				done.call())
		v.add_child(pay)
	var no := UI.button("Let it go", UI.SLATE, 44)
	no.pressed.connect(close_modal)
	v.add_child(no)
	show_modal(v)

## Seven-day gift track. Missing a day never resets it.
func show_login() -> void:
	var v := UI.vbox(22)
	v.add_child(_modal_title("Daily Gift"))
	var avail: bool = Save.login_available()
	var idx: int = Save.geti("login_idx")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for i in Save.LOGIN_REWARDS.size():
		var r: Dictionary = Save.LOGIN_REWARDS[i]
		var today_tile: bool = avail and i == idx
		var got: bool = i < idx
		var tile := UI.panel(Color("cdbcff") if today_tile else Color(0.77, 0.71, 1.0, 0.08 if got else 0.16), 28, 12)
		tile.custom_minimum_size = Vector2(180, 200)
		var tv := UI.vbox(4)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_child(UI.label("Day %d" % (i + 1), 32, UI.INK if today_tile else UI.CREAM))
		tv.add_child(UI.image(UI.tex("check" if got else ("chest" if i == 6 else "coin")), 76))
		var extra := "+hint" if r.has("hints") else ("+shield" if r.has("shield") else "")
		tv.add_child(UI.label("%d %s" % [r["coins"], extra], 30, UI.INK if today_tile else Color.WHITE))
		tile.add_child(tv)
		grid.add_child(tile)
	var center := CenterContainer.new()
	center.add_child(grid)
	v.add_child(center)
	if avail:
		var claim := UI.button("CLAIM", UI.GREEN, 60, UI.tex("l_gift"))
		claim.custom_minimum_size.y = 160
		claim.pressed.connect(func() -> void:
			var reward: Dictionary = Save.claim_login()
			_refresh_home()
			_celebrate(reward))
		v.add_child(claim)
	else:
		v.add_child(UI.wrap_label("Come back tomorrow for your next gift!", 42, 760, UI.CREAM))
		var ok := UI.glass_button("Close", UI.PURPLE, 50)
		ok.pressed.connect(close_modal)
		v.add_child(ok)
	show_modal(v)

func show_missions() -> void:
	var v := UI.vbox(20)
	v.add_child(_modal_title("Daily Missions"))
	var list: Array = Save.missions()
	for i in list.size():
		var m: Dictionary = list[i]
		var row := UI.panel(Color(0.77, 0.71, 1.0, 0.12), 30, 20)
		var h := UI.hbox(16)
		var col := UI.vbox(8)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := UI.wrap_label(Save.mission_text(m), 38, 420)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(t)
		col.add_child(UI.bar(float(m["prog"]), float(m["goal"]), UI.GREEN))
		h.add_child(col)
		var ready: bool = float(m["prog"]) >= float(m["goal"])
		if m["claimed"]:
			h.add_child(UI.image(UI.tex("check"), 80))
		else:
			var b := UI.button("%d" % m["coins"], UI.GREEN if ready else UI.SLATE, 44, UI.tex("coin"))
			b.name = "Claim%d" % i
			for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
				b.add_theme_color_override(c, Color.WHITE)   # keep the coin in colour
			b.disabled = not ready
			b.custom_minimum_size = Vector2(230, 120)
			b.pressed.connect(func() -> void:
				var reward: Dictionary = Save.claim_mission(i)
				close_modal()
				show_missions()
				_celebrate(reward)
				if reward.has("chest"):
					Sfx.play("chest")
					toast("All missions done! Chest: %s" % Save.describe(reward["chest"])))
			h.add_child(b)
		row.add_child(h)
		v.add_child(row)
	var bonus := UI.hbox(14)
	bonus.add_child(UI.image(UI.tex("chest"), 60))
	bonus.add_child(UI.label("Finish all 3 for a Treasure Chest", 36, UI.CREAM))
	v.add_child(bonus)
	v.add_child(UI.label("New missions every day", 30, Color(1, 1, 1, 0.7)))
	var ok := UI.glass_button("Close", UI.PURPLE, 50)
	ok.pressed.connect(_refresh_home)
	v.add_child(ok)
	show_modal(v, _refresh_home)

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
