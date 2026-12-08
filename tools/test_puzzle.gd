extends SceneTree
## Headless unit tests:  godot --headless --path . --script tools/test_puzzle.gd
const Puzzle = preload("res://scripts/puzzle.gd")
const Rng = preload("res://scripts/rng.gd")
var fails := 0
var checks := 0

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", msg)

func valid_solution(p) -> bool:
	var cols := {}
	var regs := {}
	for r in p.n:
		var c: int = p.solution[r]
		if cols.has(c): return false
		cols[c] = true
		var g: int = p.regions[r * p.n + c]
		if regs.has(g): return false
		regs[g] = true
		if r > 0 and absi(c - p.solution[r - 1]) <= 1: return false
	return true

func regions_connected(p) -> bool:
	for g in p.n:
		var cells := []
		for i in p.n * p.n:
			if p.regions[i] == g: cells.append(i)
		if cells.is_empty(): return false
		var seen := {cells[0]: true}
		var st := [cells[0]]
		while not st.is_empty():
			var cur: int = st.pop_back()
			for nb in p._nbrs4(cur):
				if p.regions[nb] == g and not seen.has(nb):
					seen[nb] = true
					st.append(nb)
		if seen.size() != cells.size(): return false
	return true

func _init() -> void:
	# rng determinism + known FNV-1a vector
	ok(Rng.hash_str("a") == 0xE40C292C, "fnv1a('a')")
	var a := Rng.new(42)
	var b := Rng.new(42)
	var same := true
	for i in 100:
		if a.next() != b.next(): same = false
	ok(same, "rng deterministic")
	var worst := {}
	var logic := {}
	var total := {}
	for size in [5, 6, 7, 8, 9]:
		worst[size] = 0
		logic[size] = 0
		total[size] = 0
		var count := 40 if size < 9 else 25
		for s in count:
			var t0 := Time.get_ticks_usec()
			var p = Puzzle.generate(size, 1000 + s)
			var ms := (Time.get_ticks_usec() - t0) / 1000
			worst[size] = maxi(worst[size], ms)
			total[size] += ms
			ok(p != null, "generated %d/%d" % [size, s])
			if p == null: continue
			ok(p.count_solutions(3) == 1, "unique %d/%d" % [size, s])
			ok(valid_solution(p), "solution valid %d/%d" % [size, s])
			ok(regions_connected(p), "regions connected %d/%d" % [size, s])
			if p.logic_ok: logic[size] += 1
			var q = Puzzle.generate(size, 1000 + s)
			ok(q.regions == p.regions and q.solution == p.solution and q.colors == p.colors, "deterministic %d/%d" % [size, s])
			var d = Puzzle.from_dict(p.to_dict())
			ok(d != null and d.regions == p.regions and d.solution == p.solution, "roundtrip %d/%d" % [size, s])
		print("size %d: logic-solvable %d/%d, gen avg %d ms, worst %d ms" % [size, logic[size], count, total[size] / count, worst[size]])
	# a deliberately ambiguous board must be detected as non-unique
	var amb = Puzzle.new()
	amb.n = 5
	amb.solution = PackedInt32Array([0, 2, 4, 1, 3])
	for i in 25: amb.regions.append(i / 5)
	ok(amb.count_solutions(3) > 1, "ambiguous board detected")
	ok(Puzzle.from_dict({"n": 5, "r": "012", "s": "02413", "c": "01234"}) == null, "bad data rejected")
	# daily puzzles for a month
	for day in 31:
		var p = Puzzle.daily(20261201 + day, day % 7)
		ok(p != null and p.count_solutions(3) == 1, "daily unique %d" % day)
	print("%d checks, %d failures" % [checks, fails])
	quit(1 if fails > 0 else 0)
