extends RefCounted

const Data = preload("res://scripts/game_data.gd")
const WILD := Data.WILD_SYMBOL
const PATHS := [
	[0, 1, 2], [3, 4, 5], [6, 7, 8],
	[0, 4, 8], [2, 4, 6],
	[0, 3, 6], [1, 4, 7], [2, 5, 8],
]
const LINE_NAMES := ["THIÊN", "NHÂN", "ĐỊA", "CHÉO ↘", "CHÉO ↙", "CỘT 1", "CỘT 2", "CỘT 3"]
const FORMATIONS := [
	"THIÊN · +50% công",
	"NHÂN · 2 bản sao",
	"ĐỊA · +50% máu",
	"BÁT QUÁI · +30% công / máu",
	"BÁT QUÁI · +30% công / máu",
	"CỘT 1 · Không buff",
	"CỘT 2 · Không buff",
	"CỘT 3 · Không buff",
]

const _NO_REPAIR := -1
const _TWO_CELL_BASE := 24 # Three editable cells across each of eight paths.

static func draw_grid(rng: RandomNumberGenerator, wild: float = Data.WILD_RATE) -> Array[String]:
	var regular := 1.0 - clampf(wild, 0.0, 1.0)
	var scale := regular / (1.0 - Data.WILD_RATE)
	var dragon: float = scale * Data.SYMBOL_WEIGHTS.dragon
	var turtle: float = dragon + scale * Data.SYMBOL_WEIGHTS.turtle
	var phoenix: float = turtle + scale * Data.SYMBOL_WEIGHTS.phoenix
	var grid: Array[String] = []
	grid.resize(9)
	for cell in 9:
		var roll := rng.randf()
		if roll < dragon:
			grid[cell] = "dragon"
		elif roll < turtle:
			grid[cell] = "turtle"
		elif roll < phoenix:
			grid[cell] = "phoenix"
		elif roll < regular or regular == 1.0:
			grid[cell] = "qilin"
		else:
			grid[cell] = WILD
	return grid

static func resolve_line(symbols: Array) -> String:
	if symbols.size() != 3:
		return ""
	var beast := ""
	for symbol in symbols:
		if symbol == WILD:
			continue
		if not Data.BEASTS.has(symbol) or (beast != "" and beast != symbol):
			return ""
		beast = symbol
	return WILD if beast == "" else beast

static func evaluate(grid: Array) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	if grid.size() != 9:
		return wins
	for line in PATHS.size():
		var path: Array = PATHS[line]
		var beast := resolve_line([grid[path[0]], grid[path[1]], grid[path[2]]])
		if beast != "":
			wins.append({"line": line, "kind": beast})
	return wins

static func resolve(grid: Array, streak: int, enabled: bool, rng: RandomNumberGenerator, force_win: bool = false) -> Dictionary:
	var resolved_grid: Array[String] = []
	for cell in grid:
		resolved_grid.append(str(cell))
	var wins := evaluate(resolved_grid)
	var repaired := 0
	if wins.is_empty() and (force_win or enabled):
		var chance := 1.0 if force_win else repair_chance(streak)
		var plan := _repair_plan(resolved_grid, chance, rng)
		if plan != _NO_REPAIR:
			repaired = _apply_repair(resolved_grid, plan)
			wins = evaluate(resolved_grid)
	return {
		"grid": resolved_grid,
		"wins": wins,
		"repaired": repaired,
		"pity": repaired > 0 and (force_win or streak >= Data.REPAIR_ODDS.size() - 1),
	}

static func repair_chance(streak: int) -> float:
	return Data.REPAIR_ODDS[clampi(streak, 0, Data.REPAIR_ODDS.size() - 1)]

static func formation(line: int) -> Dictionary:
	var is_diagonal := line == 3 or line == 4
	return {
		"count": Data.NHAN_COUNT if line == 1 else 1,
		"atk": Data.FORMATION_MAIN if line == 0 else (Data.FORMATION_DIAGONAL if is_diagonal else 1.0),
		"hp": Data.FORMATION_MAIN if line == 2 else (Data.FORMATION_DIAGONAL if is_diagonal else 1.0),
	}

static func compare_batch(count: int, wild: float, rng: RandomNumberGenerator, score: Dictionary) -> void:
	var off: int = score["off"]
	var on: int = score["on"]
	var streak: int = score["streak"]
	for spin in count:
		var grid := draw_grid(rng, wild)
		if not evaluate(grid).is_empty():
			off += 1
			on += 1
			streak = 0
		elif _repair_plan(grid, repair_chance(streak), rng) != _NO_REPAIR:
			on += 1
			streak = 0
		else:
			streak += 1
	score["off"] = off
	score["on"] = on
	score["streak"] = streak

static func _compatible(a: String, b: String) -> bool:
	return a == b or a == WILD or b == WILD

# Plans below _TWO_CELL_BASE identify the cell to change within a path.
# Plans at or above it instead identify the cell to copy to the other two.
static func _repair_plan(grid: Array[String], chance: float, rng: RandomNumberGenerator) -> int:
	if grid.size() != 9 or chance <= 0.0:
		return _NO_REPAIR

	var options := 0
	var count := 0
	for index in PATHS.size():
		var path: Array = PATHS[index]
		var a: String = grid[path[0]]
		var b: String = grid[path[1]]
		var c: String = grid[path[2]]
		var base := 3 * index
		if _compatible(b, c):
			options |= 1 << base
			count += 1
		if _compatible(a, c):
			options |= 1 << (base + 1)
			count += 1
		if _compatible(a, b):
			options |= 1 << (base + 2)
			count += 1
	if count == 0:
		if chance >= 1.0:
			return rng.randi_range(_TWO_CELL_BASE, 2 * _TWO_CELL_BASE - 1)
		return _NO_REPAIR
	if chance < 1.0 and rng.randf() >= chance:
		return _NO_REPAIR

	var choice := rng.randi_range(0, count - 1)
	for plan in _TWO_CELL_BASE:
		if (options & (1 << plan)) != 0:
			if choice == 0:
				return plan
			choice -= 1
	return _NO_REPAIR

static func _apply_repair(grid: Array[String], plan: int) -> int:
	var two_cells := plan >= _TWO_CELL_BASE
	var location := plan % _TWO_CELL_BASE
	@warning_ignore("integer_division")
	var path: Array = PATHS[location / 3]
	var offset := location % 3
	if two_cells:
		var kept_symbol: String = grid[path[offset]]
		grid[path[(offset + 1) % 3]] = kept_symbol
		grid[path[(offset + 2) % 3]] = kept_symbol
		return 2
	var symbol: String = grid[path[(offset + 1) % 3]]
	if symbol == WILD:
		symbol = grid[path[(offset + 2) % 3]]
	grid[path[offset]] = symbol
	return 1
