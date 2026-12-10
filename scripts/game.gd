extends Control
## Gameplay screen for adventure levels and the daily puzzle.

const UI = preload("res://scripts/ui.gd")
const Puzzle = preload("res://scripts/puzzle.gd")
const Board = preload("res://scripts/board.gd")
const Share = preload("res://scripts/share.gd")
const Rng = preload("res://scripts/rng.gd")
const FX = preload("res://scripts/fx.gd")
const Buddy = preload("res://scripts/buddy.gd")

const CALLOUTS := ["NICE!", "GREAT!", "SUPER!", "RAWR-SOME!", "DINO-MITE!"]
const CHEERS := ["Nice one!", "Roar!", "Keep going!", "So smart!", "Yes!"]
const OOPS := ["Oops!", "Not there!", "Careful!"]
const POKES := ["Rawr!", "Hi!", "Hehe!", "Roar!", "Tickles!"]
const SHIELD_PRICE := 30

## Draining bar: place the next dino before it empties to keep the combo alive.
class FeverBar extends Control:
	var value: float = 0.0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(UI.box(Color(0.55, 0.5, 0.9, 0.2), int(size.y * 0.5)), r)
		if value > 0.0:
			var w := maxf(size.y, size.x * value)
			var hot := Color("ffd66b").lerp(Color("ff5f7e"), 1.0 - value)
			draw_style_box(UI.box(hot, int(size.y * 0.5)), Rect2(0, 0, w, size.y))
			draw_style_box(UI.box(Color(1, 1, 1, 0.35), int(size.y * 0.2)), Rect2(size.y * 0.4, size.y * 0.18, w - size.y * 0.8, size.y * 0.28))

## Wins in a row since the app was opened; each one adds 10% coins (max +50%).
static var session_wins: int = 0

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
var combo: int = 0
var max_combo: int = 0
var continued: bool = false
var shield: bool = false
var fever: float = 0.0          ## seconds left to keep the combo
var _fever_bar: FeverBar
var _shield_btn: Button

var _buddy = null
var _buddy_slot: Control
var _coin_label: Label
var _combo_label: Label
var _minute_acc: float = 0.0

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
	var pause := UI.icon_button(UI.tex("pause"), UI.CARD)
	pause.pressed.connect(_pause)
	top.add_child(pause)
	var title_text := ("Daily  %s" % Save.today_label()) if mode == "daily" else ("Level %d" % level)
	var title_pill := UI.panel(UI.PANEL, 50, 14)
	title_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_pill.add_child(UI.label(title_text, 56, Color.WHITE, 10))
	top.add_child(title_pill)
	var help := UI.icon_button(UI.tex("help"), UI.CARD)
	help.pressed.connect(func() -> void: app.show_howto())
	top.add_child(help)
	v.add_child(top)

	var status := UI.hbox(16)
	var hp := UI.panel(UI.PANEL, 40, 14)
	_hearts_row = UI.hbox(6)
	hp.add_child(_hearts_row)
	status.add_child(hp)
	status.add_child(UI.spacer())
	var coin_chip := UI.chip("coin", str(Save.geti("coins")))
	_coin_label = coin_chip.find_child("Value", true, false)
	status.add_child(coin_chip)
	var count_chip := UI.chip("dino", "0/0")
	_count_label = count_chip.find_child("Value", true, false)
	status.add_child(count_chip)
	var time_chip := UI.chip("clock", "00:00")
	_timer_label = time_chip.find_child("Value", true, false)
	_timer_label.custom_minimum_size.x = 130
	status.add_child(time_chip)
	v.add_child(status)

	if mode == "level" and COACH.has(level) and Save.stars_for(level) == 0:
		var coach := UI.panel(UI.PANEL, 34, 22)
		coach.add_child(UI.wrap_label(COACH[level], 38, 900, UI.CREAM))
		v.add_child(coach)

	_board_slot = AspectRatioContainer.new()
	_board_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_board_slot)
	_loading = UI.label("Hatching your puzzle...", 54, Color.WHITE, 12)
	_board_slot.add_child(_loading)

	var bottom := UI.hbox(20)
	bottom.custom_minimum_size.y = 240
	_buddy_slot = Control.new()
	_buddy_slot.custom_minimum_size = Vector2(Buddy.SIDE, Buddy.SIDE)
	_buddy_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(_buddy_slot)
	var side := UI.vbox(10)
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combo_label = UI.label("", 44, UI.GOLD, 10)
	side.add_child(_combo_label)
	_fever_bar = FeverBar.new()
	_fever_bar.custom_minimum_size = Vector2(0, 22)
	_fever_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_fever_bar)
	var tools := UI.hbox(16)
	_hint_btn = UI.button("", UI.PURPLE, 42, UI.tex("bulb"))
	_hint_btn.name = "HintBtn"
	_hint_btn.custom_minimum_size = Vector2(0, 150)
	_hint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_btn.pressed.connect(_hint)
	tools.add_child(_hint_btn)
	_shield_btn = UI.button("", UI.BLUE, 42, UI.tex("shield"))
	_shield_btn.name = "ShieldBtn"
	_shield_btn.custom_minimum_size = Vector2(0, 150)
	_shield_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shield_btn.pressed.connect(_buy_shield)
	tools.add_child(_shield_btn)
	side.add_child(tools)
	bottom.add_child(side)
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
	board.poked.connect(_on_poked)
	board.hatched.connect(func(c: int) -> void:
		Sfx.play("pop", 1.25)
		FX.burst(self, _local(c), [Color("fff6dd"), Color.WHITE], 12, 420.0))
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
	_buddy = Buddy.new()
	_buddy.texture = UI.dino_tex(team[0])
	_buddy_slot.add_child(_buddy)
	_buddy.say.call_deferred("Let's go!" if board.placed_count == 0 else "Welcome back!")
	playing = true
	_refresh_hud()

# ----------------------------------------------------------------------- play

func _process(delta: float) -> void:
	if playing and not app.has_modal():
		elapsed += delta
		_minute_acc += delta
		if _minute_acc >= 15.0:
			_minute_acc -= 15.0
			Save.mission_event("minutes", 0.25)
		if fever > 0.0:
			fever = maxf(0.0, fever - delta)
			_fever_bar.value = fever / _fever_time()
			_fever_bar.queue_redraw()
			if fever <= 0.0 and combo > 0:
				combo = 0
				_refresh_hud()
		var secs := int(elapsed)
		if secs != _last_secs:
			_last_secs = secs
			_timer_label.text = UI.fmt_time(secs)

func _refresh_hud() -> void:
	for c in _hearts_row.get_children():
		c.queue_free()
	for i in 3:
		_hearts_row.add_child(UI.image(UI.tex("heart" if i < hearts else "heart_empty"), 70))
	var hints: int = Save.geti("hints")
	_hint_btn.text = ("x%d" % hints) if hints > 0 else ("FREE" if Save.flag("pro") else "%d coins" % Save.HINT_PRICE)
	_shield_btn.text = "ON" if shield else "%d coins" % SHIELD_PRICE
	_coin_label.text = str(Save.geti("coins"))
	_combo_label.text = ("Combo x%d" % combo) if combo >= 2 else ("Win streak x%d" % session_wins if session_wins >= 2 else "")
	if board != null:
		_count_label.text = "%d/%d" % [board.placed_count, puzzle.n]
	_timer_label.text = UI.fmt_time(int(elapsed))

func _local(cell: int) -> Vector2:
	return board.cell_center_global(cell) - global_position

## Seconds allowed between two dinos to keep a combo going (bigger boards get longer).
func _fever_time() -> float:
	return 8.0 + 1.5 * (puzzle.n if puzzle != null else 5)

func _on_poked(cell: int) -> void:
	Sfx.play("pop", 0.9 + randf() * 0.5)
	Sfx.buzz(15)
	var at := _local(cell)
	FX.burst(self, at, [Color("ff8fab"), Color.WHITE], 6, 300.0, UI.tex("heart"), 0.25)
	FX.float_text(self, at - Vector2(0, 80), POKES[randi() % POKES.size()], Color.WHITE, 44)

## Pay coins to block the next wrong guess on this board.
func _buy_shield() -> void:
	if not playing:
		return
	if shield:
		app.toast("Your shield is already up. It blocks the next wrong guess.")
	elif Save.spend(SHIELD_PRICE):
		shield = true
		Sfx.play("unlock")
		FX.float_text(self, _shield_btn.global_position - global_position + Vector2(_shield_btn.size.x * 0.5, -30), "Shield up!", Color("8fd3ff"), 48)
		_refresh_hud()
	else:
		app.toast("A shield costs %d coins." % SHIELD_PRICE)

func _on_placed(cell: int, by_hint: bool = false) -> void:
	if not by_hint:
		combo += 1
		max_combo = maxi(max_combo, combo)
		fever = _fever_time()
		if combo >= 2 and board.placed_count < puzzle.n:      # quick placements pay a little extra
			var bonus: int = mini(combo, 6)
			Save.add_coins(bonus)
			FX.float_text(self, _local(cell) + Vector2(0, 120), "+%d" % bonus, UI.GOLD, 46)
	Sfx.play("plop", 0.94 + 0.05 * mini(combo, 9))
	Sfx.buzz(25)
	Save.mission_event("dinos", 1)
	var at := _local(cell)
	var tint: Color = UI.palette()[int(puzzle.colors[puzzle.regions[cell]]) % UI.palette().size()]
	FX.burst(self, at, [Color.WHITE, tint, UI.GOLD], 18, 560.0)
	if combo >= 2 and not by_hint:
		var word: String = CALLOUTS[mini(combo - 2, CALLOUTS.size() - 1)]
		FX.comic(self, at - Vector2(0, 150), "%s\nx%d" % [word, combo], UI.palette()[(combo + 2) % UI.palette().size()].darkened(0.1))
		Sfx.play("pop", 0.9 + 0.08 * mini(combo, 8))
	if _buddy != null and board.placed_count < puzzle.n:
		_buddy.cheer(CHEERS[randi() % CHEERS.size()] if (combo >= 2 or by_hint) else "")
	_refresh_hud()
	if board.placed_count == puzzle.n:
		_win()

func _on_wrong(cell: int) -> void:
	combo = 0
	fever = 0.0
	_fever_bar.value = 0.0
	_fever_bar.queue_redraw()
	if shield:
		shield = false
		Sfx.play("erase", 0.7)
		Sfx.buzz(30)
		FX.flash(self, Color(0.4, 0.75, 1.0, 0.3))
		FX.comic(self, _local(cell) - Vector2(0, 120), "SHIELDED!", Color("8fd3ff"), 380.0)
		if _buddy != null:
			_buddy.cheer("Phew!")
		_refresh_hud()
		return
	hearts -= 1
	Sfx.play("thud")
	Sfx.buzz(70)
	FX.flash(self, Color(0.95, 0.15, 0.2, 0.32))
	FX.burst(self, _local(cell), [UI.RED, Color("ffb3ba")], 14, 480.0, UI.tex("heart"), 0.35)
	FX.float_text(self, _local(cell) - Vector2(0, 90), "-1", UI.RED, 64)
	if _buddy != null:
		_buddy.sad(OOPS[randi() % OOPS.size()])
	_refresh_hud()
	if hearts <= 0:
		_fail()

func _hint() -> void:
	if not playing or board == null:
		return
	var cell: int = board.hint_cell()
	if cell < 0:
		return
	if Save.geti("hints") > 0:
		Save.data["hints"] = Save.geti("hints") - 1
		Save.flush()
	elif Monetize.can_reward() and Monetize.needs_ad():
		_hint_offer()
		return
	elif Save.flag("pro"):
		pass   # Pro: hints never run out
	elif Save.spend(Save.HINT_PRICE):
		Sfx.play("coin")
		FX.float_text(self, _hint_btn.global_position - global_position + Vector2(_hint_btn.size.x * 0.5, -30), "-%d" % Save.HINT_PRICE, UI.GOLD, 52)
	else:
		app.toast("Not enough coins. Win puzzles, finish missions and claim your Daily Gift to earn more.")
		return
	_use_hint()

func _use_hint() -> void:
	if not playing or board == null:
		return
	var cell: int = board.hint_cell()
	if cell < 0:
		return
	hint_used = true
	board.place_dino(cell, true, true)
	_on_placed(cell, true)

## Out of hints: a free one for an opt-in ad (or straight away with Pro), or pay with coins.
func _hint_offer() -> void:
	var v := UI.vbox(24)
	v.add_child(UI.label("Need a hint?", 72, UI.GOLD, 14))
	v.add_child(UI.image(UI.tex("bulb"), 200))
	var free := UI.button("FREE HINT" if not Monetize.needs_ad() else "WATCH AD: FREE HINT", UI.GREEN, 50)
	free.name = "AdHintBtn"
	free.custom_minimum_size.y = 160
	free.pressed.connect(func() -> void:
		Monetize.reward(func() -> void:
			app.close_modal()
			_use_hint()))
	v.add_child(free)
	if Save.geti("coins") >= Save.HINT_PRICE:
		var pay := UI.button("Use  %d" % Save.HINT_PRICE, UI.GOLD.darkened(0.3), 50, UI.tex("coin"))
		pay.name = "CoinHintBtn"
		pay.pressed.connect(func() -> void:
			if Save.spend(Save.HINT_PRICE):
				app.close_modal()
				Sfx.play("coin")
				_use_hint())
		v.add_child(pay)
	var no := UI.button("No thanks", UI.SLATE, 44)
	no.pressed.connect(func() -> void: app.close_modal())
	v.add_child(no)
	app.show_modal(v)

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
	var replay: bool = (mode == "daily" and Save.daily_done_today()) or (mode == "level" and Save.stars_for(level) > 0)
	if mode == "daily":
		info = Save.complete_daily(secs)
	else:
		Save.complete_level(level, stars, secs)
	# ---- rewards: coins scale with board size, stars, best combo and the session win streak
	var mult: float = 1.0 + 0.1 * mini(session_wins, 5)
	session_wins += 1
	var coins: int = int(round((10 + 2 * puzzle.n + 5 * stars + 2 * max_combo + (30 if mode == "daily" else 0)) * mult))
	var xp: int = 20 + 5 * puzzle.n + 5 * stars
	var ev: Dictionary = Save.event()
	coins = int(round(coins * float(ev["coins"])))
	xp = int(round(xp * float(ev["xp"])))
	if replay:
		coins = maxi(3, coins / 4)
		xp = xp / 4
	var first_win: bool = Save.take_first_win()
	if first_win:
		coins += Save.FIRST_WIN_BONUS
	Save.add_coins(coins)
	Save.mission_event("solve", 1)
	Save.mission_event("stars", stars)
	Save.mission_event("combo", max_combo, true)
	if hearts == 3:
		Save.mission_event("perfect", 1)
	if mode == "daily":
		Save.mission_event("daily", 1)
	var levels_up: int = Save.add_xp(xp)
	var chest: Dictionary = Save.add_solve()
	Save.flush()
	info.merge({"coins": coins, "xp": xp, "mult": mult, "levels_up": levels_up, "chest": chest, "first_win": first_win})
	var unlocks: Array = Save.collect_new_unlocks()
	Sfx.play("win")
	Sfx.buzz(40)
	board.celebrate()
	_confetti()
	FX.flash(self, Color(1, 1, 1, 0.35), 0.5)
	FX.comic(self, Vector2(size.x * 0.5, size.y * 0.3), "SOLVED!", UI.GREEN, 620.0)
	if _buddy != null:
		_buddy.party()
	_refresh_hud()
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
	v.add_child(UI.label("Time  %s" % UI.fmt_time(secs), 48))
	var loot := UI.panel(Color(0.77, 0.71, 1.0, 0.12), 34, 22)
	var lv := UI.vbox(12)
	var cr := UI.hbox(12)
	cr.add_child(UI.image(UI.tex("coin"), 64))
	var mult: float = info["mult"]
	var coin_text := UI.label("+%d coins" % info["coins"] + ("   (streak x%.1f)" % mult if mult > 1.0 else ""), 44, UI.GOLD)
	cr.add_child(coin_text)
	lv.add_child(cr)
	if info.get("first_win", false):
		lv.add_child(UI.label("Includes +%d for your first win today" % Save.FIRST_WIN_BONUS, 30, UI.LILAC))
	var ev: Dictionary = Save.event()
	if float(ev["coins"]) > 1.0 or float(ev["xp"]) > 1.0:
		lv.add_child(UI.label("%s event: %s" % [ev["name"], ev["text"]], 30, UI.LILAC))
	var xr := UI.hbox(12)
	xr.add_child(UI.image(UI.tex("bolt"), 56))
	var pl: Array = Save.level_info()
	xr.add_child(UI.label("+%d XP   Level %d" % [info["xp"], pl[0]], 40, Color("8fe3ff")))
	lv.add_child(xr)
	lv.add_child(UI.bar(float(pl[1]), float(pl[2]), Color("5ad1ff"), 22))
	if int(info["levels_up"]) > 0:
		lv.add_child(UI.label("LEVEL UP!  %s  +50 coins +1 hint" % Save.title(), 38, UI.GOLD, 8))
	var chest: Dictionary = info["chest"]
	var chr := UI.hbox(12)
	chr.add_child(UI.image(UI.tex("chest"), 64))
	if chest.is_empty():
		var cb := UI.bar(float(Save.geti("chest_prog")), float(Save.chest_every()), UI.GOLD, 22)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chr.add_child(cb)
		chr.add_child(UI.label("%d/%d" % [Save.geti("chest_prog"), Save.chest_every()], 36, UI.CREAM))
	else:
		chr.add_child(UI.label("Chest opened!  %s" % Save.describe(chest), 36, UI.GOLD))
	lv.add_child(chr)
	loot.add_child(lv)
	v.add_child(loot)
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
	if Monetize.can_reward():   # opt-in: double this win's coins
		var dbl := UI.button(("DOUBLE COINS  +%d" if not Monetize.needs_ad() else "WATCH AD: +%d COINS") % info["coins"], UI.GOLD.darkened(0.3), 44, UI.tex("coin"))
		dbl.name = "DoubleBtn"
		dbl.pressed.connect(func() -> void:
			Monetize.reward(func() -> void:
				Save.grant({"coins": int(info["coins"])})
				if is_instance_valid(dbl):
					dbl.disabled = true
					dbl.text = "Doubled!"
					coin_text.text = "+%d coins" % (2 * int(info["coins"]))
				app._celebrate({"coins": int(info["coins"])})
				_refresh_hud()))
		v.add_child(dbl)
	if mode == "level":
		var next := UI.button("NEXT LEVEL", UI.GREEN, 56, UI.tex("l_play"))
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
	if int(info["levels_up"]) > 0:
		Sfx.play("levelup")
	elif not chest.is_empty():
		Sfx.play("chest")
	var mid := get_viewport_rect().size * 0.5
	FX.burst(app, mid, [UI.GOLD, Color("fff2b0")], 24, 900.0, UI.tex("coin"), 0.45)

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
	session_wins = 0
	_refresh_hud()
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
	if not continued and Monetize.can_reward():
		var free := UI.button("CONTINUE FREE" if not Monetize.needs_ad() else "WATCH AD: CONTINUE", UI.GREEN, 50)
		free.name = "AdContinueBtn"
		free.custom_minimum_size.y = 160
		free.pressed.connect(func() -> void: Monetize.reward(_revive))
		v.add_child(free)
	if not continued and Save.geti("coins") >= Save.CONTINUE_PRICE:
		var cont := UI.button("Continue  %d" % Save.CONTINUE_PRICE, UI.GOLD.darkened(0.3), 52, UI.tex("coin"))
		cont.name = "ContinueBtn"
		cont.custom_minimum_size.y = 160
		cont.pressed.connect(_continue)
		v.add_child(cont)
	var retry := UI.button("TRY AGAIN", UI.GREEN if continued or not Monetize.can_reward() else UI.PURPLE, 56)
	retry.custom_minimum_size.y = 160
	retry.pressed.connect(func() -> void: app.go("game", args))
	v.add_child(retry)
	var home := UI.button("Home", UI.PURPLE, 48, UI.tex("home"))
	home.pressed.connect(func() -> void: app.go("home"))
	v.add_child(home)
	app.show_modal(v, func() -> void: app.go("home"))

## Pay coins to get one heart back and keep the board as it is (once per attempt).
func _continue() -> void:
	if Save.spend(Save.CONTINUE_PRICE):
		Sfx.play("coin")
		_revive()

func _revive() -> void:
	if continued or finished:
		return
	continued = true
	hearts = 1
	playing = true
	board.interactive = true
	app.close_modal()
	if _buddy != null:
		_buddy.cheer("One more try!")
	_refresh_hud()

# ---------------------------------------------------------------------- pause

func _save_progress() -> void:
	Save.flush()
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
	var resume := UI.button("RESUME", UI.GREEN, 56, UI.tex("l_play"))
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
		if what == NOTIFICATION_APPLICATION_PAUSED and playing and not Monetize.busy:
			_pause()
