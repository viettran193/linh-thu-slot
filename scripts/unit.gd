extends RefCounted

const Data = preload("res://scripts/game_data.gd")
var id: int
var kind: String
var slot: int
var copies := 0
var stars := 1
var blessings := 0
var atk_factor := 1.0
var hp_factor := 1.0
var max_hp := 0.0
var hp := 0.0
var atk := 0.0
var cooldown := Data.ATTACK_INTERVAL

func _init(unit_id: int, symbol: String, bonus: Dictionary, formation_slot: int = 0) -> void:
	id = unit_id
	kind = symbol
	slot = formation_slot
	grant_copy(bonus)

func grant_copy(bonus: Dictionary) -> void:
	copies += 1
	stars = 3 if copies >= 6 else (2 if copies >= 3 else 1)
	blessings = maxi(0, copies - 6)
	# Strongest earned factor per axis wins. Repeated lines never compound.
	atk_factor = maxf(atk_factor, bonus.atk)
	hp_factor = maxf(hp_factor, bonus.hp)
	var growth: float = Data.TIER_FACTORS[stars - 1] * (1.0 + 0.15 * blessings)
	max_hp = Data.BEASTS[kind].hp * growth * hp_factor
	atk = Data.BEASTS[kind].atk * growth * atk_factor
	hp = max_hp

func position() -> Vector2:
	return Data.FORMATION[slot]

func distance_to_enemy() -> float:
	return position().distance_squared_to(Data.ENEMY_POSITION)

func restore() -> void:
	hp = max_hp
	cooldown = Data.ATTACK_INTERVAL

func heal(amount: float) -> float:
	if hp <= 0.0:
		return 0.0
	var actual := clampf(amount, 0.0, max_hp - hp)
	hp += actual
	return actual

func damage(amount: float) -> float:
	var actual := clampf(amount, 0.0, hp)
	hp -= actual
	return actual

func advance(delta: float) -> bool:
	if hp <= 0.0:
		return false
	cooldown -= delta
	if cooldown > 0.0:
		return false
	cooldown += Data.ATTACK_INTERVAL
	return true
