extends Node
## Persistent player data (settings, progress, streaks). Stored locally only.

const PATH := "user://save.json"
const LAUNCH_DAY := {"year": 2026, "month": 12, "day": 1}

const DINOS := [
	{"id": "trex", "name": "T-Rex", "kind": "", "need": 0},
	{"id": "triceratops", "name": "Triceratops", "kind": "stars", "need": 10},
	{"id": "stego", "name": "Stegosaurus", "kind": "stars", "need": 30},
	{"id": "bronto", "name": "Brontosaurus", "kind": "stars", "need": 60},
	{"id": "ptero", "name": "Pterodactyl", "kind": "stars", "need": 100},
	{"id": "royal", "name": "Royal Rex", "kind": "streak", "need": 3},
	{"id": "astronaut", "name": "Astro Rex", "kind": "stars", "need": 180},
	{"id": "ninja", "name": "Ninja Rex", "kind": "streak", "need": 7},
	{"id": "wizard", "name": "Wizard Rex", "kind": "stars", "need": 280},
	{"id": "rainbow", "name": "Rainbow Rex", "kind": "dailies", "need": 10},
	{"id": "winter", "name": "Frosty Rex", "kind": "streak", "need": 14},
]

const LOGIN_REWARDS := [{"coins": 30}, {"coins": 40}, {"coins": 50, "hints": 1}, {"coins": 60}, {"coins": 80},
	{"coins": 100, "hints": 1}, {"coins": 200, "shield": 1}]
const MISSION_POOL := [
	{"id": "solve", "text": "Solve %d puzzles", "goal": 3, "coins": 40},
	{"id": "dinos", "text": "Place %d dinos", "goal": 25, "coins": 30},
	{"id": "perfect", "text": "Finish %d puzzles with no mistakes", "goal": 2, "coins": 50},
	{"id": "daily", "text": "Solve the Daily Puzzle", "goal": 1, "coins": 50},
	{"id": "stars", "text": "Earn %d stars", "goal": 6, "coins": 40},
	{"id": "minutes", "text": "Play for %d minutes", "goal": 10, "coins": 50},
	{"id": "combo", "text": "Reach a x%d combo", "goal": 5, "coins": 30},
]
const TITLES := ["Hatchling", "Egg Hunter", "Trail Finder", "Fern Scout", "Dino Wrangler", "Fossil Sage", "Jungle Royal", "Dino Queen"]
const CHEST_EVERY := 5
## Map locations. "bg" is the backdrop that unlocks when the location is reached.
const WORLDS := [
	{"name": "Hatchling Meadow", "from": 1, "to": 30, "n": 5, "bg": "meadow", "color": "4ade80"},
	{"name": "Fern Forest", "from": 31, "to": 55, "n": 6, "bg": "forest", "color": "22c58b"},
	{"name": "Volcano Ridge", "from": 56, "to": 80, "n": 7, "bg": "volcano", "color": "ff7a59"},
	{"name": "Crystal Cave", "from": 81, "to": 120, "n": 8, "bg": "cave", "color": "5bd0ff"},
	{"name": "Sky Islands", "from": 121, "to": 150, "n": 9, "bg": "sky", "color": "c9b8ff"},
]
const BACKDROPS := [["auto", "Follow the map"], ["night", "Night"], ["dusk", "Dusk"], ["meadow", "Meadow"],
	["forest", "Forest"], ["volcano", "Volcano"], ["cave", "Crystal Cave"], ["sky", "Sky Islands"]]
## One event per weekday (0 = Sunday). Works offline, same for everyone.
const EVENTS := [
	{"name": "Dino Party", "text": "Double coins on every win", "coins": 2.0, "xp": 1.0, "chest": 5},
	{"name": "Brain Boost", "text": "Double XP on every win", "coins": 1.0, "xp": 2.0, "chest": 5},
	{"name": "Treasure Trail", "text": "Chest every 3 wins", "coins": 1.0, "xp": 1.0, "chest": 3},
	{"name": "Coin Rush", "text": "+50% coins on every win", "coins": 1.5, "xp": 1.0, "chest": 5},
	{"name": "Brain Boost", "text": "Double XP on every win", "coins": 1.0, "xp": 2.0, "chest": 5},
	{"name": "Treasure Trail", "text": "Chest every 3 wins", "coins": 1.0, "xp": 1.0, "chest": 3},
	{"name": "Dino Party", "text": "Double coins on every win", "coins": 2.0, "xp": 1.0, "chest": 5},
]
const HINT_PRICE := 40
const CONTINUE_PRICE := 60
const FIRST_WIN_BONUS := 25
const REPAIR_PRICE := 150
const AD_COINS := 50
const AD_COINS_PER_DAY := 3

var data: Dictionary = {}

func _defaults() -> Dictionary:
	return {
		"version": 1, "unlocked": 1, "stars": {}, "best": {}, "hints": 3,
		"sound": true, "music": true, "haptics": true, "auto_x": true, "patterns": false,
		"skin": "mix", "streak": 0, "best_streak": 0, "last_daily": 0, "daily_time": 0,
		"dailies": 0, "freezes": 0, "rate_asked": false, "seen_howto": false,
		"progress": {}, "known": ["trex"], "daily_cache": {},
		"coins": 100, "xp": 0, "login_day": 0, "login_idx": 0, "missions": {}, "chest_prog": 0, "solved": 0,
		"board_theme": "candy", "owned_themes": ["candy"], "backdrop": "auto", "map_chests": [],
		"pro": false, "theme_pack": false, "last_seen": 0, "first_win": 0, "repair_asked": 0,
		"ad_coins_day": 0, "ad_coins_used": 0,
	}

func _ready() -> void:
	load_data()

func load_data() -> void:
	data = _defaults()
	if FileAccess.file_exists(PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			var defaults := _defaults()
			for k in parsed:
				if defaults.has(k) and typeof(parsed[k]) == typeof(defaults[k]) or (defaults.has(k) and parsed[k] is float and defaults[k] is int):
					data[k] = parsed[k]

func flush() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()

func reset() -> void:
	var keep := {}
	for k in ["sound", "music", "haptics", "auto_x", "patterns", "seen_howto", "pro", "theme_pack"]:
		keep[k] = data[k]
	data = _defaults()
	for k in keep:
		data[k] = keep[k]
	flush()

func geti(k: String) -> int:
	return int(data.get(k, 0))

func flag(k: String) -> bool:
	return bool(data.get(k, false))

# ------------------------------------------------------------------ dates

func _day_of(d: Dictionary) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": d["year"], "month": d["month"], "day": d["day"], "hour": 12, "minute": 0, "second": 0}) / 86400)

func day_num() -> int:
	return _day_of(Time.get_date_dict_from_system())

func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d["year"]) * 10000 + int(d["month"]) * 100 + int(d["day"])

func weekday() -> int:
	return int(Time.get_date_dict_from_system()["weekday"])

func today_label() -> String:
	var d := Time.get_date_dict_from_system()
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s %d" % [months[int(d["month"]) - 1], int(d["day"])]

func daily_number() -> int:
	return maxi(1, day_num() - _day_of(LAUNCH_DAY) + 1)

# ---------------------------------------------------------------- progress

func total_stars() -> int:
	var t := 0
	for k in data["stars"]:
		t += int(data["stars"][k])
	return t

func stars_for(level: int) -> int:
	return int(data["stars"].get(str(level), 0))

func complete_level(level: int, stars: int, secs: int) -> void:
	var k := str(level)
	var first: bool = not data["stars"].has(k)
	data["stars"][k] = maxi(stars, stars_for(level))
	var best := int(data["best"].get(k, 0))
	if best == 0 or secs < best:
		data["best"][k] = secs
	if level >= geti("unlocked"):
		data["unlocked"] = level + 1
	if first and stars == 3:
		data["hints"] = geti("hints") + 1
	flush()

func daily_done_today() -> bool:
	return geti("last_daily") == day_num()

func current_streak() -> int:
	var gap := day_num() - geti("last_daily")
	if gap <= 1 or (gap == 2 and geti("freezes") > 0):
		return geti("streak")
	return 0

## Records today's daily solve. Returns what changed so the UI can celebrate it.
func complete_daily(secs: int) -> Dictionary:
	var info := {"first": false, "froze": false, "new_freeze": false}
	var dn := day_num()
	if geti("last_daily") != dn:
		info["first"] = true
		var gap := dn - geti("last_daily")
		if gap == 1:
			data["streak"] = geti("streak") + 1
		elif gap == 2 and geti("freezes") > 0:
			data["freezes"] = geti("freezes") - 1
			data["streak"] = geti("streak") + 1
			info["froze"] = true
		else:
			data["streak"] = 1
		data["best_streak"] = maxi(geti("best_streak"), geti("streak"))
		data["last_daily"] = dn
		data["daily_time"] = secs
		data["dailies"] = geti("dailies") + 1
		data["hints"] = geti("hints") + 1
		if geti("streak") % 7 == 0 and geti("freezes") < 2:
			data["freezes"] = geti("freezes") + 1
			info["new_freeze"] = true
	elif secs < geti("daily_time"):
		data["daily_time"] = secs
	info["streak"] = geti("streak")
	flush()
	return info

func save_progress(key: String, state: Dictionary) -> void:
	var keep := {}
	for k in data["progress"]:
		if str(k).begins_with("level:") != key.begins_with("level:"):
			keep[k] = data["progress"][k]
	keep[key] = state
	data["progress"] = keep
	flush()

func clear_progress(key: String) -> void:
	if data["progress"].has(key):
		data["progress"].erase(key)
		flush()

# ------------------------------------------------------------------- dinos

func is_unlocked(d: Dictionary) -> bool:
	match d["kind"]:
		"stars": return total_stars() >= int(d["need"])
		"streak": return geti("best_streak") >= int(d["need"])
		"dailies": return geti("dailies") >= int(d["need"])
	return true

func requirement(d: Dictionary) -> String:
	match d["kind"]:
		"stars": return "Earn %d stars" % d["need"]
		"streak": return "%d-day streak" % d["need"]
		"dailies": return "Solve %d dailies" % d["need"]
	return ""

## Returns names of dinos unlocked since the last check.
func collect_new_unlocks() -> Array:
	var out: Array = []
	for d in DINOS:
		if is_unlocked(d) and not data["known"].has(d["id"]):
			data["known"].append(d["id"])
			out.append(d)
	if not out.is_empty():
		flush()
	return out

func team() -> Array:
	var ids: Array = []
	for d in DINOS:
		if is_unlocked(d):
			ids.append(d["id"])
	var skin := str(data.get("skin", "mix"))
	if skin != "mix" and ids.has(skin):
		return [skin]
	return ids

# ----------------------------------------------------------------- rewards

func add_coins(amount: int) -> void:
	data["coins"] = maxi(0, geti("coins") + amount)

func spend(amount: int) -> bool:
	if geti("coins") < amount:
		return false
	data["coins"] = geti("coins") - amount
	flush()
	return true

## Applies a reward dictionary such as {"coins": 50, "hints": 1, "shield": 1}.
func grant(reward: Dictionary) -> void:
	add_coins(int(reward.get("coins", 0)))
	data["hints"] = geti("hints") + int(reward.get("hints", 0))
	data["freezes"] = mini(2, geti("freezes") + int(reward.get("shield", 0)))
	flush()

func describe(reward: Dictionary) -> String:
	var parts: Array = []
	if int(reward.get("coins", 0)) > 0: parts.append("+%d coins" % reward["coins"])
	if int(reward.get("hints", 0)) > 0: parts.append("+%d hint" % reward["hints"])
	if int(reward.get("shield", 0)) > 0: parts.append("+1 Streak Shield")
	return ", ".join(parts)

func _xp_need(lv: int) -> int:
	return 60 + 40 * lv

## Returns [level, xp into this level, xp needed for the next level].
func level_info() -> Array:
	var lv := 1
	var xp := geti("xp")
	while xp >= _xp_need(lv):
		xp -= _xp_need(lv)
		lv += 1
	return [lv, xp, _xp_need(lv)]

func title() -> String:
	return TITLES[mini(TITLES.size() - 1, (int(level_info()[0]) - 1) / 2)]

## Adds XP; each level gained pays 50 coins and a hint. Returns levels gained.
func add_xp(amount: int) -> int:
	var before: int = level_info()[0]
	data["xp"] = geti("xp") + amount
	var gained: int = int(level_info()[0]) - before
	if gained > 0:
		grant({"coins": 50 * gained, "hints": gained})
	return gained

func login_available() -> bool:
	return geti("login_day") != day_num()

## Claims today's gift. Missing a day never resets the 7-day track.
func claim_login() -> Dictionary:
	if not login_available():
		return {}
	var reward: Dictionary = LOGIN_REWARDS[geti("login_idx") % LOGIN_REWARDS.size()].duplicate()
	if flag("pro"):   # Pro doubles the coins of every Daily Gift
		reward["coins"] = int(reward.get("coins", 0)) * 2
	data["login_day"] = day_num()
	data["login_idx"] = (geti("login_idx") + 1) % LOGIN_REWARDS.size()
	grant(reward)
	return reward

## Today's three missions, picked from the pool by date.
func missions() -> Array:
	var m: Dictionary = data["missions"]
	if int(m.get("date", 0)) != today() or not (m.get("list") is Array):
		var pool: Array = MISSION_POOL.duplicate()
		var rng = load("res://scripts/rng.gd").new(today())
		rng.shuffle(pool)
		var list: Array = []
		for i in 3:
			list.append({"id": pool[i]["id"], "goal": pool[i]["goal"], "coins": pool[i]["coins"], "prog": 0.0, "claimed": false})
		data["missions"] = {"date": today(), "list": list, "bonus": false}
	return data["missions"]["list"]

func mission_text(m: Dictionary) -> String:
	for p in MISSION_POOL:
		if p["id"] == m["id"]:
			return str(p["text"]).replace("%d", str(int(m["goal"])))
	return ""

func mission_event(id: String, amount: float, is_max: bool = false) -> void:
	for m in missions():
		if m["id"] == id and not m["claimed"]:
			m["prog"] = maxf(float(m["prog"]), amount) if is_max else float(m["prog"]) + amount

func missions_claimable() -> int:
	var c := 0
	for m in missions():
		if not m["claimed"] and float(m["prog"]) >= float(m["goal"]):
			c += 1
	return c

func missions_done() -> int:
	var c := 0
	for m in missions():
		if m["claimed"]:
			c += 1
	return c

## Claims mission `i`. Finishing all three also opens a chest ("chest" key).
func claim_mission(i: int) -> Dictionary:
	var list := missions()
	if i < 0 or i >= list.size():
		return {}
	var m: Dictionary = list[i]
	if m["claimed"] or float(m["prog"]) < float(m["goal"]):
		return {}
	m["claimed"] = true
	var out := {"coins": int(m["coins"])}
	grant(out)
	add_xp(15)
	if missions_done() == list.size() and not data["missions"]["bonus"]:
		data["missions"]["bonus"] = true
		out["chest"] = open_chest()
	flush()
	return out

func open_chest() -> Dictionary:
	var reward := {"coins": 80 + (randi() % 8) * 10, "hints": 1}
	if randi() % 5 == 0 and geti("freezes") < 2:
		reward["shield"] = 1
	grant(reward)
	return reward

## Counts a solved puzzle towards the treasure chest. Returns the chest reward when it opens.
func add_solve() -> Dictionary:
	data["solved"] = geti("solved") + 1
	data["chest_prog"] = geti("chest_prog") + 1
	if geti("chest_prog") >= chest_every():
		data["chest_prog"] = 0
		return open_chest()
	flush()
	return {}

# ------------------------------------------------------ map, events, themes

func event() -> Dictionary:
	return EVENTS[weekday() % EVENTS.size()]

func chest_every() -> int:
	return int(event()["chest"])

func world_of(level: int) -> Dictionary:
	for w in WORLDS:
		if level <= int(w["to"]):
			return w
	return WORLDS[WORLDS.size() - 1]

func backdrop_unlocked(id: String) -> bool:
	for w in WORLDS:
		if w["bg"] == id:
			return geti("unlocked") >= int(w["from"])
	return true

func backdrop_need(id: String) -> String:
	for w in WORLDS:
		if w["bg"] == id:
			return "Reach %s" % w["name"]
	return ""

func owns_theme(id: String) -> bool:
	return data["owned_themes"].has(id) or flag("theme_pack")

## Buys (if needed) and selects a board theme. Returns false when coins are short.
func pick_theme(id: String, price: int) -> bool:
	if not owns_theme(id):
		if price <= 0 or not spend(price):   # price 0 = not for sale with coins (Theme Pack only)
			return false
		data["owned_themes"].append(id)
	data["board_theme"] = id
	flush()
	return true

## Treasure stop after every 10th level on the map; each pays out once.
func map_chest_state(k: int) -> String:
	if data["map_chests"].has(str(k)):
		return "claimed"
	return "ready" if geti("unlocked") > k * 10 else "locked"

func claim_map_chest(k: int) -> Dictionary:
	if map_chest_state(k) != "ready":
		return {}
	data["map_chests"].append(str(k))
	return open_chest()

# ---------------------------------------------------------------- retention

## Call once per home visit. Pays a gift when the player returns after 2+ days away.
func comeback() -> Dictionary:
	var dn := day_num()
	var last := geti("last_seen")
	data["last_seen"] = dn
	var reward := {}
	if last > 0 and dn - last >= 2 and geti("solved") > 0:
		reward = {"coins": mini(300, 50 * (dn - last)), "hints": 1}
		grant(reward)
	elif last != dn:
		flush()
	return reward

## True the first time it is called on a day; used for the first-win bonus.
func take_first_win() -> bool:
	if geti("first_win") == day_num():
		return false
	data["first_win"] = day_num()
	return true

## Streak (3+ days) that ended within the last few days and can still be bought back.
func lost_streak() -> int:
	var gap := day_num() - geti("last_daily")
	if geti("streak") < 3 or gap < 2 or gap > 4 or current_streak() > 0:
		return 0
	return geti("streak")

func repair_offer_due() -> bool:
	return lost_streak() > 0 and geti("repair_asked") != day_num()

func mark_repair_asked() -> void:
	data["repair_asked"] = day_num()
	flush()

## Puts the streak back as if yesterday's Daily had been solved.
func repair_streak() -> void:
	if lost_streak() > 0:
		data["last_daily"] = day_num() - 1
		flush()

func ad_coins_left() -> int:
	return AD_COINS_PER_DAY - (geti("ad_coins_used") if geti("ad_coins_day") == day_num() else 0)

func claim_ad_coins() -> Dictionary:
	if ad_coins_left() <= 0:
		return {}
	data["ad_coins_used"] = AD_COINS_PER_DAY - ad_coins_left() + 1
	data["ad_coins_day"] = day_num()
	var reward := {"coins": AD_COINS}
	grant(reward)
	return reward
