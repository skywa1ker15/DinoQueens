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

var data: Dictionary = {}

func _defaults() -> Dictionary:
	return {
		"version": 1, "unlocked": 1, "stars": {}, "best": {}, "hints": 3,
		"sound": true, "music": true, "haptics": true, "auto_x": true, "patterns": false,
		"skin": "mix", "streak": 0, "best_streak": 0, "last_daily": 0, "daily_time": 0,
		"dailies": 0, "freezes": 0, "rate_asked": false, "seen_howto": false,
		"progress": {}, "known": ["trex"], "daily_cache": {},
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
	for k in ["sound", "music", "haptics", "auto_x", "patterns", "seen_howto"]:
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
