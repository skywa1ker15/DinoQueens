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
		if c is Button and c.is_visible_in_tree() and not c.disabled and c.text != "" and c.text.begins_with(text):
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

func press_node(node_name: String) -> bool:
	var b = app.find_child(node_name, true, false)
	if b == null or not b.is_visible_in_tree():
		return false
	await tap(b.global_position + b.size * 0.5)
	await wait(0.5)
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
	var pen = app.find_child("Playpen", true, false)
	check(pen != null and pen.pets.size() >= 1 and app.find_child("EventPill", true, false) != null, "home shows the dino playpen and today's event")
	if pen != null:
		var pet = pen.pets[0]
		var at: Vector2 = pen.global_position + pen._centre(pet)
		await tap(at)
		check(pen.pokes == 1 and pet.state == "hop", "tapping a home dino makes it jump")
		await wait(1.0)
		at = pen.global_position + pen._centre(pet)
		touch(at, true)
		await get_tree().process_frame
		for k in 6:
			move(at + Vector2(25.0 * (k + 1), -35.0 * (k + 1)))
			await get_tree().process_frame
		check(pet.state == "held" and pet.h > 100.0, "a home dino can be picked up")
		touch(at + Vector2(150, -210), false)
		await get_tree().process_frame
		check(pen.throws == 1 and pen.pokes == 1 and pet.state == "air", "letting go tosses the dino")
		await wait(2.5)
		check(pet.state == "walk" and pet.h == 0.0 and absf(pet.rotation) < 0.01, "a tossed dino lands back on its feet")
		await tap(pen.global_position + Vector2(50, pen.size.y * 0.3))
		check(pen.treats.size() == 1, "tapping the ground drops a berry")
		await shot("home_berry")
		await wait(3.5)
		check(pen.fed == 1 and pen.treats.is_empty(), "the dino runs to the berry and eats it")
		await wait(1.2)

	# ---- level 1: marks, drag, wrong move, blocked move, win
	check(await press_node("PlayBtn"), "PLAY button opens the game")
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
	check(b._sprites[first].material is ShaderMaterial, "placed dinos run the idle animation")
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
	check(await press("RESUME"), "resume closes the pause menu")
	await solve(b)
	await wait(0.5)
	await shot("level1_celebrate")
	await wait(2.2)
	check(app.has_modal() and app.screen.finished, "win modal appears after the last dino")
	check(Save.stars_for(1) == 2 and Save.geti("unlocked") == 2, "level 1 saved with 2 stars and level 2 unlocked")
	check(app.screen.max_combo >= 4, "combo counter tracked the placement run (best x%d)" % app.screen.max_combo)
	check(Save.geti("coins") > 100 and Save.geti("xp") > 0, "win pays coins (%d) and XP (%d)" % [Save.geti("coins"), Save.geti("xp")])
	check(Save.geti("chest_prog") == 1 and Save.geti("solved") == 1, "win counts toward the treasure chest")
	await shot("level1_win")

	# ---- resume mid-level
	check(await press("NEXT LEVEL"), "Next Level opens level 2")
	b = app.screen.board
	await double_tap(b.puzzle.solution[0])
	await wait(0.3)
	app.screen._save_progress()
	app.go("home")
	await wait(0.7)
	check(app.has_modal() and Save.login_available(), "daily gift pops up on returning home")
	await shot("daily_gift")
	var coins_before: int = Save.geti("coins")
	check(await press("CLAIM"), "Claim button pressed")
	await wait(0.3)
	check(Save.geti("coins") == coins_before + 30 and not Save.login_available() and not app.has_modal(), "day-1 gift pays 30 coins once")
	await shot("home_after_gift")
	await press_node("PlayBtn")
	b = app.screen.board
	check(b.placed_count == 1, "in-progress level is restored after leaving")

	# ---- hint
	var hints_before: int = Save.geti("hints")
	check(await press_node("HintBtn"), "hint button pressed")
	check(b.placed_count == 2 and Save.geti("hints") == hints_before - 1, "hint places a dino and uses one hint")
	await solve(b)
	await wait(2.4)
	check(Save.stars_for(2) == 2, "hinted level is capped at 2 stars")
	check(int(Save.level_info()[0]) >= 2, "XP from two wins reaches player level 2")
	check(app.screen.session_wins == 2, "session win streak counts 2 wins")
	await shot("level2_win_levelup")

	# ---- fail state
	app.go("game", {"mode": "level", "level": 3})
	await wait(0.5)
	b = app.screen.board
	Save.data["hints"] = 0
	Save.data["coins"] = 200
	app.screen._refresh_hud()
	check(await press_node("HintBtn"), "hint button pressed with no hints left")
	check(b.placed_count == 1 and Save.geti("coins") == 200 - Save.HINT_PRICE, "a hint can be bought for %d coins" % Save.HINT_PRICE)
	for k in 3:
		var w := wrong_open_cell(b)
		if w >= 0:
			await double_tap(w)
	await wait(1.4)
	check(app.screen.hearts == 0 and app.has_modal(), "three wrong guesses end the level")
	await shot("fail")
	coins_before = Save.geti("coins")
	check(await press_node("ContinueBtn"), "Continue button pressed")
	check(app.screen.hearts == 1 and not app.has_modal() and b.placed_count == 1 and Save.geti("coins") == coins_before - Save.CONTINUE_PRICE, "Continue costs coins, restores 1 heart and keeps the board")
	await double_tap(wrong_open_cell(b))
	await wait(1.4)
	check(app.has_modal() and app.find_child("ContinueBtn", true, false) == null, "Continue is offered only once per attempt")
	check(app.screen.session_wins == 0, "failing resets the session win streak")
	check(await press("TRY AGAIN"), "Try Again restarts the level")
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
	check(await press_node("DailyCard"), "daily card opens the daily puzzle")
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

	# ---- missions
	check(await press_node("MissionsCard"), "missions card opens the missions dialog")
	check(app.has_modal(), "missions dialog is shown")
	await shot("missions")
	var ready: int = Save.missions_claimable()
	if ready > 0:
		coins_before = Save.geti("coins")
		for i in 3:
			var cb = app.find_child("Claim%d" % i, true, false)
			if cb != null and not cb.disabled:
				await tap(cb.global_position + cb.size * 0.5)
				await wait(0.5)
				break
		check(Save.geti("coins") > coins_before and Save.missions_claimable() == ready - 1, "claiming a finished mission pays coins")
		await shot("missions_claimed")
	else:
		note("INFO  no mission was claimable today (%s)" % str(Save.missions()))
	await press("Close")
	await wait(0.5)
	check(app.screen_name == "home" and not app.has_modal(), "missions dialog closes back to home")

	# ---- menus
	await press_node("LevelsCard")
	await wait(0.6)
	check(app.screen_name == "levels", "world map opens")
	var map = app.screen
	check(map.find_child("Avatar", true, false) != null and map.find_child("Stop130", true, false) != null, "map shows the current stop and the player's dino")
	check(map._isles.size() == 30 and map._pos.size() == 150, "map is built from 30 floating islands holding 150 stops")
	check(map.find_child("Stop131", true, false).disabled and not map.find_child("Stop129", true, false).disabled, "stops beyond the current level are locked")
	await shot("map_sky")
	map.focus_level(100)
	await wait(0.3)
	await shot("map_cave")
	map.focus_level(62)
	await wait(0.3)
	await shot("map_volcano")
	map.focus_level(36)
	await wait(0.3)
	await shot("map_forest")
	map.focus_level(10)
	await wait(0.3)
	coins_before = Save.geti("coins")
	check(Save.map_chest_state(1) == "ready", "treasure stop after level 10 is ready")
	await press_node("Treasure1")
	check(Save.geti("coins") >= coins_before + 80 and Save.map_chest_state(1) == "claimed", "map treasure pays out")
	coins_before = Save.geti("coins")
	await press_node("Treasure1")
	check(Save.geti("coins") == coins_before, "a map treasure pays only once")
	await shot("map_meadow")
	await press_node("Stop10")
	await wait(0.5)
	check(app.screen_name == "game" and app.screen.level == 10 and app._bg_name == "meadow", "tapping a stop opens that level with its location backdrop")
	app.go("home")
	await wait(0.4)
	await press_node("DinosCard")
	await wait(0.5)
	check(app.screen_name == "skins", "customize screen opens")
	await shot("customize")
	Save.data["coins"] = 500
	await press_node("Theme_neon")
	check(app.has_modal(), "buying a theme asks for confirmation")
	await press("Buy")
	await wait(0.4)
	check(Save.owns_theme("neon") and Save.data["board_theme"] == "neon" and Save.geti("coins") == 250, "board theme bought for 250 coins and selected")
	var drop = app.screen.find_child("Backdrop_volcano", true, false)
	app.screen.find_children("*", "ScrollContainer", true, false)[0].ensure_control_visible(drop)
	await wait(0.3)
	await press_node("Backdrop_volcano")
	await wait(0.4)
	check(Save.data["backdrop"] == "volcano" and app._bg_name == "volcano", "an unlocked backdrop can be selected")
	await shot("customize_backdrops")
	app.go("game", {"mode": "level", "level": 129})
	await wait(0.6)
	check(app._bg_name == "volcano", "chosen backdrop overrides the map location")
	await shot("theme_neon_volcano")
	Save.data["backdrop"] = "auto"
	Save.data["board_theme"] = "candy"
	app.go("home")
	await wait(0.5)
	await press_node("SettingsBtn")
	await wait(0.5)
	check(app.screen_name == "settings", "gear button opens settings")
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

	# ---- reward rules (pure logic)
	Save.data["login_day"] = Save.day_num() - 1
	var idx: int = Save.geti("login_idx")
	coins_before = Save.geti("coins")
	var gift: Dictionary = Save.claim_login()
	check(gift == Save.LOGIN_REWARDS[idx] and Save.geti("coins") == coins_before + int(gift["coins"]) and Save.claim_login().is_empty(), "next-day gift advances the 7-day track and cannot be claimed twice")
	Save.data["login_day"] = Save.day_num() - 5
	check(Save.geti("login_idx") == idx + 1 and Save.login_available(), "skipping days keeps the gift track position")
	Save.data["missions"] = {}
	var ms: Array = Save.missions()
	check(ms.size() == 3 and ms[0]["id"] != ms[1]["id"] and ms[1]["id"] != ms[2]["id"], "three distinct daily missions are dealt")
	check(Save.claim_mission(0).is_empty(), "an unfinished mission cannot be claimed")
	for m in ms:
		Save.mission_event(m["id"], m["goal"])
	var r1: Dictionary = Save.claim_mission(0)
	var r2: Dictionary = Save.claim_mission(1)
	var r3: Dictionary = Save.claim_mission(2)
	check(not r1.has("chest") and not r2.has("chest") and r3.has("chest") and Save.claim_mission(2).is_empty(), "finishing all three missions opens one bonus chest")
	Save.data["chest_prog"] = Save.chest_every() - 1
	coins_before = Save.geti("coins")
	var chest: Dictionary = Save.add_solve()
	check(int(chest.get("coins", 0)) >= 80 and Save.geti("chest_prog") == 0 and Save.geti("coins") == coins_before + int(chest["coins"]), "every 5th solve opens a treasure chest")
	Save.data["xp"] = 0
	Save.data["hints"] = 0
	check(Save.add_xp(100) == 1 and int(Save.level_info()[0]) == 2 and Save.geti("hints") == 1, "levelling up pays a hint and coins")
	Save.data["coins"] = 10
	check(not Save.spend(40) and Save.geti("coins") == 10, "coins cannot go negative")

	# ---- map, event and theme rules (pure logic)
	var ev_ok := true
	for e in Save.EVENTS:
		if float(e["coins"]) < 1.0 or float(e["xp"]) < 1.0 or int(e["chest"]) < 2:
			ev_ok = false
	check(ev_ok and Save.EVENTS.size() == 7 and Save.chest_every() == int(Save.event()["chest"]), "every weekday has a valid event")
	check(Save.world_of(1)["bg"] == "meadow" and Save.world_of(56)["bg"] == "volcano" and Save.world_of(999)["bg"] == "sky", "levels map to their locations")
	Save.data["unlocked"] = 5
	check(not Save.backdrop_unlocked("sky") and Save.backdrop_unlocked("meadow") and Save.map_chest_state(2) == "locked", "later backdrops and treasures stay locked")
	Save.data["coins"] = 10
	check(not Save.pick_theme("sunset", 300) and not Save.owns_theme("sunset"), "a theme cannot be bought without enough coins")
	Save.data["unlocked"] = 130

	# ---- interactive board: eggs, pokes, combo timer, shield
	Save.clear_progress("level:90")
	app.go("game", {"mode": "level", "level": 90})
	await wait(1.2)
	b = app.screen.board
	var g = app.screen
	var seen := {"hatched": 0, "poked": 0}
	b.hatched.connect(func(_c: int) -> void: seen["hatched"] += 1)
	b.poked.connect(func(_c: int) -> void: seen["poked"] += 1)
	Save.data["coins"] = 100
	var first_cell: int = b.puzzle.solution[0]
	b.try_place(first_cell)
	check(b._eggs.has(first_cell) and seen["hatched"] == 0 and b._sprites[first_cell].scale.length() < 0.01, "a placed dino starts as an egg")
	await shot("egg")
	await wait(0.7)
	check(seen["hatched"] == 1 and not b._eggs.has(first_cell) and b._sprites[first_cell].scale.is_equal_approx(Vector2.ONE), "the egg hatches into the dino")
	check(g.combo == 1 and g.fever > 0.0 and g._fever_bar.value > 0.5, "placing a dino starts the combo timer")
	await tap(cell_pos(first_cell))
	await wait(0.5)
	check(seen["poked"] == 1 and b.placed_count == 1, "tapping a placed dino makes it react")
	await double_tap(b.n + b.puzzle.solution[1])
	check(g.combo == 2 and Save.geti("coins") == 102, "a second dino inside the timer pays a combo bonus")
	g.fever = 0.05
	await wait(0.4)
	check(g.combo == 0 and g.fever == 0.0, "the combo ends when the timer runs out")
	coins_before = Save.geti("coins")
	check(await press_node("ShieldBtn") and g.shield and Save.geti("coins") == coins_before - g.SHIELD_PRICE, "a shield can be bought for %d coins" % g.SHIELD_PRICE)
	await double_tap(wrong_open_cell(b))
	await wait(0.3)
	check(g.hearts == 3 and not g.shield, "the shield absorbs one wrong guess")
	await shot("shielded")
	await double_tap(wrong_open_cell(b))
	await wait(0.3)
	check(g.hearts == 2, "the next wrong guess costs a heart again")

	# ---- income layer: with no Play bridge nothing is offered and nothing is faked
	app.go("home", {"quiet": true})
	await wait(0.5)
	check(not Monetize.can_reward() and not Monetize.store_ready(), "without the Play bridge no ad and no store are reported")
	check(await press_node("ShopBtn") and app.screen_name == "shop", "coin button on home opens the shop")
	var buy = app.find_child("Buy_pro_unlock", true, false)
	var free_btn = app.find_child("FreeCoins", true, false)
	check(buy != null and buy.disabled and buy.text == "-" and free_btn != null and free_btn.disabled, "shop shows no price and blocks buying while the store is unreachable")
	await shot("shop_offline")
	Save.clear_progress("level:3")
	app.go("game", {"mode": "level", "level": 3})
	await wait(0.5)
	Save.data["hints"] = 0
	Save.data["coins"] = 0
	app.screen._refresh_hud()
	await press_node("HintBtn")
	check(not app.has_modal() and app.screen.board.placed_count == 0, "no ad offer appears when no ad can be shown")

	# ---- from here a test double stands in for Google's ad and billing services
	Monetize.enable_mock()
	app.go("shop")
	await wait(0.5)
	check(await press_node("FreeCoins") and Save.geti("coins") == Save.AD_COINS and Save.ad_coins_left() == Save.AD_COINS_PER_DAY - 1, "watching a rewarded ad in the shop pays %d coins" % Save.AD_COINS)
	await press_node("FreeCoins")
	await press_node("FreeCoins")
	await press_node("FreeCoins")
	check(Save.geti("coins") == Save.AD_COINS * Save.AD_COINS_PER_DAY and Save.ad_coins_left() == 0, "free ad coins stop at %d a day" % Save.AD_COINS_PER_DAY)
	coins_before = Save.geti("coins")
	check(await press_node("Buy_coins_500") and Save.geti("coins") == coins_before + 500, "buying a coin pack delivers 500 coins")
	await shot("shop")

	# rewarded placements in a level: free hint, free continue, double coins
	Save.clear_progress("level:3")
	app.go("game", {"mode": "level", "level": 3})
	await wait(0.5)
	b = app.screen.board
	Save.data["hints"] = 0
	Save.data["coins"] = 0
	app.screen._refresh_hud()
	await press_node("HintBtn")
	check(app.has_modal() and app.find_child("AdHintBtn", true, false) != null and app.find_child("CoinHintBtn", true, false) == null, "out of hints: a free ad hint is offered")
	await shot("hint_offer")
	check(await press_node("AdHintBtn") and not app.has_modal() and b.placed_count == 1 and Save.geti("coins") == 0, "ad hint places a dino at no cost")
	for k in 3:
		var w2 := wrong_open_cell(b)
		if w2 >= 0:
			await double_tap(w2)
	await wait(1.4)
	check(app.find_child("AdContinueBtn", true, false) != null and app.find_child("ContinueBtn", true, false) == null, "out of hearts: a free ad continue is offered")
	await shot("fail_ad_continue")
	check(await press_node("AdContinueBtn") and app.screen.hearts == 1 and not app.has_modal() and b.placed_count == 1, "ad continue restores one heart and keeps the board")
	await solve(b)
	await wait(2.2)
	var dbl = app.find_child("DoubleBtn", true, false)
	check(app.has_modal() and dbl != null, "win screen offers to double the coins")
	coins_before = Save.geti("coins")
	var gain: int = dbl.text.get_slice("+", 1).to_int() if dbl != null else -1
	await shot("win_double")
	await press_node("DoubleBtn")
	check(gain > 0 and Save.geti("coins") == coins_before + gain and dbl.disabled, "double coins pays the win's %d coins a second time" % gain)
	await press_node("DoubleBtn")
	check(Save.geti("coins") == coins_before + gain, "double coins cannot be claimed twice")

	# purchases: theme pack and Pro
	check(not Save.owns_theme("royal") and not Save.pick_theme("royal", 0), "pack themes cannot be had without the Theme Pack")
	app.go("shop")
	await wait(0.5)
	check(await press_node("Buy_theme_pack") and Save.flag("theme_pack") and Save.owns_theme("royal") and Save.owns_theme("sunset"), "Theme Pack unlocks every board theme")
	check(await press_node("Buy_pro_unlock") and Save.flag("pro") and not Monetize.needs_ad(), "Pro unlock is delivered")
	buy = app.find_child("Buy_pro_unlock", true, false)
	check(buy != null and buy.disabled and buy.text == "OWNED", "an owned product cannot be bought again")
	await shot("shop_owned")
	app.go("skins")
	await wait(0.5)
	check(app.find_child("Theme_galaxy", true, false) != null, "pack themes are listed on the Customize screen")
	await shot("customize_pack")
	Save.data["login_day"] = 0
	var pro_idx: int = Save.geti("login_idx")
	check(int(Save.claim_login()["coins"]) == 2 * int(Save.LOGIN_REWARDS[pro_idx]["coins"]), "Pro doubles Daily Gift coins")
	Save.clear_progress("level:4")
	app.go("game", {"mode": "level", "level": 4})
	await wait(0.5)
	Save.data["hints"] = 0
	app.screen._refresh_hud()
	await press_node("HintBtn")
	check(not app.has_modal() and app.screen.board.placed_count == 1, "Pro gives hints straight away, with no ad")

	# what Google Play reports is the source of truth for owned products
	Monetize._on_purchases_loaded(6, "[]")
	check(Save.flag("pro"), "a failed purchase query changes nothing")
	Monetize._on_purchases_loaded(0, '[{"ids":["pro_unlock"],"token":"t1","purchased":false,"acknowledged":false}]')
	check(not Save.flag("pro") and not Save.flag("theme_pack"), "products Play no longer lists (refund) or still pending are not owned")
	Monetize._on_purchases_loaded(0, '[{"ids":["pro_unlock"],"token":"t1","purchased":true,"acknowledged":true}]')
	check(Save.flag("pro") and not Save.flag("theme_pack"), "restore brings back exactly what the account owns")
	Save.reset()
	check(Save.flag("pro"), "Reset Progress keeps purchases")
	Save.data["pro"] = false

	# ---- retention: welcome-back gift, streak rescue, first win of the day
	Save.data["solved"] = 3
	Save.data["coins"] = 0
	Save.data["hints"] = 0
	Save.data["last_seen"] = Save.day_num() - 3
	var back: Dictionary = Save.comeback()
	check(int(back.get("coins", 0)) == 150 and Save.geti("coins") == 150 and Save.geti("hints") == 1 and Save.comeback().is_empty(), "3 days away pays a 150-coin welcome-back gift once")
	Save.data["last_seen"] = Save.day_num() - 2
	Save.data["login_day"] = Save.day_num()
	app.go("home")
	await wait(0.6)
	check(app.has_modal() and Save.geti("coins") == 250, "welcome-back gift is shown on the home screen")
	await shot("welcome_back")
	await press("THANKS")
	Save.data["streak"] = 6
	Save.data["freezes"] = 0
	Save.data["last_daily"] = Save.day_num() - 6
	check(Save.lost_streak() == 0, "an old lost streak cannot be bought back")
	Save.data["last_daily"] = Save.day_num() - 3
	check(Save.current_streak() == 0 and Save.lost_streak() == 6 and Save.repair_offer_due(), "a streak lost this week can be rescued")
	app.go("home")
	await wait(0.6)
	check(app.has_modal() and app.find_child("RepairAdBtn", true, false) != null, "streak rescue is offered on the home screen")
	await shot("streak_rescue")
	check(await press_node("RepairAdBtn") and Save.current_streak() == 6 and not Save.repair_offer_due(), "rescue restores the streak and is not offered again")
	Save.data["first_win"] = 0
	check(Save.take_first_win() and not Save.take_first_win(), "first-win bonus is available once a day")
	Save.data["unlocked"] = 130
	app.go("home", {"quiet": true})
	await wait(0.3)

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
