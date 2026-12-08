extends Control
## Gameplay screen for adventure levels and the daily puzzle.

const UI = preload("res://scripts/ui.gd")
const Puzzle = preload("res://scripts/puzzle.gd")
const Board = preload("res://scripts/board.gd")
const Share = preload("res://scripts/share.gd")
const Rng = preload("res://scripts/rng.gd")

const COACH := {
	1: "Double-tap a tile to place a dino.\nTap once to mark a tile with an X.",
	2: "Drag your finger across tiles to mark many at once.",
	3: "Stuck? The Hint button places a dino for you.",
}

var app = null
var args: Dictionary = {}

var mode: String = "level"
var level: int = 1
var key: String = ""
var puzzle = null
var board = null
var textures: Array = []
var hearts: int = 3
var elapsed: float = 0.0
var playing: bool = false
var finished: bool = false
var hint_used: bool = false

var _thread: Thread = null
var _hearts_row: HBoxContainer
var _timer_label: Label
var _count_label: Label
var _hint_btn: Button
var _board_slot: AspectRatioContainer
var _loading: Label
var _last_secs: int = -1

func _ready() -> void:
	mode = str(args.get("mode", "level"))
	level = int(args.get("level", 1))
	key = ("daily:%d" % Save.today()) if mode == "daily" else ("level:%d" % level)
	_build()
	_load_puzzle()

func _build() -> void:
	var v := UI.vbox(18)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)

	var top := UI.hbox(16)
	var pause := UI.icon_button(UI.tex("pause"), UI.PURPLE)
	pause.pressed.connect(_pause)
	top.add_child(pause)
	var title_text := ("Daily  %s" % Save.today_label()) if mode == "daily" else ("Level %d" % level)
	var title := UI.label(title_text, 64, Color.WHITE, 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var help := UI.icon_button(UI.tex("help"), UI.BLUE)
	help.pressed.connect(func() -> void: app.show_howto())
	top.add_child(help)
	v.add_child(top)

	var status := UI.hbox(16)
	var hp := UI.panel(UI.PANEL, 40, 14)
	_hearts_row = UI.hbox(6)
	hp.add_child(_hearts_row)
	status.add_child(hp)
	status.add_child(UI.spacer())
	var count_chip := UI.chip("dino", "0/0")
	_count_label = count_chip.find_child("Value", true, false)
	status.add_child(count_chip)
	var time_chip := UI.chip("clock", "00:00")
	_timer_label = time_chip.find_child("Value", true, false)
	_timer_label.custom_minimum_size.x = 130
	status.add_child(time_chip)
	v.add_child(status)

	if mode == "level" and COACH.has(level) and Save.stars_for(level) == 0:
		var coach := UI.panel(Color(0.16, 0.5, 0.95, 0.92), 34, 22)
		coach.add_child(UI.wrap_label(COACH[level], 40, 900))
		v.add_child(coach)

	_board_slot = AspectRatioContainer.new()
	_board_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_board_slot)
	_loading = UI.label("Hatching your puzzle...", 54, Color.WHITE, 12)
	_board_slot.add_child(_loading)

	var bottom := UI.hbox(20)
	_hint_btn = UI.button("Hint", UI.ORANGE, 54, UI.tex("bulb"))
	_hint_btn.custom_minimum_size = Vector2(460, 150)
	_hint_btn.pressed.connect(_hint)
	bottom.add_child(_hint_btn)
	v.add_child(bottom)
	_refresh_hud()

# -------------------------------------------------------------------- loading

func _load_puzzle() -> void:
	if mode == "daily":
		var cache: Dictionary = Save.data.get("daily_cache", {})
		if int(cache.get("date", 0)) == Save.today() and cache.get("puzzle") is Dictionary:
			puzzle = Puzzle.from_dict(cache["puzzle"])
		if puzzle == null:
			_thread = Thread.new()
			_thread.start(_generate.bind(true, Save.today(), Save.weekday()))
			return
	elif level <= app.levels.size():
		puzzle = Puzzle.from_dict(app.levels[level - 1])
	if puzzle == null:
		_thread = Thread.new()
		_thread.start(_generate.bind(false, 9, 900000 + level))
		return
	_start()

func _generate(is_daily: bool, a: int, b: int) -> void:
	var p = Puzzle.daily(a, b) if is_daily else Puzzle.generate(a, b)
	_on_generated.call_deferred(p, is_daily, a)

func _on_generated(p, is_daily: bool, date: int) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	puzzle = p
	if is_daily and p != null:
		Save.data["daily_cache"] = {"date": date, "puzzle": p.to_dict()}
		Save.flush()
	_start()

func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null

func _start() -> void:
	if puzzle == null:
		_loading.text = "Could not build this puzzle."
		return
	_loading.queue_free()
	var team: Array = Save.team()
	var rng := Rng.new(Rng.hash_str(str(puzzle.regions)))
	rng.shuffle(team)
	textures = []
	for g in puzzle.n:
		textures.append(UI.dino_tex(team[g % team.size()]))
	board = Board.new()
	board.auto_x = Save.flag("auto_x")
	board.patterns = Save.flag("patterns")
	board.setup(puzzle, textures)
	_board_slot.add_child(board)
	board.placed.connect(_on_placed)
	board.wrong.connect(_on_wrong)
	board.blocked.connect(func(_c: int) -> void:
		Sfx.play("erase", 0.8)
		Sfx.buzz(10))
	board.marked.connect(func(on: bool) -> void:
		Sfx.play("click" if on else "erase")
		Sfx.buzz(10))
	var saved = Save.data["progress"].get(key)
	if saved is Dictionary and int(saved.get("hearts", 0)) > 0 and board.set_state(saved):
		hearts = clampi(int(saved.get("hearts", 3)), 1, 3)
		elapsed = float(saved.get("time", 0))
		hint_used = bool(saved.get("hint", false))
	playing = true
	_refresh_hud()

# ----------------------------------------------------------------------- play

func _process(delta: float) -> void:
	if playing and not app.has_modal():
		elapsed += delta
		var secs := int(elapsed)
		if secs != _last_secs:
			_last_secs = secs
			_timer_label.text = UI.fmt_time(secs)

func _refresh_hud() -> void:
	for c in _hearts_row.get_children():
		c.queue_free()
	for i in 3:
		_hearts_row.add_child(UI.image(UI.tex("heart" if i < hearts else "heart_empty"), 70))
	_hint_btn.text = "Hint  x%d" % Save.geti("hints")
	if board != null:
		_count_label.text = "%d/%d" % [board.placed_count, puzzle.n]
	_timer_label.text = UI.fmt_time(int(elapsed))

func _on_placed(_cell: int) -> void:
	Sfx.play("plop", 0.94 + 0.03 * board.placed_count)
	Sfx.buzz(25)
	_refresh_hud()
	if board.placed_count == puzzle.n:
		_win()

func _on_wrong(_cell: int) -> void:
	hearts -= 1
	Sfx.play("thud")
	Sfx.buzz(70)
	_refresh_hud()
	if hearts <= 0:
		_fail()

func _hint() -> void:
	if not playing or board == null:
		return
	if Save.geti("hints") <= 0:
		app.toast("No hints left. Solve the Daily Puzzle or earn 3 stars on a new level to get more.")
		return
	var cell: int = board.hint_cell()
	if cell < 0:
		return
	Save.data["hints"] = Save.geti("hints") - 1
	Save.flush()
	hint_used = true
	board.place_dino(cell, true, true)
	_on_placed(cell)

func _stars() -> int:
	var mistakes := 3 - hearts
	if mistakes == 0 and not hint_used:
		return 3
	return 2 if mistakes <= 1 else 1

func _win() -> void:
	playing = false
	finished = true
	board.interactive = false
	Save.clear_progress(key)
	var stars := _stars()
	var secs := int(elapsed)
	var info := {}
	if mode == "daily":
		info = Save.complete_daily(secs)
	else:
		Save.complete_level(level, stars, secs)
	var unlocks: Array = Save.collect_new_unlocks()
	Sfx.play("win")
	Sfx.buzz(40)
	board.celebrate()
	_confetti()
	await get_tree().create_timer(1.25).timeout
	if is_inside_tree():
		_show_win(stars, secs, info, unlocks)

func _confetti() -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(size.x * 0.5, size.y * 0.45)
	p.amount = 48
	p.lifetime = 1.8
	p.one_shot = true
	p.explosiveness = 0.92
	p.direction = Vector2(0, -1)
	p.spread = 75.0
	p.initial_velocity_min = 700.0
	p.initial_velocity_max = 1500.0
	p.gravity = Vector2(0, 1900)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 14.0
	p.scale_amount_max = 26.0
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	grad.colors = PackedColorArray([Color("ff74ad"), Color("ffcf3d"), Color("7ddc3c"), Color("4fb6ff"), Color("b678f5")])
	p.color_initial_ramp = grad
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.4).timeout.connect(p.queue_free)

func _show_win(stars: int, secs: int, info: Dictionary, unlocks: Array) -> void:
	var v := UI.vbox(22)
	v.add_child(UI.label("Daily Solved!" if mode == "daily" else "Level Complete!", 72, UI.GOLD, 14))
	var row := UI.hbox(14)
	var star_nodes: Array = []
	for i in 3:
		var s := UI.image(UI.tex("star" if i < stars else "star_empty"), 150)
		row.add_child(s)
		if i < stars:
			star_nodes.append(s)
	v.add_child(row)
	v.add_child(UI.label("Time  %s" % UI.fmt_time(secs), 52))
	if mode == "daily":
		var sr := UI.hbox(12)
		sr.add_child(UI.image(UI.tex("flame"), 64))
		var streak: int = int(info.get("streak", Save.geti("streak")))
		sr.add_child(UI.label("Streak: %d day%s" % [streak, "" if streak == 1 else "s"], 50, UI.CREAM))
		v.add_child(sr)
		if info.get("first", false):
			v.add_child(UI.label("+1 Hint earned", 40, UI.GOLD))
		if info.get("froze", false):
			v.add_child(UI.label("A Streak Shield saved your streak!", 38, UI.CREAM))
		if info.get("new_freeze", false):
			v.add_child(UI.label("Streak Shield earned!", 40, UI.GOLD))
	for d in unlocks:
		var ur := UI.hbox(12)
		ur.add_child(UI.image(UI.dino_tex(d["id"]), 110))
		ur.add_child(UI.label("New dino: %s!" % d["name"], 44, UI.GOLD, 8))
		v.add_child(ur)
	if mode == "level":
		var next := UI.button("Next Level", UI.GREEN, 60, UI.tex("play"))
		next.custom_minimum_size.y = 160
		next.pressed.connect(func() -> void: app.go("game", {"mode": "level", "level": level + 1}))
		v.add_child(next)
	var h := UI.hbox(20)
	var share := UI.button("Share", UI.BLUE, 48, UI.tex("share"))
	share.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share.pressed.connect(_share.bind(stars, secs))
	h.add_child(share)
	var home := UI.button("Home", UI.PURPLE, 48, UI.tex("home"))
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.pressed.connect(_go_home)
	h.add_child(home)
	v.add_child(h)
	app.show_modal(v, _go_home)
	for i in star_nodes.size():
		var s: TextureRect = star_nodes[i]
		s.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.3 + 0.28 * i)
		tw.tween_callback(func() -> void:
			if is_instance_valid(s):
				s.modulate.a = 1.0
				s.pivot_offset = s.size * 0.5
				s.scale = Vector2(1.6, 1.6)
			Sfx.play("star", 1.0 + 0.12 * i))
		tw.tween_property(s, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not unlocks.is_empty():
		Sfx.play("unlock")

func _go_home() -> void:
	app.go("home", {"ask_rate": mode == "daily" and finished})

func _share(stars: int, secs: int) -> void:
	var title := ""
	var text := ""
	var lines: Array = []
	if mode == "daily":
		title = "Daily Puzzle #%d" % Save.daily_number()
		var days: int = Save.geti("streak")
		var unit := "Day" if days == 1 else "Days"
		lines = ["Solved in %s" % UI.fmt_time(secs), "Daily Streak: %d %s" % [days, unit]]
		text = "DinoQueens #%d \U01F996 %s | Daily Streak: %d %s" % [Save.daily_number(), UI.fmt_time(secs), days, unit]
	else:
		title = "Level %d" % level
		lines = ["Solved in %s" % UI.fmt_time(secs), "%d of 3 stars" % stars]
		text = "DinoQueens Level %d \U01F996 %s | %d/3 stars" % [level, UI.fmt_time(secs), stars]
	text += "\nhttps://play.google.com/store/apps/details?id=" + app.PACKAGE
	var path: String = await Share.build_card(app, puzzle, textures, title, lines)
	if not Share.share(text, path):
		DisplayServer.clipboard_set(text)
		app.toast("Result copied to the clipboard.")

func _fail() -> void:
	playing = false
	board.interactive = false
	Save.clear_progress(key)
	Sfx.play("fail")
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	var v := UI.vbox(24)
	v.add_child(UI.label("Out of Hearts!", 72, UI.GOLD, 14))
	var row := UI.hbox(10)
	for i in 3:
		row.add_child(UI.image(UI.tex("heart_empty"), 110))
	v.add_child(row)
	v.add_child(UI.wrap_label("The dinos wandered off. Give it another go!", 44, 760))
	var retry := UI.button("Try Again", UI.GREEN, 60)
	retry.custom_minimum_size.y = 160
	retry.pressed.connect(func() -> void: app.go("game", args))
	v.add_child(retry)
	var home := UI.button("Home", UI.PURPLE, 48, UI.tex("home"))
	home.pressed.connect(func() -> void: app.go("home"))
	v.add_child(home)
	app.show_modal(v, func() -> void: app.go("home"))

# ---------------------------------------------------------------------- pause

func _save_progress() -> void:
	if board == null or finished or hearts <= 0:
		return
	if board.placed_count == 0 and elapsed < 3.0:
		return
	var st: Dictionary = board.get_state()
	st["hearts"] = hearts
	st["time"] = int(elapsed)
	st["hint"] = hint_used
	Save.save_progress(key, st)

func _pause() -> void:
	if finished or app.has_modal():
		return
	_save_progress()
	var v := UI.vbox(22)
	v.add_child(UI.label("Paused", 72, UI.GOLD, 14))
	var resume := UI.button("Resume", UI.GREEN, 60, UI.tex("play"))
	resume.custom_minimum_size.y = 160
	resume.pressed.connect(func() -> void: app.close_modal())
	v.add_child(resume)
	var restart := UI.button("Restart", UI.ORANGE, 50)
	restart.pressed.connect(func() -> void:
		Save.clear_progress(key)
		app.go("game", args))
	v.add_child(restart)
	var how := UI.button("How to Play", UI.BLUE, 50, UI.tex("help"))
	how.pressed.connect(func() -> void: app.show_howto())
	v.add_child(how)
	var home := UI.button("Home", UI.PURPLE, 50, UI.tex("home"))
	home.pressed.connect(func() -> void: app.go("home"))
	v.add_child(home)
	app.show_modal(v)

func on_back() -> void:
	if finished or board == null:
		app.go("home")
	else:
		_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_progress()
		if what == NOTIFICATION_APPLICATION_PAUSED and playing:
			_pause()
