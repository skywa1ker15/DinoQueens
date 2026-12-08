extends RefCounted
## DinoQueens puzzle: an N x N board split into N colour regions with exactly one
## dino per row, column and region, and no two dinos touching (even diagonally).
##
## Pipeline: random valid placement -> grow regions around it -> repair until the
## solver proves the solution is unique -> rate difficulty with a human-style
## deduction solver (no guessing needed when `logic_ok` is true).

const Rng = preload("res://scripts/rng.gd")

var n: int = 0
var regions: PackedInt32Array = PackedInt32Array()   # region id per cell (row-major)
var solution: PackedInt32Array = PackedInt32Array()  # column of the dino in each row
var colors: PackedInt32Array = PackedInt32Array()    # palette index per region
var score: float = 0.0
var logic_ok: bool = false

var _found: Array = []
var _limit: int = 2
var _cur: PackedInt32Array = PackedInt32Array()
var _used: PackedByteArray = PackedByteArray()

# deduction-solver scratch state
var _c: PackedByteArray = PackedByteArray()
var _rc: PackedInt32Array = PackedInt32Array()
var _cc: PackedInt32Array = PackedInt32Array()
var _gc: PackedInt32Array = PackedInt32Array()
var _rd: PackedByteArray = PackedByteArray()
var _cd: PackedByteArray = PackedByteArray()
var _gd: PackedByteArray = PackedByteArray()
var _cells_of: Array = []
var _placed: int = 0
var _stamp: PackedInt32Array = PackedInt32Array()

# ---------------------------------------------------------------- generation

## Builds a puzzle deterministically from (n, seed).
static func generate(size: int, seed_value: int, require_logic: bool = true, max_attempts: int = 40):
	var script: GDScript = load("res://scripts/puzzle.gd")
	var fallback = null
	var attempt := 0
	while true:
		var rng := Rng.new(seed_value * 7919 + attempt * 104729 + size)
		attempt += 1
		var p = script.new()
		p.n = size
		if not p._gen_solution(rng):
			continue
		p._grow(rng)
		if not p._make_unique(rng):
			continue
		p._pick_colors(rng)
		p.evaluate()
		if p.logic_ok or not require_logic:
			return p
		if fallback == null:
			fallback = p
		if attempt >= max_attempts:
			return fallback
	return fallback

## Daily puzzle for a date such as 20261205. Board size ramps through the week.
static func daily(date_int: int, weekday: int):
	var sizes := [9, 7, 7, 8, 8, 8, 9]  # Sunday .. Saturday
	return generate(sizes[weekday % 7], Rng.hash_str(str(date_int)))

func _gen_solution(rng) -> bool:
	solution = PackedInt32Array()
	solution.resize(n)
	_used = PackedByteArray()
	_used.resize(n)
	return _place_row(0, rng)

func _place_row(r: int, rng) -> bool:
	if r == n:
		return true
	var cols := range(n)
	rng.shuffle(cols)
	for c in cols:
		if _used[c] == 1:
			continue
		if r > 0 and absi(c - solution[r - 1]) <= 1:
			continue
		_used[c] = 1
		solution[r] = c
		if _place_row(r + 1, rng):
			return true
		_used[c] = 0
	return false

func _nbrs4(cell: int) -> Array:
	var out: Array = []
	var r := cell / n
	var c := cell % n
	if r > 0: out.append(cell - n)
	if r < n - 1: out.append(cell + n)
	if c > 0: out.append(cell - 1)
	if c < n - 1: out.append(cell + 1)
	return out

func _grow(rng) -> void:
	regions = PackedInt32Array()
	regions.resize(n * n)
	regions.fill(-1)
	var fronts: Array = []
	var weights: Array = []
	for r in n:
		var cell := r * n + solution[r]
		regions[cell] = r
		fronts.append(_nbrs4(cell))
		weights.append(1 + rng.below(6))
	var left := n * n - n
	while left > 0:
		var total := 0
		for g in n:
			if not fronts[g].is_empty():
				total += weights[g]
		if total == 0:
			break
		var pick: int = rng.below(total)
		var g := 0
		for k in n:
			if fronts[k].is_empty():
				continue
			pick -= weights[k]
			if pick < 0:
				g = k
				break
		var f: Array = fronts[g]
		var idx: int = rng.below(f.size())
		var cell: int = f[idx]
		f[idx] = f[f.size() - 1]
		f.pop_back()
		if regions[cell] != -1:
			continue
		regions[cell] = g
		left -= 1
		for nb in _nbrs4(cell):
			if regions[nb] == -1:
				f.append(nb)

func _connected_without(g: int, removed: int) -> bool:
	var size := 0
	for i in n * n:
		if regions[i] == g:
			size += 1
	var start := g * n + solution[g]
	var seen := {start: true}
	var stack: Array = [start]
	while not stack.is_empty():
		var cur: int = stack.pop_back()
		for nb in _nbrs4(cur):
			if nb != removed and regions[nb] == g and not seen.has(nb):
				seen[nb] = true
				stack.append(nb)
	return seen.size() == size - 1

## Repairs the regions until the intended solution is the only one. Each step
## takes a cell used by an alternative solution and hands it to a neighbouring
## region, which invalidates that alternative while keeping the intended one.
func _make_unique(rng) -> bool:
	for it in 150:
		if count_solutions(2) == 1:
			return true
		var alt: PackedInt32Array = _found[0]
		if alt == solution:
			alt = _found[1]
		var rows := range(n)
		rng.shuffle(rows)
		var changed := false
		for r in rows:
			if alt[r] == solution[r]:
				continue
			var cell: int = r * n + alt[r]
			var g := regions[cell]
			var opts: Array = []
			for nb in _nbrs4(cell):
				var g2 := regions[nb]
				if g2 != g and not opts.has(g2):
					opts.append(g2)
			if opts.is_empty() or not _connected_without(g, cell):
				continue
			regions[cell] = opts[rng.below(opts.size())]
			changed = true
			break
		if not changed:
			return false
	return false

func _pick_colors(rng) -> void:
	var pal := range(9)
	rng.shuffle(pal)
	colors = PackedInt32Array()
	for g in n:
		colors.append(pal[g])

# ------------------------------------------------------------ exact solver

## Counts solutions up to `limit` (backtracking over rows with bitmasks).
func count_solutions(limit: int) -> int:
	_found.clear()
	_limit = limit
	_cur = PackedInt32Array()
	_cur.resize(n)
	_search(0, 0, 0, -9)
	return _found.size()

func _search(r: int, colmask: int, regmask: int, prev: int) -> void:
	if r == n:
		_found.append(_cur.duplicate())
		return
	var base := r * n
	for c in n:
		if colmask & (1 << c) != 0:
			continue
		if c - prev <= 1 and prev - c <= 1:
			continue
		var g := regions[base + c]
		if regmask & (1 << g) != 0:
			continue
		_cur[r] = c
		_search(r + 1, colmask | (1 << c), regmask | (1 << g), c)
		if _found.size() >= _limit:
			return

# -------------------------------------------------------- deduction solver

func _elim(i: int) -> void:
	if _c[i] == 1:
		_c[i] = 0
		_rc[i / n] -= 1
		_cc[i % n] -= 1
		_gc[regions[i]] -= 1

func _place(i: int) -> void:
	var r := i / n
	var c := i % n
	var g := regions[i]
	for k in n:
		if r * n + k != i: _elim(r * n + k)
		if k * n + c != i: _elim(k * n + c)
	for j in _cells_of[g]:
		if j != i: _elim(j)
	for dr in [-1, 1]:
		for dc in [-1, 1]:
			var rr: int = r + dr
			var c2: int = c + dc
			if rr >= 0 and rr < n and c2 >= 0 and c2 < n:
				_elim(rr * n + c2)
	_rd[r] = 1
	_cd[c] = 1
	_gd[g] = 1
	_placed += 1

func _first_in_row(r: int) -> int:
	for k in n:
		if _c[r * n + k] == 1: return r * n + k
	return -1

func _first_in_col(c: int) -> int:
	for k in n:
		if _c[k * n + c] == 1: return k * n + c
	return -1

func _first_in_region(g: int) -> int:
	for j in _cells_of[g]:
		if _c[j] == 1: return j
	return -1

# T1: a row / column / region with a single spot left.
func _t1() -> bool:
	for k in n:
		if _rd[k] == 0 and _rc[k] == 1:
			_place(_first_in_row(k)); return true
		if _cd[k] == 0 and _cc[k] == 1:
			_place(_first_in_col(k)); return true
		if _gd[k] == 0 and _gc[k] == 1:
			_place(_first_in_region(k)); return true
	return false

# T2: a region confined to one line clears the rest of that line, and a line
# confined to one region clears the rest of that region.
func _t2() -> bool:
	for g in n:
		if _gd[g] == 1:
			continue
		var row := -1
		var col := -1
		for j in _cells_of[g]:
			if _c[j] == 0:
				continue
			var r: int = j / n
			var c: int = j % n
			if row == -1: row = r
			elif row != r: row = -2
			if col == -1: col = c
			elif col != c: col = -2
		var hit := false
		if row >= 0:
			for k in n:
				var j2 := row * n + k
				if _c[j2] == 1 and regions[j2] != g:
					_elim(j2); hit = true
		if col >= 0:
			for k in n:
				var j3 := k * n + col
				if _c[j3] == 1 and regions[j3] != g:
					_elim(j3); hit = true
		if hit:
			return true
	for line in n:
		for horiz in [true, false]:
			if (horiz and _rd[line] == 1) or (not horiz and _cd[line] == 1):
				continue
			var reg := -1
			for k in n:
				var j: int = (line * n + k) if horiz else (k * n + line)
				if _c[j] == 0:
					continue
				if reg == -1: reg = regions[j]
				elif reg != regions[j]: reg = -2
			if reg < 0:
				continue
			var hit2 := false
			for j4 in _cells_of[reg]:
				var on_line: bool = (j4 / n == line) if horiz else (j4 % n == line)
				if _c[j4] == 1 and not on_line:
					_elim(j4); hit2 = true
			if hit2:
				return true
	return false

# T3: a spot is impossible if a dino there would leave some other row, column or
# region with nowhere to go.
func _t3() -> bool:
	var nn := n * n
	for i in nn:
		if _c[i] == 0:
			continue
		var r := i / n
		var c := i % n
		var g := regions[i]
		if _rd[r] == 1:
			continue
		var trc := _rc.duplicate()
		var tcc := _cc.duplicate()
		var tgc := _gc.duplicate()
		var mark := i + 1
		var affected: Array = []
		for k in n:
			affected.append(r * n + k)
			affected.append(k * n + c)
		for j in _cells_of[g]:
			affected.append(j)
		for dr in [-1, 1]:
			for dc in [-1, 1]:
				var rr: int = r + dr
				var c2: int = c + dc
				if rr >= 0 and rr < n and c2 >= 0 and c2 < n:
					affected.append(rr * n + c2)
		for j in affected:
			if j == i or _c[j] == 0 or _stamp[j] == mark:
				continue
			_stamp[j] = mark
			trc[j / n] -= 1
			tcc[j % n] -= 1
			tgc[regions[j]] -= 1
		var dead := false
		for k in n:
			if (k != r and _rd[k] == 0 and trc[k] == 0) or (k != c and _cd[k] == 0 and tcc[k] == 0) or (k != g and _gd[k] == 0 and tgc[k] == 0):
				dead = true
				break
		if dead:
			_elim(i)
			return true
	return false

## Rates the puzzle. `logic_ok` means it is solvable by deduction alone.
func evaluate() -> void:
	var nn := n * n
	_c = PackedByteArray(); _c.resize(nn); _c.fill(1)
	_rc = PackedInt32Array(); _rc.resize(n); _rc.fill(n)
	_cc = PackedInt32Array(); _cc.resize(n); _cc.fill(n)
	_gc = PackedInt32Array(); _gc.resize(n); _gc.fill(0)
	_rd = PackedByteArray(); _rd.resize(n)
	_cd = PackedByteArray(); _cd.resize(n)
	_gd = PackedByteArray(); _gd.resize(n)
	_stamp = PackedInt32Array(); _stamp.resize(nn)
	_cells_of = []
	for g in n:
		_cells_of.append([])
	for i in nn:
		_gc[regions[i]] += 1
		_cells_of[regions[i]].append(i)
	_placed = 0
	score = 0.0
	var guard := 0
	while _placed < n and guard < 4000:
		guard += 1
		if _t1():
			score += 1.0
		elif _t2():
			score += 3.0
		elif _t3():
			score += 7.0
		else:
			break
	logic_ok = _placed == n
	if logic_ok:
		for r in n:
			if _c[r * n + solution[r]] == 0:
				logic_ok = false

# ------------------------------------------------------------ serialisation

func to_dict() -> Dictionary:
	var rs := ""
	for v in regions: rs += str(v)
	var ss := ""
	for v in solution: ss += str(v)
	var cs := ""
	for v in colors: cs += str(v)
	return {"n": n, "r": rs, "s": ss, "c": cs, "d": int(score)}

static func from_dict(d: Dictionary):
	var p = load("res://scripts/puzzle.gd").new()
	p.n = int(d["n"])
	var rs: String = d["r"]
	var ss: String = d["s"]
	var cs: String = d["c"]
	if rs.length() != p.n * p.n or ss.length() != p.n or cs.length() != p.n:
		return null
	for i in rs.length(): p.regions.append(rs.unicode_at(i) - 48)
	for i in ss.length(): p.solution.append(ss.unicode_at(i) - 48)
	for i in cs.length(): p.colors.append(cs.unicode_at(i) - 48)
	p.score = float(d.get("d", 0))
	return p
