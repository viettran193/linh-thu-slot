extends RefCounted

const Battle = preload("res://scripts/battle_manager.gd")
const Unit = preload("res://scripts/unit.gd")
const Slots = preload("res://scripts/slot_machine.gd")

# Place a neutral, isolated combat fixture; roll/drag integration is tested separately.
static func field(game: Battle, kind: String, line: int, tier := 1) -> Unit:
	var slot := game.free_board_slot(kind)
	var unit := Unit.new(game.next_id, kind, Slots.formation(line), slot)
	game.next_id += 1
	unit.set_rank(tier, 1, Slots.formation(line))
	game.units.append(unit)
	return unit
