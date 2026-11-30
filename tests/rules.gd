extends SceneTree

const Slot = preload("res://slot_machine.gd")
const Combat = preload("res://combat.gd")
const Relics = preload("res://relics.gd")
var failures := 0


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for path_id in Slot.PATHS.size():
		var grid := PackedInt32Array([0, 1, 2, 3, 0, 1, 2, 3, 0])
		for i in Slot.PATHS[path_id]:
			grid[i] = Slot.WILD
		_check(Vector2i(path_id, Slot.WILD) in Slot.evaluate(grid), "All-wild line %d" % path_id)
		grid[Slot.PATHS[path_id][1]] = 2
		_check(Vector2i(path_id, 2) in Slot.evaluate(grid), "Substitution on line %d" % path_id)
	var raw := PackedInt32Array([0, 1, 2, 2, 3, 0, 1, 0, 1])
	_check(Slot.resolve(raw, 3, true, rng).wins.is_empty(), "Hidden luck starts after four losses")
	var repaired := Slot.resolve(raw, 8, true, rng)
	_check(repaired.pity and repaired.repaired == 1 and not repaired.wins.is_empty(), "Guaranteed ninth spin")
	_check(Slot.resolve(raw, 8, false, rng).wins.is_empty(), "Disabled pity leaves the grid losing")
	_check(Slot.payout(4) == 120 and Slot.payout(5) == 750 and Slot.payout(8) == 1200, "Tier payout")

	for wild in [0.0, 0.02]:
		var score := {"off": 0, "on": 0, "streak": 0}
		for _batch in range(10):
			Slot.compare_batch(10000, wild, rng, score)
		print("100000 grids; wild=%.2f: off=%.3f%% on=%.3f%%" % [wild, score.off / 1000.0, score.on / 1000.0])
		var expected: Vector2i = Vector2i(45000, 47000) if wild > 0.0 else Vector2i(39000, 43000)
		_check(score.off >= expected.x and score.off <= expected.y, "Baseline distribution")
		_check(score.on > score.off, "Hidden luck improves the paired sample")

	var battle := Combat.new()
	_check(battle.enemy_hp == 100 and battle.enemy_name == "Tiểu Yêu", "Initial encounter")
	battle.summon(0, 3, rng)
	battle.summon(1, 4, rng)
	battle.summon(2, 3, rng)
	var dragon_hp: int = battle.allies[0].hp
	var tank_hp: int = battle.allies[1].hp
	var turn := battle.step()
	_check(turn.outcome == "ongoing" and battle.enemy_hp == 55 and battle.burn > 0, "Tier damage and delayed burn")
	_check(battle.allies[0].hp == dragon_hp and battle.allies[1].hp < tank_hp, "Tank receives the counterattack")
	battle.summon(3, 5, rng)
	battle.enemy_hp = 1000
	battle.enemy_damage = 1
	battle.step()
	_check(battle.allies[1].hp > tank_hp - 8, "Kỳ Lân restores health")
	battle.wave = 2
	battle.start_wave()
	_check(battle.enemy_hp == 150 and battle.enemy_name == "Hồ Ly", "Second wave")
	_check(battle.allies.size() == 4 and battle.allies[0].hp == dragon_hp
		and battle.allies[1].hp == tank_hp - 1 and battle.burn == 0, "Survivors and current HP carry into the next wave")
	battle.allies.clear()
	battle.summon(0, 1, rng)
	battle.enemy_damage = 1000
	_check(battle.step().outcome == "defeat" and battle.allies.is_empty(), "Defeat when last ally falls")
	battle.wave = 5
	battle.start_wave()
	_check(battle.enemy_name == "Niên Thú" and battle.enemy_hp == 1518, "Fifth-wave boss HP")
	battle.enemy_hp = 1
	battle.summon(Slot.WILD, 5, rng)
	_check(battle.allies[0].kind < Slot.WILD and battle.step().outcome == "victory", "Wild summon and victory")
	_check_boss(rng)
	_check_relics(rng)
	_check_skills(rng)
	_check_roster(rng)
	_check_promotions(rng)
	if failures == 0:
		print("Slot and combat checks passed.")
	quit(1 if failures else 0)


func _check_boss(rng: RandomNumberGenerator) -> void:
	var battle := Combat.new()
	battle.wave = 5
	battle.start_wave()
	_check(battle.advance_boss(4.99).is_empty(), "Boss cannot roar before five seconds")
	battle.summon(Combat.HUYEN_VU, 1, rng)
	battle.summon(Combat.CHU_TUOC, 1, rng)
	battle.allies[1].hp = 20
	var roar := battle.advance_boss(0.012)
	_check(roar.get("roared", false) and is_equal_approx(battle.allies[0].hp, 64.8)
		and is_equal_approx(battle.allies[1].hp, 16.6), "Roar uses each unit's max HP and bypasses tank")
	battle.enemy_hp = battle.enemy_max_hp / 2 + 8
	battle.step()
	_check(not battle.enraged and battle.enemy_hp == battle.enemy_max_hp / 2, "50% is not enraged")
	battle.step()
	_check(battle.enraged and is_equal_approx(battle.attack_interval(), Combat.TURN_INTERVAL / 1.5),
		"Below half HP triggers 50% faster strikes")
	_check(battle.advance_boss(0.42).is_empty(), "No premature enraged strike")
	var strike := battle.advance_boss(0.01)
	_check(strike.get("attacked", false) and is_equal_approx(battle.allies[0].hp, 22.8)
		and is_equal_approx(battle.allies[1].hp, 16.6), "Enrage deals 42 damage to the tank only")
	battle.start_wave()
	_check(not battle.enraged and battle.advance_boss(0.63).is_empty(), "Retry resets rage and roar timer")


func _check_relics(rng: RandomNumberGenerator) -> void:
	var relics := Relics.new()
	for expected in [2, 2, 1]:
		_check(relics.boss_reward(rng) == 0 and relics.choices.size() == expected, "Offer only unowned relics")
		for id in relics.choices:
			_check(id not in relics.owned and relics.choices.count(id) == 1, "No duplicate relics offered")
		var selected := relics.choices[0]
		_check(relics.choose(selected) and not relics.choose(selected), "Only one claim per boss")
	_check(relics.boss_reward(rng) == 200 and relics.choices.is_empty(), "Full collection gives 200 coins")
	for id in Slot.PATHS.size():
		_check(relics.copies(id) == (2 if id in [3, 4] else 1), "Only diagonal lines double")
	for completed in range(31):
		_check(relics.spin_price(completed, 10) == (0 if completed in [9, 19, 29] else 10), "Every tenth spin is free")
	var original := Combat.new()
	var equipped := Combat.new(relics)
	for battle in [original, equipped]:
		battle.summon(Combat.CHU_TUOC, 4, rng)
		battle.summon(Combat.THANH_LONG, 4, rng)
		battle.step()
		_check(battle.enemy_hp == 50, "Ấn Hỏa does not change direct damage")
		battle.enemy_hp = 100
		battle.step()
	_check(original.enemy_hp == 45 and equipped.enemy_hp == 40, "Ấn Hỏa doubles Chu Tước's next-turn burn tick")


func _check_skills(rng: RandomNumberGenerator) -> void:
	var battle := Combat.new()
	battle.wave = 5
	battle.start_wave()
	var starting_hp := battle.enemy_hp
	battle.summon(Combat.THANH_LONG, 1, rng)
	battle.step()
	battle.summon(Combat.THANH_LONG, 1, rng)
	var early := battle.step()
	_check(battle.enemy_hp == starting_hp - 18 and early.triggered_skills == 0,
		"Neither Thanh Long gets an early bonus or visual")
	var first := battle.step()
	_check(battle.enemy_hp == starting_hp - 34 and first.triggered_skills == 1 << Combat.THANH_LONG,
		"Only the older Thanh Long adds its core damage on the third turn")
	battle.step()
	_check(battle.enemy_hp == starting_hp - 50, "Late summon procs on its own third turn")

	battle.allies.clear()
	battle.start_wave()
	for kind in Combat.ALLY_NAMES.size():
		battle.summon(kind, 1, rng)
	battle.step()
	battle.step()
	battle.enemy_hp = 1
	var finishing := battle.step()
	_check(finishing.outcome == "victory" and finishing.triggered_skills == 0b1111,
		"Simultaneous skill visuals survive a finishing attack")

	battle.allies.clear()
	battle.start_wave()
	battle.enemy_damage = 8
	battle.summon(Combat.HUYEN_VU, 1, rng)
	for _turn in range(3):
		battle.step()
	var hit := battle.advance_boss(5.0)
	_check(hit.roared and hit.attacked and is_equal_approx(battle.allies[0].hp, 60.8),
		"Huyền Giáp halves the direct hit but does not block the boss roar")
	battle.advance_boss(Combat.TURN_INTERVAL)
	_check(is_equal_approx(battle.allies[0].hp, 52.8), "Shield is consumed by one hit")

	battle.allies.clear()
	battle.start_wave()
	battle.relics.owned.append(Relics.AN_HOA)
	battle.summon(Combat.CHU_TUOC, 1, rng)
	for _turn in range(3):
		battle.step()
	_check(battle.enemy_hp == starting_hp - 16, "Phượng Hỏa does not apply extra burn immediately")
	battle.step()
	_check(battle.enemy_hp == starting_hp - 24, "Phượng Hỏa and Ấn Hỏa multiply the next burn tick")

	battle.allies.clear()
	battle.start_wave()
	battle.summon(Combat.KY_LAN, 1, rng)
	battle.summon(Combat.HUYEN_VU, 1, rng)
	battle.allies[0].hp = 20
	battle.allies[1].hp = 70
	for _turn in range(3):
		battle.step()
	_check(battle.allies[0].hp == 31 and battle.allies[1].hp == 72,
		"Linh Vũ restores extra team HP without exceeding maximum")


func _check_roster(rng: RandomNumberGenerator) -> void:
	var battle := Combat.new()
	var kinds := PackedInt32Array([1, 0, 1, 2, 1, 1])
	_check(battle.summon_batch(kinds, 1, rng) == 1 and battle.allies.size() == 4
		and battle.allies[0].kind == 1 and battle.allies[1].kind == 0 and battle.allies[2].kind == 2
		and battle.allies[3].kind == 1, "A mixed batch fuses exactly one triple and keeps its leftover")
	var tank: Dictionary = battle.allies[0]
	var spare: Dictionary = battle.allies[3]
	_check(tank.level == 2 and tank.xp == 100 and tank.imprint == 2 and tank.max_hp == 80,
		"A fused turtle starts with two imprints and residual XP")
	tank.hp -= 7.25
	_check(not battle.absorb(tank.id, tank.id) and not battle.absorb(battle.allies[1].id, tank.id),
		"Only distinct allies of the same kind may be absorbed")
	_check(battle.absorb(spare.id, tank.id) and not battle.can_absorb(spare.id, tank.id)
		and tank.level == 3 and tank.xp == 0 and tank.imprint == 3 and tank.hp == 78.75,
		"Absorb removes the source, carries XP, adds an imprint, and preserves missing HP")
	battle.upgrade_kind(1)
	battle.summon(1, 1, rng)
	_check(tank.max_hp == 90 and tank.hp == 82.75 and tank.core_damage == 10
		and battle.allies.back().max_hp == 76, "Type level applies immediately and to future summons")
	for _i in range(2):
		battle.summon(0, 1, rng)
	battle.allies[1].hp = 2
	battle.allies[2].hp = 2
	tank.hp = 1.25
	var evicted: int = battle.allies[1].id
	var retained: int = battle.allies[2].id
	battle.summon(3, 1, rng)
	_check(battle.allies.size() == Combat.MAX_ALLIES and battle.allies[0].id == tank.id
		and battle.allies[1].id == retained and retained > evicted and tank.hp == 1.25,
		"Cap evicts lowest level, then HP, then earliest, without healing survivors")
	tank.skill_turns = 2
	tank.shield_hits = 2
	tank.heal_shield = 3.5
	battle.burn = 4
	battle.start_wave()
	_check(tank.hp == 1.25 and tank.skill_turns == 0 and tank.shield_hits == 0
		and tank.heal_shield == 0 and battle.burn == 0, "Wave resets encounter state but preserves IDs and current HP")
	var saved := battle.export_roster()
	_check(saved[0].size() == 7 and not saved[0].has("id"), "Roster excludes encounter state and IDs")
	battle.restore_roster(saved)
	_check(battle.export_roster() == saved and battle.allies[0].max_hp == 90
		and battle.allies[0].id > tank.id, "Restore preserves exact HP and rederives stats with new IDs")

	var wilds := Combat.new()
	var expected := RandomNumberGenerator.new()
	expected.state = rng.state
	var draws := PackedInt32Array([4, 4, 4, 0, 4, 4, 4, 4])
	var resolved := PackedInt32Array()
	for kind in draws:
		resolved.append(expected.randi_range(0, 3) if kind == 4 else kind)
	var explicit := Combat.new()
	var fused := explicit.summon_batch(resolved, 1, expected)
	_check(wilds.summon_batch(draws, 1, rng) == fused and wilds.export_roster() == explicit.export_roster()
		and rng.state == expected.state, "Each Linh Châu consumes its own original-order slot RNG draw before grouping")

	var multiple := Combat.new()
	_check(multiple.summon_batch(PackedInt32Array([0, 0, 0, 0, 0, 0, 0]), 2, rng) == 2
		and multiple.allies.size() == 3, "A batch can fuse multiple triples of one kind")
	var recipient: Dictionary = multiple.allies[2]
	_check(multiple.absorb(multiple.allies[0].id, recipient.id) and recipient.level == 2
		and recipient.xp == 0 and recipient.imprint == 1 and recipient.core_damage == 10,
		"Even an experienced, imprinted sacrifice grants only 100 XP and one fresh imprint")


func _promotion_battle(kind: int, branch: int, rng: RandomNumberGenerator) -> Combat:
	var battle := Combat.new()
	battle.wave = 5
	battle.start_wave()
	battle.summon(kind, 1, rng)
	var ally: Dictionary = battle.allies[0]
	var id: int = ally.id
	_check(not battle.promote(id, branch) and battle.pending_promotion().is_empty(),
		"Promotion is unavailable below level five")
	for _i in range(10):
		battle.summon(kind, 1, rng)
		battle.absorb(battle.allies.back().id, id)
	_check(ally.level == 5 and ally.xp == 0 and ally.imprint == 10 and battle.pending_promotion().id == id,
		"Ten fixed-XP sacrifices reach level five and queue the ally for promotion")
	_check(not battle.promote(id, 0) and battle.promote(id, branch) and not battle.promote(id, 3 - branch)
		and battle.pending_promotion().is_empty(), "Promotion is irreversible")
	return battle


func _check_promotions(rng: RandomNumberGenerator) -> void:
	var dragon := _promotion_battle(0, 1, rng)
	var hp := dragon.enemy_hp
	for _i in range(3):
		dragon.step()
	_check(dragon.allies[0].core_damage == 33 and dragon.enemy_hp == hp - (49 * 3 + 66),
		"Long Vương boosts core and doubles only the triggered Long Kích bonus")
	for _i in range(36):
		dragon.summon(0, 1, rng)
		dragon.absorb(dragon.allies.back().id, dragon.allies[0].id)
	_check(dragon.allies[0].level == Combat.MAX_LEVEL and dragon.allies[0].xp == 0
		and dragon.allies[0].imprint == 46, "XP stops at ten while imprints continue")

	var lightning := _promotion_battle(0, 2, rng)
	var fight_reference := RandomNumberGenerator.new()
	fight_reference.seed = 2026
	lightning.fight_rng.seed = 2026
	var slot_state := rng.state
	var procs := 0
	var misses := 0
	for i in range(24):
		lightning.enemy_hp = lightning.enemy_max_hp
		var proc := fight_reference.randf() < 0.25
		var skill := i % 3 == 2
		var strike := (33 + (22 if skill else 0)) * (2 if proc else 1)
		var turn := lightning.step()
		procs += int(proc)
		misses += int(not proc)
		_check(lightning.enemy_hp == lightning.enemy_max_hp - strike
			and turn.triggered_skills == int(skill), "Lôi Long repeats the full strike without advancing cadence")
	_check(procs > 0 and misses > 0 and rng.state == slot_state, "Fight RNG is separate from slot RNG")

	var shell := _promotion_battle(1, 1, rng)
	for _i in range(3):
		shell.step()
	var tank: Dictionary = shell.allies[0]
	_check(tank.max_hp == 216 and tank.shield_hits == 2, "Huyền Quy doubles max HP and grants two blocks")
	shell.advance_boss(5.0)
	shell.advance_boss(Combat.TURN_INTERVAL)
	_check(is_equal_approx(tank.hp, 166.4) and tank.shield_hits == 0,
		"Huyền Quy halves both strikes but does not reduce roar")

	var stone := _promotion_battle(1, 2, rng)
	stone.advance_boss(5.0)
	_check(is_equal_approx(stone.enemy_hp, stone.enemy_max_hp - 9.7),
		"Thạch Quy reflects fractional damage from roar and the direct boss attack")
	stone.allies[0].hp = 1.5
	stone.enemy_hp = 0.375
	var reflected := stone.advance_boss(Combat.TURN_INTERVAL)
	_check(reflected.outcome == "victory" and stone.allies.is_empty(),
		"Thạch Quy reflects actual HP loss, winning ties before defeat")
	_check(stone.summon_batch(PackedInt32Array([0]), 1, rng) == 0 and stone.allies.size() == 1,
		"A paid batch can land after reflected victory")

	var phoenix := _promotion_battle(2, 1, rng)
	phoenix.summon(0, 1, rng)
	phoenix.summon(0, 1, rng)
	var wounded: Dictionary = phoenix.allies[1]
	wounded.hp = 3.0
	phoenix.allies[2].hp = 4.0
	phoenix.step()
	phoenix.allies.remove_at(0)
	phoenix.enemy_hp = 1.5
	_check(phoenix.step().outcome == "victory" and wounded.hp == 3.75 and phoenix.allies[1].hp == 4.0,
		"Phượng Hoàng retains delayed burn provenance after caster loss and cannot heal from overkill")

	var fire := _promotion_battle(2, 2, rng)
	fire.relics.owned.append(Relics.AN_HOA)
	fire.step()
	_check(fire.burn == 38, "Hỏa Phụng adds half core as delayed burn, doubled by Ấn Hỏa")
	fire.step()
	fire.step()
	_check(fire.burn == 64, "Phượng Hỏa doubles base burn but not the ordinary Hỏa Phụng bonus")

	var saint := _promotion_battle(3, 1, rng)
	saint.allies[0].hp = 1
	for _i in range(3):
		saint.step()
	_check(saint.allies[0].hp == 58, "Thánh Lân doubles the Linh Vũ bonus, not ordinary healing")

	var jade := _promotion_battle(3, 2, rng)
	jade.summon(1, 1, rng)
	var shielded: Dictionary = jade.allies[1]
	shielded.hp -= 10
	jade.step()
	_check(shielded.hp == 72 and shielded.heal_shield == 5 and jade.allies[0].heal_shield == 0,
		"Ngọc Lân shields only for half of health actually restored")
	shielded.hp -= 8
	jade.step()
	_check(shielded.heal_shield == 5, "Ngọc Lân refresh uses the maximum instead of stacking")
	jade.enemy_damage = 0
	jade.advance_boss(5.0)
	_check(is_equal_approx(shielded.hp, 69.8) and shielded.heal_shield == 0,
		"Ngọc Lân's shield absorbs roar damage before HP")
