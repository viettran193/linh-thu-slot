extends RefCounted

const Data = preload("res://scripts/game_data.gd")
var title: String
var max_hp: float
var hp: float
var atk: float
var affix: String
var shield := 0.0
var boss: bool
var cooldown := Data.ATTACK_INTERVAL
var attack_count := 0
var charging := false
var burn_ticks := 0
var burn_clock := Data.ATTACK_INTERVAL
var burn_damage := Data.PHOENIX_BURN

func _init(wave: int) -> void:
	var entry: Dictionary = Data.WAVES[wave - 1]
	title = entry.name
	max_hp = entry.hp
	hp = max_hp
	atk = entry.atk
	affix = entry.affix
	boss = wave in [7, 14, 21]
	if affix == "armor":
		shield = max_hp * Data.ARMOR_RATE

func damage(amount: float) -> float:
	var absorbed := minf(shield, amount)
	shield -= absorbed
	var actual := clampf(amount - absorbed, 0.0, hp)
	hp -= actual
	return actual

func ignite(amount: float) -> void:
	# A weaker source cannot replace or extend an active stronger burn.
	if burn_ticks > 0 and amount < burn_damage:
		return
	burn_damage = amount
	burn_ticks = Data.BURN_TICKS
