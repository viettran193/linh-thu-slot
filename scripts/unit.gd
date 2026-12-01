extends RefCounted

const Data = preload("res://scripts/game_data.gd")
var id: int
var kind: String
var slot: int
var copies := 0
var stars := 1
var blessings := 0
var resale_cap := Data.FUSION_SELL
var atk_factor := 1.0
var hp_factor := 1.0
var max_hp := 0.0
var hp := 0.0
var atk := 0.0
var cooldown := Data.ATTACK_INTERVAL
var shield := 0.0
var attack_stacks := 0
var reborn := false

func _init(unit_id: int, symbol: String, bonus: Dictionary, formation_slot: int = 0) -> void:
	id = unit_id
	kind = symbol
	slot = formation_slot
	if Data.BEASTS.has(kind):
		set_rank(1, 1, bonus)
	else:
		stars = 3
		max_hp = bonus.hp
		atk = bonus.atk
		restore()

func set_rank(tier: int, progress: int, bonus: Dictionary) -> void:
	stars = tier
	copies = progress
	# Strongest earned factor per axis wins. Repeated lines never compound.
	atk_factor = maxf(atk_factor, bonus.atk)
	hp_factor = maxf(hp_factor, bonus.hp)
	var growth: float = Data.TIER_FACTORS[stars - 1] * (1.0 + blessings * Data.BLESSING_GROWTH)
	max_hp = Data.BEASTS[kind].hp * growth * hp_factor
	atk = Data.BEASTS[kind].atk * growth * atk_factor
	hp = max_hp

func restore() -> void:
	hp = max_hp
	cooldown = Data.ATTACK_INTERVAL
	shield = 0.0
	attack_stacks = 0
	reborn = false

func heal(amount: float) -> float:
	if hp <= 0.0:
		return 0.0
	var actual := clampf(amount, 0.0, max_hp - hp)
	hp += actual
	return actual

func damage(amount: float) -> float:
	var blocked := minf(shield, amount)
	shield -= blocked
	amount -= blocked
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
