extends SceneTree
## Builds data/levels.json:  godot --headless --path . --script tools/gen_levels.gd
## Every level is unique-solution, solvable by deduction and ordered by difficulty.
const Puzzle = preload("res://scripts/puzzle.gd")
const TIERS := [[5, 30], [6, 25], [7, 25], [8, 40], [9, 30]]

func _init() -> void:
	var out: Array = []
	for tier in TIERS:
		var size: int = tier[0]
		var want: int = tier[1]
		var pool: Array = []
		var seen := {}
		var s := 0
		while pool.size() < want * 3:
			s += 1
			var p = Puzzle.generate(size, 50000 + size * 1000 + s)
			if p == null or not p.logic_ok or p.count_solutions(2) != 1:
				continue
			var smallest := 99
			var counts := {}
			for g in p.regions: counts[g] = counts.get(g, 0) + 1
			for g in counts: smallest = mini(smallest, counts[g])
			var key := str(p.regions)
			if seen.has(key):
				continue
			seen[key] = true
			pool.append(p)
		pool.sort_custom(func(a, b): return a.score < b.score)
		var lo := 0.0
		for i in want:
			var idx := int(round(float(i) * (pool.size() - 1) / float(want - 1)))
			out.append(pool[idx].to_dict())
		print("size %d: %d levels, score %d..%d" % [size, want, int(pool[0].score), int(pool[pool.size() - 1].score)])
	var f := FileAccess.open("res://data/levels.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	var p9 = Puzzle.from_dict(out[out.size() - 1])
	for r in p9.n:
		var line := ""
		for c in p9.n:
			line += str(p9.regions[r * p9.n + c]) + ("*" if p9.solution[r] == c else " ")
		print(line)
	print("wrote %d levels" % out.size())
	quit(0)
