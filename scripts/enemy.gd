extends RefCounted

const Data = preload("res://scripts/game_data.gd")
var title: String
var max_hp: float
var hp: float
var atk: float
var boss: bool
var cooldown := Data.ATTACK_INTERVAL
var burn_ticks := 0
var burn_clock := Data.ATTACK_INTERVAL
var burn_damage := 4.0

func _init(wave: int) -> void:
	var entry: Dictionary = Data.WAVES[wave - 1]
	title = entry.name
	max_hp = entry.hp
	hp = max_hp
	atk = entry.atk
	boss = wave == 4

func damage(amount: float) -> float:
	var actual := clampf(amount, 0.0, hp)
	hp -= actual
	return actual

func ignite(amount: float) -> void:
	# Refresh rather than stack; retain the latest source's tier-scaled burn.
	burn_damage = amount
	burn_ticks = 3
