extends RefCounted

const NAMES = ["Thanh Long", "Huyền Vũ", "Chu Tước", "Kỳ Lân", "Linh Châu"]
const ICONS = ["🐉", "🐢", "🔥", "🦄", "🔮"]
const WILD = 4
const PATHS = [
	[0, 1, 2], [3, 4, 5], [6, 7, 8],
	[0, 4, 8], [2, 4, 6],
	[0, 3, 6], [1, 4, 7], [2, 5, 8],
]

const _NO_REPAIR = -1
const _TWO_CELL_BASE = 24 # Three editable cells across each of eight paths.


static func draw_grid(wild: float, rng: RandomNumberGenerator) -> PackedInt32Array:
	var regular := 1.0 - clampf(wild, 0.0, 1.0)
	var quarter := regular * (0.25 / 0.98)
	var second := 2.0 * quarter
	var third := 3.0 * quarter
	var grid := PackedInt32Array()
	grid.resize(9)
	for index in grid.size():
		var roll := rng.randf()
		if roll < quarter:
			grid[index] = 0
		elif roll < second:
			grid[index] = 1
		elif roll < third:
			grid[index] = 2
		elif roll < regular or regular == 1.0:
			grid[index] = 3
		else:
			grid[index] = WILD
	return grid


static func evaluate(grid: PackedInt32Array) -> Array[Vector2i]:
	var wins: Array[Vector2i] = []
	_collect_wins(grid, wins)
	return wins


static func resolve(grid: PackedInt32Array, streak: int, enabled: bool, rng: RandomNumberGenerator) -> Dictionary:
	var wins := evaluate(grid)
	var repaired := 0
	var resolved_grid := grid
	if enabled and wins.is_empty():
		var plan := _repair_plan(grid, streak, rng)
		if plan != _NO_REPAIR:
			resolved_grid = grid.duplicate()
			repaired = _apply_repair(resolved_grid, plan)
			_collect_wins(resolved_grid, wins)
	return {"grid": resolved_grid, "wins": wins, "repaired": repaired, "pity": repaired > 0 and streak >= 8}


static func repair_chance(streak: int) -> float:
	if streak >= 8:
		return 1.0
	match streak:
		4: return 0.15
		5: return 0.30
		6: return 0.50
		7: return 0.75
		_: return 0.0


static func tier(count: int) -> String:
	if count >= 5:
		return "Đại Thắng"
	match count:
		3: return "Bùng Nổ"
		4: return "Cuồng Nộ"
		_: return ""


static func payout(count: int) -> int:
	return count * (150 if count >= 5 else 30)


static func compare_batch(count: int, wild: float, rng: RandomNumberGenerator, score: Dictionary) -> void:
	var off: int = score["off"]
	var on: int = score["on"]
	var streak: int = score["streak"]
	for spin in count:
		var grid := draw_grid(wild, rng)
		if _has_win(grid):
			off += 1
			on += 1
			streak = 0
		elif _repair_plan(grid, streak, rng) != _NO_REPAIR:
			on += 1
			streak = 0
		else:
			streak += 1
	score["off"] = off
	score["on"] = on
	score["streak"] = streak


static func _winning_symbol(grid: PackedInt32Array, path: Array) -> int:
	var a := grid[path[0]]
	var b := grid[path[1]]
	var c := grid[path[2]]
	var symbol := a if a != WILD else (b if b != WILD else c)
	if (a == symbol or a == WILD) and (b == symbol or b == WILD) and (c == symbol or c == WILD):
		return symbol
	return -1


static func _collect_wins(grid: PackedInt32Array, wins: Array[Vector2i]) -> void:
	for index in PATHS.size():
		var symbol := _winning_symbol(grid, PATHS[index])
		if symbol >= 0:
			wins.append(Vector2i(index, symbol))


static func _has_win(grid: PackedInt32Array) -> bool:
	for path in PATHS:
		if _winning_symbol(grid, path) >= 0:
			return true
	return false


static func _compatible(a: int, b: int) -> bool:
	return a == b or a == WILD or b == WILD


# Plans below _TWO_CELL_BASE identify the cell to change within a path.
# Plans at or above it instead identify the cell to copy to the other two.
static func _repair_plan(grid: PackedInt32Array, streak: int, rng: RandomNumberGenerator) -> int:
	var chance := repair_chance(streak)
	if chance == 0.0:
		return _NO_REPAIR

	var options := 0
	var count := 0
	for index in PATHS.size():
		var path: Array = PATHS[index]
		var a := grid[path[0]]
		var b := grid[path[1]]
		var c := grid[path[2]]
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
		if chance == 1.0:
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


static func _apply_repair(grid: PackedInt32Array, plan: int) -> int:
	var two_cells := plan >= _TWO_CELL_BASE
	var location := plan % _TWO_CELL_BASE
	@warning_ignore("integer_division")
	var path: Array = PATHS[location / 3]
	var offset := location % 3
	if two_cells:
		var kept_symbol := grid[path[offset]]
		grid[path[(offset + 1) % 3]] = kept_symbol
		grid[path[(offset + 2) % 3]] = kept_symbol
		return 2
	var symbol := grid[path[(offset + 1) % 3]]
	if symbol == WILD:
		symbol = grid[path[(offset + 2) % 3]]
	grid[path[offset]] = symbol
	return 1
