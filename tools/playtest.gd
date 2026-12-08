extends Node
## Automated play-through used for the release play test. It drives the real UI
## with synthetic touches, checks game state after every step and saves screenshots.
##   godot --path . -- --playtest
const OUT := "user://playtest/"
var app
var log_lines: Array = []
var fails := 0
var shot_no := 0

func _ready() -> void:
	app = get_parent()
	DirAccess.make_dir_recursive_absolute(OUT)
	run.call_deferred()

func note(msg: String) -> void:
	log_lines.append(msg)
	print("[playtest] ", msg)

func check(cond: bool, msg: String) -> void:
	if cond:
		note("PASS  " + msg)
	else:
		fails += 1
		note("FAIL  " + msg)

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	shot_no += 1
	get_viewport().get_texture().get_image().save_png("%s%02d_%s.png" % [OUT, shot_no, nm])

func touch(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	pos = get_viewport().get_final_transform() * pos
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)

func move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	pos = get_viewport().get_final_transform() * pos
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)

func tap(pos: Vector2) -> void:
	touch(pos, true)
	await get_tree().process_frame
	touch(pos, false)
	await get_tree().process_frame

func cell_pos(cell: int) -> Vector2:
	var b = app.screen.board
	return b.global_position + b.cell_rect(cell).get_center()

func double_tap(cell: int) -> void:
	await tap(cell_pos(cell))
	await wait(0.08)
	await tap(cell_pos(cell))
	await wait(0.12)

func find_button(root: Node, text: String) -> Button:
	for c in root.get_children():
		if c is Button and c.is_visible_in_tree() and c.text.begins_with(text):
			return c
		var r := find_button(c, text)
		if r != null:
			return r
	return null

func press(text: String) -> bool:
	var b := find_button(app, text)
	if b == null:
		return false
	await tap(b.global_position + b.size * 0.5)
	await wait(0.4)
	return true

func wrong_open_cell(b) -> int:
	for i in b.n * b.n:
		if b.dinos[i] == 0 and b.marks[i] == 0 and b.puzzle.solution[i / b.n] != i % b.n and not b._conflicts(i):
			return i
	return -1

func solve(b) -> void:
	for r in b.n:
		var cell: int = r * b.n + b.puzzle.solution[r]
		if b.dinos[cell] == 0:
			await double_tap(cell)

func run() -> void:
	Save.reset()
	Save.data["seen_howto"] = false
	await wait(0.5)
	app.go("home")
	app.show_howto()
	await wait(0.6)
	await shot("howto")
	check(await press("Got it"), "how-to modal closes with its button")
	check(not app.has_modal(), "no modal left on home")
	await shot("home")

	# ---- level 1: marks, drag, wrong move, blocked move, win
	check(await press("PLAY"), "PLAY button opens the game")
	check(app.screen_name == "game" and app.screen.board != null, "level 1 board is ready")
	var b = app.screen.board
	await shot("level1_start")
	var free := wrong_open_cell(b)
	await tap(cell_pos(free))
	await wait(0.5)
	check(b.marks[free] == 1, "single tap marks an X")
	await tap(cell_pos(free))
	await wait(0.5)
	check(b.marks[free] == 0, "second slow tap clears the X")
	touch(cell_pos(0), true)
	for c in range(1, b.n):
		move(cell_pos(c))
		await get_tree().process_frame
	touch(cell_pos(b.n - 1), false)
	await wait(0.5)
	var dragged := 0
	for c in b.n:
		if b.marks[c] == 1: dragged += 1
	check(dragged == b.n, "dragging marks a whole row (%d/%d)" % [dragged, b.n])
	touch(cell_pos(0), true)
	for c in range(1, b.n):
		move(cell_pos(c))
		await get_tree().process_frame
	touch(cell_pos(b.n - 1), false)
	await wait(0.5)
	dragged = 0
	for c in b.n:
		if b.marks[c] == 1: dragged += 1
	check(dragged == 0, "dragging again erases the marks")
	var first: int = b.puzzle.solution[0]
	await double_tap(first)
	check(b.dinos[first] == 1 and b.placed_count == 1, "double-tap places a correct dino")
	var autos := 0
	for i in b.n * b.n:
		if b.marks[i] == 2: autos += 1
	check(autos >= b.n * 2 - 2, "auto-X marks row, column, region and neighbours (%d tiles)" % autos)
	await wait(0.1)
	await shot("level1_first_dino")
	var blocked_cell := -1
	for i in b.n * b.n:
		if b.marks[i] == 2:
			blocked_cell = i
			break
	await double_tap(blocked_cell)
	check(app.screen.hearts == 3 and b.dinos[blocked_cell] == 0, "double-tap on a ruled-out tile is refused without losing a heart")
	var bad := wrong_open_cell(b)
	if bad >= 0:
		await double_tap(bad)
		check(app.screen.hearts == 2 and b.dinos[bad] == 0, "wrong guess costs one heart and places nothing")
		await shot("level1_wrong")
	app.go_back()
	await wait(0.5)
	check(app.has_modal(), "back button opens the pause menu")
	await shot("pause")
	var t_paused: float = app.screen.elapsed
	await wait(0.6)
	check(is_equal_approx(app.screen.elapsed, t_paused), "timer stops while paused")
	check(await press("Resume"), "resume closes the pause menu")
	await solve(b)
	await wait(0.5)
	await shot("level1_celebrate")
	await wait(2.2)
	check(app.has_modal() and app.screen.finished, "win modal appears after the last dino")
	check(Save.stars_for(1) == 2 and Save.geti("unlocked") == 2, "level 1 saved with 2 stars and level 2 unlocked")
	await shot("level1_win")

	# ---- resume mid-level
	check(await press("Next Level"), "Next Level opens level 2")
	b = app.screen.board
	await double_tap(b.puzzle.solution[0])
	await wait(0.3)
	app.screen._save_progress()
	app.go("home")
	await wait(0.4)
	await press("PLAY")
	b = app.screen.board
	check(b.placed_count == 1, "in-progress level is restored after leaving")

	# ---- hint
	var hints_before: int = Save.geti("hints")
	check(await press("Hint"), "hint button pressed")
	check(b.placed_count == 2 and Save.geti("hints") == hints_before - 1, "hint places a dino and uses one hint")
	await solve(b)
	await wait(2.4)
	check(Save.stars_for(2) == 2, "hinted level is capped at 2 stars")

	# ---- fail state
	app.go("game", {"mode": "level", "level": 3})
	await wait(0.5)
	b = app.screen.board
	for k in 3:
		var w := wrong_open_cell(b)
		if w >= 0:
			await double_tap(w)
	await wait(1.4)
	check(app.screen.hearts == 0 and app.has_modal(), "three wrong guesses end the level")
	await shot("fail")
	check(await press("Try Again"), "Try Again restarts the level")
	check(app.screen.hearts == 3 and app.screen.board.placed_count == 0, "restart gives a clean board and 3 hearts")

	# ---- every shipped level loads and its stored answer wins
	var bad_levels := 0
	var Puzzle = load("res://scripts/puzzle.gd")
	for d in app.levels:
		var p = Puzzle.from_dict(d)
		if p == null or p.count_solutions(2) != 1:
			bad_levels += 1
	check(app.levels.size() == 150 and bad_levels == 0, "all 150 shipped levels load with exactly one solution")

	# ---- big board (9x9) with colour-blind patterns
	Save.data["patterns"] = true
	Save.data["unlocked"] = 130
	for i in range(1, 130):
		Save.data["stars"][str(i)] = 3
	Save.collect_new_unlocks()
	app.go("game", {"mode": "level", "level": 130})
	await wait(0.6)
	b = app.screen.board
	check(b.n == 9, "level 130 is a 9x9 board")
	for r in 5:
		await double_tap(r * 9 + b.puzzle.solution[r])
	await wait(0.4)
	await shot("level130_9x9_patterns")
	Save.data["patterns"] = false

	# ---- daily
	app.go("home")
	await wait(0.4)
	check(await press("Daily Puzzle"), "daily button opens the daily puzzle")
	var waited := 0.0
	while app.screen.board == null and waited < 20.0:
		await wait(0.2)
		waited += 0.2
	check(app.screen.board != null, "daily puzzle generated on device in %.1fs" % waited)
	b = app.screen.board
	var again = Puzzle.daily(Save.today(), Save.weekday())
	check(again.regions == b.puzzle.regions and again.solution == b.puzzle.solution, "daily puzzle is deterministic for today's date")
	await shot("daily_start")
	await solve(b)
	await wait(2.4)
	check(Save.daily_done_today() and Save.geti("streak") == 1, "daily solve recorded, streak = 1")
	await shot("daily_win")
	check(await press("Share"), "share button pressed")
	await wait(1.0)
	var card := "user://dinoqueens_share.png"
	check(FileAccess.file_exists(card), "share card image rendered")
	if FileAccess.file_exists(card):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(card), ProjectSettings.globalize_path(OUT + "share_card.png"))
	await press("Home")
	await wait(0.5)
	check(app.screen_name == "home", "Home returns to the home screen")
	await shot("home_after_daily")

	# ---- menus
	await press("Levels")
	await wait(0.6)
	check(app.screen_name == "levels", "levels screen opens")
	await shot("levels")
	app.go_back()
	await wait(0.4)
	await press("Dinos")
	await wait(0.5)
	check(app.screen_name == "skins", "dino collection opens")
	await shot("dinos")
	app.go("settings")
	await wait(0.5)
	await shot("settings")
	check(await press("ON"), "a settings toggle responds")
	check(Save.flag("sound") == false, "sound toggle persisted OFF")
	Save.data["sound"] = true
	await press("Privacy Policy")
	await wait(0.4)
	check(app.has_modal(), "privacy policy opens in-app")
	await shot("privacy")
	app.go_back()
	await wait(0.3)

	# ---- streak rules (pure logic)
	Save.data["last_daily"] = Save.day_num() - 1
	Save.data["streak"] = 4
	var info: Dictionary = Save.complete_daily(50)
	check(info["streak"] == 5, "solving on consecutive days extends the streak")
	Save.data["last_daily"] = Save.day_num() - 3
	check(Save.current_streak() == 0, "a missed streak shows as 0")
	Save.data["freezes"] = 1
	Save.data["last_daily"] = Save.day_num() - 2
	info = Save.complete_daily(50)
	check(info["froze"] and info["streak"] == 6 and Save.geti("freezes") == 0, "a streak shield covers one missed day")

	# ---- persistence round trip
	Save.flush()
	var stars_before: int = Save.total_stars()
	Save.load_data()
	check(Save.total_stars() == stars_before and Save.geti("unlocked") == 130, "save file round-trips")

	note("RESULT: %d failure(s)" % fails)
	var f := FileAccess.open(OUT + "log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log_lines))
	f.close()
	Save.reset()
	get_tree().quit(1 if fails > 0 else 0)
