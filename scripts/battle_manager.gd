extends RefCounted

signal form_created(form_id: String)

const Data = preload("res://scripts/game_data.gd")
const Slots = preload("res://scripts/slot_machine.gd")
const Unit = preload("res://scripts/unit.gd")
const Enemy = preload("res://scripts/enemy.gd")
enum Phase { PREP, SPINNING, HIGHLIGHT, BATTLE, TRANSITION, VICTORY, DEFEAT, RELIC_REWARD }

var rng := RandomNumberGenerator.new()
var phase := Phase.PREP
var remaining := 0.0
var wave := 1
var player_hp := Data.PLAYER_HP:
	set(value):
		player_hp = clampf(value, 0.0, Data.PLAYER_HP)
# Roster, not a list of living targets: dead members keep their slots/progression.
var units: Array[Unit] = []
var bench: Array[Unit] = []
var experience := 0
var level := 1
var enemy: Enemy
var grid: Array[String] = []
var wins: Array[Dictionary] = []
var events: Array[Dictionary] = []
var gold := Data.START_GOLD
var wild_level := 0
var last_spin_wild_level := 0
var emergency_used := false
var lost_hp_this_wave := false
var spins := 0
var next_id := 1
var streak := 0
var luck_debt := 0.0
var no_win_waves := 0
var wave_had_win := false
var last_repaired := 0
var spin_pool: Array = []
var blessing_spin := false
var last_pity := false
var relics: Array[String] = []
var relic_copy_wave := 0
var fusion_unlocked := false

func _init() -> void:
	restart()

func restart(seed_value: int = -1) -> void:
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	wave = 1
	player_hp = Data.PLAYER_HP
	gold = Data.START_GOLD
	wild_level = 0
	last_spin_wild_level = 0
	lost_hp_this_wave = false
	spin_pool.clear()
	blessing_spin = false
	units.clear()
	bench.clear()
	experience = 0
	level = 1
	events.clear()
	spins = 0
	next_id = 1
	streak = 0
	luck_debt = 0.0
	no_win_waves = 0
	wave_had_win = false
	last_repaired = 0
	last_pity = false
	relics.clear()
	relic_copy_wave = 0
	fusion_unlocked = false
	_begin_prep()
	grid = ["dragon", "turtle", "phoenix", "qilin", "dragon", "qilin", "phoenix", "qilin", "turtle"]

func _begin_prep() -> void:
	phase = Phase.PREP
	remaining = 0.0
	emergency_used = false
	wins.clear()
	wave_had_win = false
	last_repaired = 0
	last_pity = false
	enemy = Enemy.new(wave)
	for unit in units:
		unit.restore()

func can_spin() -> bool:
	return phase == Phase.PREP and (emergency_available() or (gold >= Data.SPIN_COST and player_hp > wild_hp_cost()))

func emergency_available() -> bool:
	return bench.is_empty() and units.is_empty() and gold < Data.SPIN_COST and not emergency_used

func wild_hp_cost() -> float:
	return Data.PLAYER_HP * Data.WILD_HP[wild_level]

func select_wild_level(level: int) -> bool:
	if phase != Phase.PREP or level < 0 or level > Data.MAX_WILD_LEVEL:
		return false
	wild_level = level
	return true

func can_deploy() -> bool:
	return phase == Phase.PREP and (not units.is_empty() or (bench.is_empty() and gold < Data.SPIN_COST and emergency_used))

func board_capacity() -> int:
	return 5 if level >= 5 else (4 if level >= 3 else 3)

func slot_open(slot: int) -> bool:
	return slot >= 0 and slot < Data.BOARD_SIZE and level >= Data.SLOT_LEVEL[slot]

func eligible_lineages() -> Array:
	var pool := Data.BEAST_KEYS.duplicate()
	for unit in roster():
		if unit.stars == 3:
			pool.erase(unit.kind)
	return pool

func interest() -> int:
	return mini(Data.INTEREST_CAP, floori(float(gold) / Data.INTEREST_STEP))

func request_spin() -> bool:
	if not can_spin():
		return false
	if emergency_available():
		emergency_used = true
		last_spin_wild_level = 0
	else:
		gold -= Data.SPIN_COST
		last_spin_wild_level = wild_level
		_spend_hp(wild_hp_cost())
	phase = Phase.SPINNING
	remaining = Data.SPIN_SECONDS
	spin_pool = eligible_lineages()
	blessing_spin = spin_pool.is_empty()
	if blessing_spin:
		spin_pool = Data.BEAST_KEYS.duplicate()
	var raw := Slots.draw_grid(rng, Data.WILD_ODDS[last_spin_wild_level])
	# Conditional resampling preserves the relative weights of surviving beasts.
	for i in raw.size():
		if raw[i] != Slots.WILD and raw[i] not in spin_pool:
			var total := 0.0
			for kind in spin_pool:
				total += Data.SYMBOL_WEIGHTS[kind]
			var roll := rng.randf() * total
			for kind in spin_pool:
				raw[i] = kind
				roll -= Data.SYMBOL_WEIGHTS[kind]
				if roll <= 0:
					break
	var luck_enabled := wave >= 2
	var force_win := wave >= Data.PITY_MIN_WAVE and no_win_waves >= Data.PITY_NO_WIN_WAVES and not wave_had_win
	var result := Slots.resolve(raw, streak if luck_enabled else 0, luck_enabled, rng, force_win)
	grid = result.grid
	last_repaired = result.repaired
	last_pity = result.pity
	wins.clear()
	gain_exp(Data.SPIN_EXP)
	spins += 1
	return true

func request_deploy() -> bool:
	if not can_deploy():
		return false
	phase = Phase.BATTLE
	if Data.LINH_DAN in relics:
		for unit in units:
			unit.shield = maxf(unit.shield, minf(unit.max_hp * Data.SHIELD_RATE, Data.SHIELD_CAP))
	events.append({"type": "battle"})
	# An empty, exhausted deployment is a normal loss, not a softlock.
	if units.is_empty():
		_lose_wave()
	return true

func available_relics() -> Array[String]:
	var options: Array[String] = []
	if phase == Phase.RELIC_REWARD and relics.size() < Data.MAX_RELICS:
		for id in Data.RELICS:
			if id not in relics:
				options.append(id)
	return options

func choose_relic(id: String) -> bool:
	if id not in available_relics():
		return false
	relics.append(id)
	phase = Phase.TRANSITION
	remaining = Data.TRANSITION_SECONDS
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
				var bonus_copy := not wins.is_empty() and Data.TRAN_DO in relics and relic_copy_wave != wave
				if bonus_copy:
					relic_copy_wave = wave
				var awards := int(bonus_copy)
				for line in wins:
					awards += int(Slots.formation(line.line).count)
				# Even a one-symbol pool cannot turn repeated spins and sales into infinite Gold.
				var resale_limit := maxi(1, floori(float(Data.SPIN_COST - 1) / maxi(1, awards)))
				for index in wins.size():
					var win := wins[index]
					if blessing_spin:
						var kind: String = spin_pool[rng.randi_range(0, spin_pool.size()-1)] if win.kind == Slots.WILD else win.kind
						for unit in roster():
							if unit.kind == kind and unit.stars == 3:
								unit.blessings += 1
								unit.set_rank(3, 1, Slots.formation(win.line))
								gold += Data.BLESSING_GOLD
								events.append({"type": "blessed", "kind": kind})
								break
					else:
						summon(win.kind, win.line, int(bonus_copy and index == 0), resale_limit)
				events.append({"type": "prepared", "bonus_copy": bonus_copy})
		Phase.TRANSITION:
			remaining -= delta
			if remaining <= 0.0:
				wave += 1
				lost_hp_this_wave = false
				_begin_prep()
				events.append({"type": "wave"})
		Phase.BATTLE:
			_combat(delta)

func summon(kind: String, line: int, extra_copies: int = 0, resale_limit: int = Data.FUSION_SELL) -> void:
	if phase != Phase.PREP or line < 0 or line >= Slots.PATHS.size():
		return
	var resolved_kind := kind
	if resolved_kind == Slots.WILD:
		if wild_level == 0:
			return
		var pool := spin_pool if not spin_pool.is_empty() else eligible_lineages()
		if pool.is_empty():
			return
		resolved_kind = pool[rng.randi_range(0, pool.size() - 1)]
	if not Data.BEASTS.has(resolved_kind):
		return
	var bonus := Slots.formation(line)
	for copy in int(bonus.count) + extra_copies:
		var slot := Data.BOARD_SIZE
		while slot < Data.BOARD_SIZE + Data.BENCH_SIZE and unit_at(slot) != null:
			slot += 1
		if slot == Data.BOARD_SIZE + Data.BENCH_SIZE:
			slot = free_board_slot(resolved_kind)
		if slot < 0:
			var refund := mini(Data.OVERFLOW_GOLD, resale_limit)
			gold += refund
			events.append({"type": "overflow", "gold": refund})
			continue
		var unit := Unit.new(next_id, resolved_kind, bonus, slot)
		unit.resale_cap = resale_limit
		next_id += 1
		_place(unit, slot)
		var roll := rng.randf() * 100.0 if level > 1 else 100.0
		var three: int = Data.THREE_STAR_ODDS[level - 1]
		if roll < three and resolved_kind in eligible_lineages():
			events.append({"type": "rolled_three", "id": unit.id})
			unit.set_rank(3, 1, bonus)
			fusion_unlocked = true
			form_created.emit(Data.PURE_FORM_IDS[resolved_kind])
			events.append({"type":"evolution", "id":unit.id, "kind":unit.kind, "slot":slot, "stars":3})
		elif roll < three + Data.TWO_STAR_ODDS[level - 1]:
			unit.set_rank(2, 1, bonus)
			events.append({"type": "rolled_two", "id": unit.id})
		events.append({"type": "grant", "id": unit.id})
		if resolved_kind == "qilin":
			_heal_allies()

func roster() -> Array[Unit]:
	return units + bench

func unit_at(slot: int) -> Unit:
	for unit in (units if slot < Data.BOARD_SIZE else bench):
		if unit.slot == slot:
			return unit
	return null

func _place(unit: Unit, slot: int) -> void:
	unit.slot = slot
	if slot < Data.BOARD_SIZE:
		units.append(unit)
	else:
		bench.append(unit)

func _remove(unit: Unit) -> void:
	if unit.slot < Data.BOARD_SIZE:
		units.erase(unit)
	else:
		bench.erase(unit)

func drop_action(source: int, target: int) -> String:
	if phase != Phase.PREP or source == target or target < 0 or target >= Data.BOARD_SIZE + Data.BENCH_SIZE:
		return ""
	if target < Data.BOARD_SIZE and not slot_open(target):
		return ""
	var a := unit_at(source)
	if a == null:
		return ""
	var b := unit_at(target)
	if b == null:
		return "move"
	if a.kind == b.kind and a.stars == b.stars and Data.BEASTS.has(a.kind):
		return "merge"
	if a.stars == 3 and b.stars == 3 and fusion_result([a.id, b.id]) != "":
		return "fuse"
	return "swap"

func drop(source: int, target: int) -> bool:
	var action := drop_action(source, target)
	if action.is_empty():
		return false
	var a := unit_at(source)
	var b := unit_at(target)
	if action == "fuse":
		return fuse([a.id, b.id])
	if action == "merge":
		var contributed := sell_value(a)
		if a.copies + b.copies > Data.COPIES_PER_TIER and b.stars < 3:
			contributed = floori(contributed * 0.5)
			a.resale_cap = sell_value(a) - contributed
		b.resale_cap = sell_value(b) + contributed
		if b.stars == 3:
			b.blessings += a.blessings + 1
			b.set_rank(3, 1, {"atk": a.atk_factor, "hp": a.hp_factor})
			_remove(a)
			return true
		var total := a.copies + b.copies
		var bonus := {"hp": a.hp_factor, "atk": a.atk_factor}
		if total >= Data.COPIES_PER_TIER:
			b.set_rank(b.stars + 1, 1, bonus)
			if b.stars == 3:
				fusion_unlocked = true
				form_created.emit(Data.PURE_FORM_IDS[b.kind])
			events.append({"type": "evolution", "id": b.id, "kind": b.kind, "slot": target, "stars": b.stars})
			if total > Data.COPIES_PER_TIER:
				a.set_rank(a.stars, total - Data.COPIES_PER_TIER, bonus)
				return true
		else:
			b.set_rank(b.stars, total, bonus)
		_remove(a)
		return true
	_remove(a)
	if b != null:
		_remove(b)
		_place(b, source)
	_place(a, target)
	return true

func sell_value(unit: Unit) -> int:
	return mini(unit.resale_cap, Data.FUSION_SELL if Data.FORMS.has(unit.kind) else Data.SELL_GOLD[unit.stars - 1])

func sell(slot: int) -> bool:
	var unit := unit_at(slot)
	if phase != Phase.PREP or unit == null:
		return false
	gold += sell_value(unit)
	_remove(unit)
	return true

func gain_exp(amount: int) -> void:
	experience = mini(experience + amount, Data.LEVEL_EXP.back())
	var old_level := level
	while level < Data.LEVEL_EXP.size() and experience >= Data.LEVEL_EXP[level]:
		level += 1
	if level != old_level:
		events.append({"type": "level_up", "level": level})
	for slot in Data.BOARD_SIZE:
		if old_level < Data.SLOT_LEVEL[slot] and slot_open(slot):
			events.append({"type":"slot_unlock", "slot":slot})

func can_buy_exp() -> bool:
	return phase == Phase.PREP and level < Data.LEVEL_EXP.size() and gold >= Data.EXP_COST

func buy_exp() -> bool:
	if not can_buy_exp():
		return false
	gold -= Data.EXP_COST
	gain_exp(Data.BUY_EXP)
	return true

func free_board_slot(kind: String) -> int:
	if units.size() >= Data.TARGET_RANK_BY_SLOT.size():
		return -1
	var preferred := [3, 4, 0, 1, 2]
	if kind in ["turtle", "giao_long_vuong", "huyen_hoa_quy", "bat_tu_quy", Data.ANCIENT]:
		preferred = [1, 0, 2, 3, 4]
	elif kind in ["dragon", "thanh_long"]:
		preferred = [0, 2, 1, 3, 4]
	for slot in preferred:
		if not slot_open(slot):
			continue
		var occupied := false
		for unit in units:
			if unit.slot == slot:
				occupied = true
				break
		if not occupied:
			return slot
	return -1

func fusion_result(ids: Array[int]) -> String:
	if phase != Phase.PREP or not fusion_unlocked or (ids.size() != 2 and ids.size() != 4):
		return ""
	var mask := 0
	var found := 0
	for unit in roster():
		if unit.id not in ids:
			continue
		if unit.stars != 3:
			return ""
		var elements := Data.element_mask(unit.kind)
		if (mask & elements) != 0:
			return ""
		mask |= elements
		found += 1
	if found != ids.size():
		return ""
	var result := Data.fusion_name(mask)
	# A pair yields two elements, or all four when both ingredients are hybrids.
	return result if ids.size() == 2 or result == Data.ANCIENT else ""

func fuse(ids: Array[int]) -> bool:
	var result := fusion_result(ids)
	if result.is_empty():
		return false
	var recipe: Dictionary = Data.FORMS[result]
	var hp: float = recipe.hp
	var atk: float = recipe.atk
	var target := -1
	var resale := 0
	for ingredient in roster():
		if ingredient.id in ids:
			if ingredient.id == ids.back():
				target = ingredient.slot
			resale += sell_value(ingredient)
			hp += ingredient.max_hp * Data.FUSION_HP_INHERIT
			atk += ingredient.atk * Data.FUSION_ATK_INHERIT
			_remove(ingredient)
	var unit := Unit.new(next_id, result, {"hp": hp, "atk": atk}, target)
	unit.resale_cap = resale
	next_id += 1
	_place(unit, target)
	form_created.emit(result)
	events.append({"type": "fusion", "kind": result, "id": unit.id})
	return true

func _heal_allies(amount: float = Data.QILIN_HEAL, shield: float = 0.0) -> void:
	for ally in units:
		if ally.hp <= 0.0:
			continue
		ally.shield = maxf(ally.shield, shield)
		var actual := ally.heal(amount)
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
			_attack(unit)
			if _finish_wave():
				return
	enemy.cooldown -= delta
	if enemy.cooldown <= 0.0:
		_enemy_action()
		if _finish_wave():
			return
		if not units.any(func(unit: Unit) -> bool: return unit.hp > 0.0):
			_lose_wave()

func _enemy_action() -> void:
	if enemy.charging:
		enemy.charging = false
		enemy.cooldown += Data.ATTACK_INTERVAL
		events.append({"type": "boss_roar"})
		for unit in units:
			if unit.hp > 0.0:
				_enemy_hit(unit, enemy.atk * Data.BOSS_ROAR_FACTOR)
		return
	enemy.attack_count += 1
	if enemy.affix in ["roar", "cleave"] and enemy.attack_count % Data.BOSS_ROAR_EVERY == 0:
		enemy.charging = true
		enemy.cooldown += Data.BOSS_ROAR_CHARGE
		events.append({"type": "boss_charge"})
		return
	var enraged := enemy.hp < enemy.max_hp * Data.ENRAGE_THRESHOLD and enemy.affix in ["roar", "frenzy"]
	enemy.cooldown += Data.ATTACK_INTERVAL * (Data.FAST_INTERVAL if enemy.affix == "quick" or enraged else 1.0)
	if enemy.affix == "ward" and enemy.attack_count % Data.WARD_PERIOD == 0:
		enemy.shield = enemy.max_hp * Data.WARD_RATE
		if enemy.boss:
			events.append({"type": "boss_ward"})
	var target: Unit = null
	for unit in units:
		if unit.hp > 0.0 and (target == null or Data.TARGET_RANK_BY_SLOT[unit.slot] < Data.TARGET_RANK_BY_SLOT[target.slot]):
			target = unit
	if target != null:
		if enemy.boss and enemy.affix == "burst" and enemy.attack_count % Data.BURST_PERIOD == 0:
			events.append({"type": "boss_burst"})
		events.append({"type": "enemy_attack"})
		_enemy_hit(target, enemy.atk * (Data.BURST_FACTOR if enemy.affix == "burst" and enemy.attack_count % Data.BURST_PERIOD == 0 else 1.0) * (Data.ENRAGE_FACTOR if enraged else 1.0))

func _enemy_hit(unit: Unit, damage: float) -> void:
	var amount := unit.damage(damage)
	events.append({"type": "hit", "id": unit.id, "amount": amount})
	if unit.hp <= 0.0:
		events.append({"type": "unit_ko", "id": unit.id})
	_react_to_hit(unit, amount)

func _attack(unit: Unit) -> void:
	var damage := unit.atk * (Data.JADE_FACTOR if Data.NGOC_CONG in relics else 1.0)
	match unit.kind:
		"hoa_long_phung": damage *= Data.FIRE_DRAGON_HIT
		"thanh_long": damage *= 1.0 + Data.HOLY_DRAGON_GROWTH * unit.attack_stacks
	var dealt := _hit_enemy(damage, unit.id, unit.kind in ["phoenix", "hoa_long_phung", "niet_ban_phung"])
	match unit.kind:
		"phoenix": _ignite(unit.atk * Data.PHOENIX_BURN / Data.BEASTS.phoenix.atk)
		"hoa_long_phung": _ignite(unit.atk * Data.FIRE_DRAGON_BURN)
		"qilin": _heal_allies()
		"bat_tu_quy": _heal_allies(Data.IMMORTAL_HEAL, maxf(Data.IMMORTAL_SHIELD_MIN, unit.atk * Data.IMMORTAL_SHIELD_ATK))
		Data.ANCIENT: _heal_allies(Data.ANCIENT_HEAL)
		"thanh_long":
			var healed := unit.heal(dealt * Data.HOLY_DRAGON_DRAIN)
			unit.attack_stacks += 1
			if healed > 0.0:
				events.append({"type": "heal", "id": unit.id, "amount": healed})

func _react_to_hit(unit: Unit, amount: float) -> void:
	if unit.kind == "huyen_hoa_quy" and amount > 0.0:
		_hit_enemy(amount * Data.FIRE_TURTLE_REFLECT, -1, false)
		_ignite(unit.atk * Data.FIRE_TURTLE_BURN)
	elif unit.kind == "niet_ban_phung" and unit.hp == 0.0 and not unit.reborn:
		unit.reborn = true
		unit.hp = unit.max_hp * Data.REBIRTH_HP
		events.append({"type": "revive", "id": unit.id, "amount": unit.hp})
		_hit_enemy(unit.atk * Data.REBIRTH_BLAST, -1, false)

func _ignite(amount: float) -> void:
	enemy.ignite(amount * Data.BURN_MULT if Data.AN_HOA in relics else amount)

func _spend_hp(amount: float) -> void:
	var loss := minf(player_hp, amount)
	if loss > 0.0:
		player_hp -= loss
		lost_hp_this_wave = true
		events.append({"type": "player_hit", "amount": loss})

func _lose_wave() -> void:
	if phase != Phase.BATTLE:
		return
	if not wave_had_win:
		no_win_waves += 1
	_spend_hp(Data.WIPE_COST)
	enemy = Enemy.new(wave)
	for unit in units:
		unit.restore()
	if player_hp <= 0.0:
		phase = Phase.DEFEAT
		events.append({"type": "defeat"})
	else:
		_begin_prep()
		events.append({"type": "retry"})

func _hit_enemy(amount: float, source: int, ranged: bool) -> float:
	var actual := enemy.damage(amount)
	events.append({"type": "enemy_hit", "amount": actual, "source": source, "ranged": ranged})
	return actual

func _finish_wave() -> bool:
	if enemy.hp > 0.0:
		return false
	var clean_bonus := 0 if lost_hp_this_wave else Data.CLEAN_WAVE_GOLD
	var reward: int = Data.WAVE_GOLD[wave - 1] + clean_bonus + interest()
	var previous_hp := player_hp
	if wave in [7, 14]:
		player_hp += Data.PLAYER_HP * Data.BOSS_HEAL
	if Data.CAM_LO in relics:
		player_hp += Data.PLAYER_HP * Data.CAM_LO_HEAL
	if player_hp > previous_hp:
		events.append({"type":"player_heal", "amount":player_hp-previous_hp})
	gain_exp(Data.CLEAR_EXP)
	gold += reward
	if not wave_had_win:
		no_win_waves += 1
	for unit in units:
		unit.restore()
	enemy.burn_ticks = 0
	enemy.burn_clock = Data.ATTACK_INTERVAL
	enemy.cooldown = Data.ATTACK_INTERVAL
	enemy.charging = false
	if wave == Data.WAVES.size():
		phase = Phase.VICTORY
		remaining = 0.0
		events.append({"type": "victory", "gold": reward, "bonus": clean_bonus})
	elif wave in Data.RELIC_REWARD_WAVES and relics.size() < Data.MAX_RELICS:
		phase = Phase.RELIC_REWARD
		remaining = 0.0
		events.append({"type": "relic_reward", "gold": reward, "bonus": clean_bonus})
	else:
		phase = Phase.TRANSITION
		remaining = Data.TRANSITION_SECONDS
		events.append({"type": "clear", "gold": reward, "bonus": clean_bonus})
	return true

func take_events() -> Array[Dictionary]:
	var result := events
	events = []
	return result
