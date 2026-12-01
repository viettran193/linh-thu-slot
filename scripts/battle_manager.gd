extends RefCounted

const Data = preload("res://scripts/game_data.gd")
const Slots = preload("res://scripts/slot_machine.gd")
const Unit = preload("res://scripts/unit.gd")
const Enemy = preload("res://scripts/enemy.gd")
enum Phase { PREP, SPINNING, HIGHLIGHT, BATTLE, TRANSITION, VICTORY, DEFEAT }

var rng := RandomNumberGenerator.new()
var phase := Phase.PREP
var remaining := 0.0
var wave := 1
var player_hp := Data.PLAYER_HP:
	set(value):
		player_hp = clampf(value, 0.0, Data.PLAYER_HP)
# Roster, not a list of living targets: dead members keep their slots/progression.
var units: Array[Unit] = []
var enemy: Enemy
var grid: Array[String] = []
var wins: Array[Dictionary] = []
var events: Array[Dictionary] = []
var spins_left := Data.SPINS_PER_PREP
var spins := 0
var next_id := 1
var streak := 0
var luck_debt := 0.0
var no_win_waves := 0
var wave_had_win := false
var last_repaired := 0
var last_pity := false

func _init() -> void:
	restart()

func restart(seed_value: int = -1) -> void:
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	wave = 1
	player_hp = Data.PLAYER_HP
	units.clear()
	events.clear()
	spins = 0
	next_id = 1
	streak = 0
	luck_debt = 0.0
	no_win_waves = 0
	wave_had_win = false
	last_repaired = 0
	last_pity = false
	_begin_prep()
	grid = ["dragon", "turtle", "phoenix", "qilin", "orb", "dragon", "phoenix", "qilin", "turtle"]

func _begin_prep() -> void:
	phase = Phase.PREP
	remaining = 0.0
	spins_left = Data.SPINS_PER_PREP
	wins.clear()
	wave_had_win = false
	last_repaired = 0
	last_pity = false
	enemy = Enemy.new(wave)
	for unit in units:
		unit.restore()

func can_spin() -> bool:
	return phase == Phase.PREP and spins_left > 0

func can_deploy() -> bool:
	return phase == Phase.PREP and (not units.is_empty() or spins_left == 0)

func request_spin() -> bool:
	if not can_spin():
		return false
	phase = Phase.SPINNING
	remaining = Data.SPIN_SECONDS
	var raw := Slots.draw_grid(rng)
	var luck_enabled := wave >= 2
	var force_win := wave >= Data.PITY_MIN_WAVE and no_win_waves >= Data.PITY_NO_WIN_WAVES and not wave_had_win
	var result := Slots.resolve(raw, streak if luck_enabled else 0, luck_enabled, rng, force_win)
	grid = result.grid
	last_repaired = result.repaired
	last_pity = result.pity
	wins.clear()
	spins_left -= 1
	spins += 1
	return true

func request_deploy() -> bool:
	if not can_deploy():
		return false
	phase = Phase.BATTLE
	events.append({"type": "battle"})
	# An empty, exhausted deployment is a normal loss, not a softlock.
	if units.is_empty():
		_lose_wave()
	return true

func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	match phase:
		Phase.SPINNING:
			remaining -= delta
			if remaining <= 0.0:
				wins = Slots.evaluate(grid)
				if wins.is_empty():
					if wave >= 2:
						streak += 1
					luck_debt = clampf(luck_debt + Data.LUCK_DEBT_LOSS, -Data.LUCK_DEBT_LIMIT, Data.LUCK_DEBT_LIMIT)
				else:
					streak = 0
					luck_debt = clampf(luck_debt - Data.LUCK_DEBT_WIN, -Data.LUCK_DEBT_LIMIT, Data.LUCK_DEBT_LIMIT)
					wave_had_win = true
					no_win_waves = 0
				phase = Phase.HIGHLIGHT
				remaining = Data.HIGHLIGHT_SECONDS
				events.append({"type": "result"})
		Phase.HIGHLIGHT:
			remaining -= delta
			if remaining <= 0.0:
				phase = Phase.PREP
				for win in wins:
					summon(win.kind, win.line)
				events.append({"type": "prepared"})
		Phase.TRANSITION:
			remaining -= delta
			if remaining <= 0.0:
				wave += 1
				_begin_prep()
				events.append({"type": "wave"})
		Phase.BATTLE:
			_combat(delta)

func summon(kind: String, line: int) -> void:
	if phase != Phase.PREP or line < 0 or line >= Slots.PATHS.size():
		return
	var resolved_kind := kind
	if resolved_kind == Slots.WILD:
		resolved_kind = Data.BEAST_KEYS[rng.randi_range(0, Data.BEAST_KEYS.size() - 1)]
	if not Data.BEASTS.has(resolved_kind):
		return
	var bonus := Slots.formation(line)
	for copy in int(bonus.count):
		var unit: Unit = null
		for ally in units:
			if ally.kind == resolved_kind:
				unit = ally
				break
		var old_stars := 0
		if unit == null:
			var slot := _free_slot(resolved_kind)
			if slot < 0:
				events.append({"type": "capacity", "kind": resolved_kind})
				continue
			unit = Unit.new(next_id, resolved_kind, bonus, slot)
			next_id += 1
			units.append(unit)
		else:
			old_stars = unit.stars
			unit.grant_copy(bonus)
		events.append({"type": "grant", "id": unit.id, "evolved": old_stars > 0 and old_stars < unit.stars})
		if resolved_kind == "qilin":
			_heal_allies()

func _free_slot(kind: String) -> int:
	if units.size() >= Data.FORMATION.size():
		return -1
	var preferred := [1, 0, 2, 3, 4] if kind == "turtle" else ([0, 2, 1, 3, 4] if kind == "dragon" else [3, 4, 0, 1, 2])
	for slot in preferred:
		var occupied := false
		for unit in units:
			if unit.slot == slot:
				occupied = true
				break
		if not occupied:
			return slot
	return -1

func _heal_allies() -> void:
	for ally in units:
		var actual := ally.heal(15.0)
		if actual > 0.0:
			events.append({"type": "heal", "id": ally.id, "amount": actual})

func _combat(delta: float) -> void:
	var living := false
	for unit in units:
		living = living or unit.hp > 0.0
	if not living:
		_lose_wave()
		return
	if enemy.burn_ticks > 0:
		enemy.burn_clock -= delta
		if enemy.burn_clock <= 0.0:
			enemy.burn_clock += Data.ATTACK_INTERVAL
			enemy.burn_ticks -= 1
			_hit_enemy(enemy.burn_damage, -1, false)
			if _finish_wave():
				return
	for unit in units:
		if unit.advance(delta):
			_hit_enemy(unit.atk, unit.id, unit.kind == "phoenix")
			if unit.kind == "phoenix":
				enemy.ignite(unit.atk * 4.0 / Data.BEASTS.phoenix.atk)
			if unit.kind == "qilin":
				_heal_allies()
			if _finish_wave():
				return
	enemy.cooldown -= delta
	if enemy.cooldown <= 0.0:
		enemy.cooldown += Data.ATTACK_INTERVAL
		var nearest: Unit = null
		for unit in units:
			if unit.hp > 0.0 and (nearest == null or unit.distance_to_enemy() < nearest.distance_to_enemy() or (unit.distance_to_enemy() == nearest.distance_to_enemy() and unit.slot < nearest.slot)):
				nearest = unit
		if nearest != null:
			var amount := nearest.damage(enemy.atk)
			events.append({"type": "hit", "id": nearest.id, "amount": amount})
		living = false
		for unit in units:
			living = living or unit.hp > 0.0
		if not living:
			_lose_wave()

func _lose_wave() -> void:
	if phase != Phase.BATTLE:
		return
	if not wave_had_win:
		no_win_waves += 1
	var loss := minf(player_hp, Data.WIPE_COST)
	player_hp -= loss
	events.append({"type": "player_hit", "amount": loss})
	enemy = Enemy.new(wave)
	for unit in units:
		unit.restore()
	if player_hp <= 0.0:
		phase = Phase.DEFEAT
		events.append({"type": "defeat"})
	else:
		_begin_prep()
		events.append({"type": "retry"})

func _hit_enemy(amount: float, source: int, ranged: bool) -> void:
	var actual := enemy.damage(amount)
	events.append({"type": "enemy_hit", "amount": actual, "source": source, "ranged": ranged})

func _finish_wave() -> bool:
	if enemy.hp > 0.0:
		return false
	if not wave_had_win:
		no_win_waves += 1
	for unit in units:
		unit.restore()
	enemy.burn_ticks = 0
	enemy.burn_clock = Data.ATTACK_INTERVAL
	enemy.cooldown = Data.ATTACK_INTERVAL
	phase = Phase.VICTORY if wave == Data.WAVES.size() else Phase.TRANSITION
	remaining = 0.0 if phase == Phase.VICTORY else Data.TRANSITION_SECONDS
	events.append({"type": "victory" if phase == Phase.VICTORY else "clear"})
	return true

func take_events() -> Array[Dictionary]:
	var result := events
	events = []
	return result
