extends SceneTree

const Fixture = preload("res://tests/formation_fixture.gd")
const Bot = preload("res://tools/balance_bot.gd")
const Data = preload("res://scripts/game_data.gd")
const Slots = preload("res://scripts/slot_machine.gd")
const Battle = preload("res://scripts/battle_manager.gd")
const Unit = preload("res://scripts/unit.gd")
const Enemy = preload("res://scripts/enemy.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_test_wilds()
	_test_wild_levels()
	_test_formations()
	_test_weights_and_winrate()
	_test_hidden_luck_and_debt()
	_test_wave4_pity()
	_test_evolution()
	_test_lineage_unlock()
	_test_fusion()
	_test_fusion_combat()
	_test_capacity()
	_test_roll_tiers()
	_test_prep()
	_test_gold()
	_test_healing_and_combat()
	_test_lifecycle()
	_test_relic_effects()
	_test_boss_roar()
	_test_balance()
	_test_affixes()
	_test_campaign()
	_test_playable_run()
	print("MVP rules: %d assertions, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func near(actual: float, expected: float, message: String) -> void:
	expect(is_equal_approx(actual, expected), "%s: %.6f == %.6f" % [message, actual, expected])

func advance(game: Battle, seconds: float) -> void:
	for frame in ceili(seconds * 60.0):
		game.advance(1.0 / 60.0)

func _test_wilds() -> void:
	for a in Data.SYMBOLS:
		for b in Data.SYMBOLS:
			for c in Data.SYMBOLS:
				var kinds: Dictionary = {}
				for kind in [a, b, c]:
					if kind != "orb":
						kinds[kind] = true
				var expected := "orb" if kinds.is_empty() else (str(kinds.keys()[0]) if kinds.size() == 1 else "")
				expect(Slots.resolve_line([a, b, c]) == expected, "Wild resolution %s" % str([a, b, c]))
	var col_grid := ["dragon", "turtle", "phoenix", "dragon", "turtle", "phoenix", "dragon", "turtle", "phoenix"]
	var col_wins := Slots.evaluate(col_grid)
	expect(col_wins.size() == 3, "Three vertical columns are paylines")
	for i in 3:
		expect(col_wins[i].line == 5 + i and col_wins[i].kind == ["dragon", "turtle", "phoenix"][i], "Column payline %d resolves cleanly" % i)
	expect(Slots.evaluate(["dragon", "turtle", "phoenix", "qilin", "dragon", "turtle", "phoenix", "qilin", "turtle"]).is_empty(), "Non-matching 8-payline grid yields no wins")
	expect(Slots.evaluate([]).is_empty(), "Malformed grid grants nothing")
	var game := Battle.new()
	game.restart(17)
	game.level = 5
	game.select_wild_level(2)
	var wins := Slots.evaluate(["orb", "orb", "orb", "orb", "orb", "orb", "orb", "orb", "orb"])
	expect(wins.size() == 8, "All Wild yields eight simultaneous wins across rows, diagonals, and columns")
	for i in wins.size():
		expect(wins[i].line == i and wins[i].kind == "orb", "Simultaneous all-Wild lines resolve in stable 8-payline order")
		game.summon(wins[i].kind, wins[i].line)
	expect(not game.roster().is_empty(), "All-Wild lines summon valid linh thu units")
	var total_copies := 0
	for unit in game.roster():
		expect(unit.kind in Data.BEAST_KEYS, "All-Wild summons resolve to real linh thu, never orb")
		total_copies += 1
	expect(total_copies == 9, "Eight all-Wild lines (with middle row x2) grant 9 total copies")
	var seen_random_kinds: Dictionary = {}
	for sample in 64:
		var random_check := Battle.new()
		random_check.restart(100 + sample)
		random_check.select_wild_level(2)
		random_check.summon("orb", 5)
		expect(random_check.bench.size() == 1 and random_check.bench[0].kind in Data.BEAST_KEYS, "Single Wild win spawns one random linh thu")
		seen_random_kinds[random_check.bench[0].kind] = true
	expect(seen_random_kinds.size() == 4, "All-Wild wins can spawn all 4 linh thu species")

func _test_wild_levels() -> void:
	var game := Battle.new()
	for level in range(6):
		for seed_value in range(16):
			game.restart(seed_value)
			expect(game.wild_level == 0, "New run starts with Wild off")
			expect(game.select_wild_level(level), "Select Wild tier %d" % level)
			near(game.wild_hp_cost(), Data.PLAYER_HP * level / 100.0, "Wild cost is based on maximum HP")
			var expected_rng := RandomNumberGenerator.new()
			expected_rng.seed = seed_value
			expect(game.request_spin(), "Tier permits a paid spin at full HP")
			expect(game.grid == Slots.draw_grid(expected_rng, level / 100.0), "Tier controls raw probability per cell")
			near(game.player_hp, Data.PLAYER_HP * (1.0 - level / 100.0), "Sacrifice charged exactly once")
			expect(not game.select_wild_level(0), "Tier locked while reels are spinning")
	game.restart(10)
	expect(not game.select_wild_level(-1) and not game.select_wild_level(6), "Out-of-range Wild tiers are rejected")
	game.wave = Data.PITY_MIN_WAVE
	game.no_win_waves = Data.PITY_NO_WIN_WAVES
	game.request_spin()
	expect(Slots.WILD not in game.grid and not Slots.evaluate(game.grid).is_empty(), "Pity still guarantees a win with Wild off")
	game.restart(10)
	game.player_hp = 8.0
	game.select_wild_level(5)
	var rng_state := game.rng.state
	expect(not game.request_spin() and game.gold == 30 and game.rng.state == rng_state and game.player_hp == 8.0, "Insufficient HP rejects the spin without charging or rolling")
	expect(game.select_wild_level(0) and game.request_spin() and game.player_hp == 8.0, "Turning Wild off restores affordable spins")


func _test_formations() -> void:
	var hp_multipliers := [1.0, 1.0, 1.5, 1.3, 1.3, 1.0, 1.0, 1.0]
	var atk_multipliers := [1.5, 1.0, 1.0, 1.3, 1.3, 1.0, 1.0, 1.0]
	for kind in Data.BEASTS:
		for line in 8:
			var game := Battle.new()
			game.summon(kind, line)
			expect(game.units.is_empty() and game.bench.size() == (2 if line == 1 else 1), "Every species/line merges into one occupied slot")
			var unit := game.bench[0]
			expect(unit.copies == 1, "Nhan grants two sequential copies")
			near(unit.max_hp, Data.BEASTS[kind].hp * hp_multipliers[line] * Data.TIER_FACTORS[0], "Line HP")
			near(unit.atk, Data.BEASTS[kind].atk * atk_multipliers[line] * Data.TIER_FACTORS[0], "Line ATK")
			near(unit.hp, unit.max_hp, "Prep copy is fully healed")
			if line >= 5:
				near(unit.atk_factor, 1.0, "Column win has no ATK Tran Phap buff")
				near(unit.hp_factor, 1.0, "Column win has no HP Tran Phap buff")
			game.summon(kind, line)
			near(unit.atk_factor, atk_multipliers[line], "Repeated line does not compound")
			near(unit.hp_factor, hp_multipliers[line], "Repeated line HP does not compound")

func _test_weights_and_winrate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var counts := {"dragon": 0, "turtle": 0, "phoenix": 0, "qilin": 0, "orb": 0}
	const GRID_COUNT := 100000
	var score := {"off": 0, "on": 0, "streak": 0}
	for i in GRID_COUNT:
		var grid := Slots.draw_grid(rng)
		if i < 10000:
			for cell in grid:
				counts[cell] += 1
		if not Slots.evaluate(grid).is_empty():
			score.off += 1
			score.on += 1
			score.streak = 0
		else:
			var res := Slots.resolve(grid, score.streak, true, rng)
			if not res.wins.is_empty():
				score.on += 1
				score.streak = 0
			else:
				score.streak += 1
	var total_cells := 10000.0 * 9.0
	var dragon_rate := float(counts["dragon"]) / total_cells
	var turtle_rate := float(counts["turtle"]) / total_cells
	var phoenix_rate := float(counts["phoenix"]) / total_cells
	var qilin_rate := float(counts["qilin"]) / total_cells
	var orb_rate := float(counts["orb"]) / total_cells
	expect(absf(dragon_rate - 0.25) < 0.01, "Thanh Long weight ~0.25 (got %.4f)" % dragon_rate)
	expect(absf(turtle_rate - 0.25) < 0.01, "Huyen Vu weight ~0.25 (got %.4f)" % turtle_rate)
	expect(absf(phoenix_rate - 0.25) < 0.01, "Chu Tuoc weight ~0.25 (got %.4f)" % phoenix_rate)
	expect(absf(qilin_rate - 0.23) < 0.01, "Ky Lan weight ~0.23 (got %.4f)" % qilin_rate)
	expect(absf(orb_rate - 0.02) < 0.005, "Linh Chau (Wild) weight ~0.02 (got %.4f)" % orb_rate)
	var natural_rate := float(score.off) / float(GRID_COUNT)
	var luck_rate := float(score.on) / float(GRID_COUNT)
	print("STATS 100k grids: natural=%.2f%% with_luck=%.2f%% wild=%.2f%%" % [natural_rate * 100.0, luck_rate * 100.0, orb_rate * 100.0])
	expect(natural_rate >= 0.45 and natural_rate <= 0.47, "Natural 8-payline win rate ~46%% (got %.4f)" % natural_rate)
	expect(luck_rate > natural_rate, "Hidden luck improves paired win rate")

func _test_hidden_luck_and_debt() -> void:
	var expected_rates := {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0, 4: 0.15, 5: 0.30, 6: 0.50, 7: 0.75, 8: 1.0, 9: 1.0}
	for s in expected_rates:
		near(Slots.repair_chance(s), expected_rates[s], "Repair chance for streak %d" % s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var losing_near_miss: Array[String] = ["dragon", "turtle", "phoenix", "qilin", "dragon", "turtle", "phoenix", "qilin", "turtle"]
	expect(Slots.evaluate(losing_near_miss).is_empty(), "Fixture grid starts as loss with near-miss")
	expect(Slots.resolve(losing_near_miss, 3, true, rng).wins.is_empty(), "No repair at streak 3")
	expect(Slots.resolve(losing_near_miss, 8, false, rng).wins.is_empty(), "Disabled hidden luck never repairs")
	var forced := Slots.resolve(losing_near_miss, 8, true, rng)
	expect(forced.repaired == 1 and forced.pity and not forced.wins.is_empty(), "Streak >= 8 repairs 1 cell with 100% rate")
	for s in [4, 5, 6, 7]:
		var hits := 0
		const TRIALS := 2000
		for _t in TRIALS:
			var res := Slots.resolve(losing_near_miss, s, true, rng)
			if not res.wins.is_empty():
				hits += 1
				expect(res.repaired == 1 and not res.pity, "Streak %d repair flips 1 cell and is not pity" % s)
		var observed := float(hits) / float(TRIALS)
		expect(absf(observed - expected_rates[s]) < 0.04, "Streak %d empirical repair ~%.2f (got %.3f)" % [s, expected_rates[s], observed])
	# Verify wave >= 2 gate and luck debt [-3, +3] in Battle
	var game := Battle.new()
	game.restart(42)
	for i in 10:
		game.wave = 1
		game.phase = Battle.Phase.SPINNING
		game.remaining = 0.01
		game.grid = losing_near_miss.duplicate()
		game.advance(0.02)
	expect(game.streak == 0, "Wave 1 losses never increment hidden luck streak")
	near(game.luck_debt, 10.0 * 0.2274, "Luck debt accumulates +0.2274 per loss")
	for i in 20:
		game.wave = 2
		game.phase = Battle.Phase.SPINNING
		game.remaining = 0.01
		game.grid = losing_near_miss.duplicate()
		game.advance(0.02)
	near(game.luck_debt, 3.0, "Luck debt clamps at +3.0")
	expect(game.streak == 20, "Wave >= 2 losses increment streak")
	for i in 10:
		game.phase = Battle.Phase.SPINNING
		game.remaining = 0.01
		game.grid = ["dragon", "dragon", "dragon", "turtle", "phoenix", "qilin", "turtle", "phoenix", "qilin"]
		game.advance(0.02)
		if i == 0:
			expect(game.streak == 0, "Win resets losing streak to 0")
			near(game.luck_debt, 3.0 - 0.7726, "Win subtracts 0.7726 from luck debt")
	near(game.luck_debt, -3.0, "Luck debt clamps at -3.0")

func _test_wave4_pity() -> void:
	var losing_grid: Array[String] = ["dragon", "turtle", "phoenix", "qilin", "dragon", "turtle", "phoenix", "qilin", "turtle"]
	var game := Battle.new()
	game.restart(77)
	game.gold = 100
	# Wave 1..3 lose without wins (using summon to survive waves 1..3 without spinning a win).
	Fixture.field(game, "dragon", 0)
	for w in [1, 2, 3]:
		expect(game.wave == w, "Wave %d setup" % w)
		for _s in 3:
			expect(game.request_spin(), "Spin accepted on wave %d" % w)
			game.grid = losing_grid.duplicate()
			game.last_repaired = 0
			game.last_pity = false
			advance(game, 0.66)
			advance(game, 0.51)
		expect(not game.wave_had_win, "Wave %d had no wins" % w)
		# Even if we had >=3 no-win waves on wave 3, pity only activates starting at wave 4.
		game.request_deploy()
		game.enemy.hp = 1.0
		advance(game, 0.85)
		if game.phase == Battle.Phase.RELIC_REWARD:
			game.choose_relic([Data.AN_HOA, Data.LINH_DAN, Data.TRAN_DO][w - 1])
		advance(game, 0.95)
	expect(game.wave == 4 and game.no_win_waves == 3, "Entering wave 4 after 3 consecutive waves without a win")
	# Force a raw losing spin on wave 4 by setting a seed or testing resolve directly via Battle.request_spin.
	expect(game.request_spin(), "First spin in wave 4 accepted")
	advance(game, 0.66)
	expect(not game.wins.is_empty(), "Wave 4 pity guarantees a win after 3 consecutive non-winning waves")
	expect(game.no_win_waves == 0 and game.wave_had_win, "Wave 4 pity win resets no_win_waves")
	# Verify a wave-3 retry with no_win_waves == 3 does NOT trigger wave-4 pity before wave 4.
	var early := Battle.new()
	early.restart(77)
	early.wave = 3
	early.no_win_waves = 3
	early.streak = 0
	var raw := losing_grid.duplicate()
	var res := Slots.resolve(raw, 0, true, early.rng, early.wave >= 4 and early.no_win_waves >= 3)
	expect(res.wins.is_empty() and not res.pity, "Wave-4 pity stays inactive before wave 4")

func _test_evolution() -> void:
	var game := Battle.new()
	var created: Array[String] = []
	game.form_created.connect(func(id: String) -> void: created.append(id))
	for kind in Data.BEAST_KEYS:
		for tier_group in 3:
			game.summon(kind, 0)
			game.summon(kind, 2)
			game.summon(kind, 5)
			var dest := game.bench[-3].slot
			expect(game.drop(game.bench[-1].slot, dest) and game.unit_at(dest).copies == 2, "Manual first pair retains progress")
			expect(game.drop(game.bench[-1].slot, dest) and game.unit_at(dest).stars == 2, "Third unit evolves on target")
			game.drop(dest, [0,1,3][tier_group])
		expect(game.drop(1,0) and game.drop(3,0), "Three 2-stars form one 3-star")
		var evolved := game.unit_at(0)
		expect(evolved.stars == 3 and created.back() == Data.PURE_FORM_IDS[kind], "Evolution persists pure discovery immediately")
		near(evolved.atk_factor, 1.5, "Merge preserves attack buff")
		near(evolved.hp_factor, 1.5, "Merge preserves HP buff")
		game.sell(0)

func _test_lineage_unlock() -> void:
	var game := Battle.new()
	var a := Fixture.field(game, "dragon", 5, 3)
	var b := Fixture.field(game, "qilin", 5, 2)
	game.fusion_unlocked = true
	expect(game.fusion_result([a.id,b.id]) == "", "Both ingredients must be three stars")
	b.set_rank(3,1, Slots.formation(5))
	var target := b.slot
	expect(game.drop(a.slot,target) and game.unit_at(target).kind == "thanh_long", "Drag fusion occupies target")
	game.restart()
	expect(not game.fusion_unlocked and game.bench.is_empty() and game.level == 1 and game.experience == 0, "Restart resets roster and level")

func _fuse_pair(game: Battle, first: String, second: String) -> int:
	game.fusion_unlocked = true
	var a := game.next_id
	Fixture.field(game, first, 5, 3)
	var b := game.next_id
	Fixture.field(game, second, 5, 3)
	var ids: Array[int] = [b, a]
	expect(game.fuse(ids), "Valid pair fuses in reverse ingredient order")
	return game.units.back().id

func _test_fusion() -> void:
	var pairs := [
		["dragon", "turtle", "giao_long_vuong"], ["dragon", "phoenix", "hoa_long_phung"],
		["dragon", "qilin", "thanh_long"], ["turtle", "phoenix", "huyen_hoa_quy"],
		["turtle", "qilin", "bat_tu_quy"], ["phoenix", "qilin", "niet_ban_phung"],
	]
	for pair in pairs:
		var game := Battle.new()
		var created: Array[String] = []
		game.form_created.connect(func(id: String) -> void: created.append(id))
		_fuse_pair(game, pair[0], pair[1])
		expect(game.units.size() == 1 and game.units[0].kind == pair[2], "Pair consumes inputs and grants the right form")
		expect(created.size() == 1 and created[0] == pair[2], "Fusion emits its collection ID immediately")
		expect(game.gold == 30, "Fusion does not spend a spin")

	for partition in [[0, 5], [1, 4], [2, 3]]:
		var game := Battle.new()
		var a := _fuse_pair(game, pairs[partition[0]][0], pairs[partition[0]][1])
		var b := _fuse_pair(game, pairs[partition[1]][0], pairs[partition[1]][1])
		expect(not game.fuse([a, a]) and not game.fuse([a, -1]), "Duplicate and missing ingredients are rejected")
		expect(game.fuse([a, b]) and game.units[0].kind == Data.ANCIENT, "Every disjoint pair of hybrids makes Thái Cổ")

	var invalid := Battle.new()
	var a := _fuse_pair(invalid, "dragon", "turtle")
	var b := _fuse_pair(invalid, "dragon", "phoenix")
	expect(not invalid.fuse([a, b]) and invalid.units.size() == 2, "Hybrids sharing an element cannot be consumed")
	invalid.summon("qilin", 5)
	expect(not invalid.fuse([a, invalid.units.back().id]), "A hybrid and a base unit cannot form a third tier")

	var direct := Battle.new()
	direct.level = 5
	direct.fusion_unlocked = true
	for kind in Data.BEAST_KEYS:
		Fixture.field(direct, kind, 5, 3)
	expect(not direct.fuse([1, 2, 3]), "Three-way fusion is unavailable")
	var all_four: Array[int] = [1, 2, 3, 4]
	direct.phase = Battle.Phase.BATTLE
	expect(not direct.fuse(all_four), "Fusion is locked in combat")
	direct.phase = Battle.Phase.PREP
	expect(direct.fuse(all_four) and direct.units[0].kind == Data.ANCIENT, "Four base types directly make Thái Cổ")
	direct.wave = Data.WAVES.size()
	direct.enemy = Enemy.new(direct.wave)
	direct.enemy.hp = 100
	direct.request_deploy()
	advance(direct, 12.0)
	expect(direct.phase == Battle.Phase.VICTORY, "Thái Cổ can finish the final wave")

func _test_fusion_combat() -> void:
	var fire := Battle.new()
	_fuse_pair(fire, "dragon", "phoenix")
	fire.enemy.hp = 1000.0
	fire.request_deploy()
	advance(fire, 0.85)
	near(fire.enemy.hp, 1000.0 - fire.units[0].atk * 1.4, "Hỏa Long Phụng has an explosive hit")
	expect(fire.enemy.burn_ticks == 3, "Explosion also ignites the enemy")

	var saint := Battle.new()
	_fuse_pair(saint, "dragon", "qilin")
	var dragon := saint.units[0]
	dragon.hp = 1.0
	saint.enemy.hp = 1000.0
	saint.enemy.atk = 0.0
	saint.request_deploy()
	advance(saint, 1.65)
	near(saint.enemy.hp, 1000.0 - dragon.atk * 2.1, "Thánh Long gains damage for each attack")
	near(dragon.hp, 1.0 + dragon.atk * 2.1 * 0.35, "Thánh Long heals from damage dealt")

	var thorn := Battle.new()
	_fuse_pair(thorn, "turtle", "phoenix")
	thorn.enemy.hp = 1000.0
	thorn.request_deploy()
	advance(thorn, 0.85)
	near(thorn.enemy.hp, 1000.0 - thorn.units[0].atk - thorn.enemy.atk * 0.35, "Huyền Hỏa Quy reflects actual damage")
	expect(thorn.enemy.burn_ticks == 3, "Reflected hit ignites the enemy")

	var shield := Battle.new()
	_fuse_pair(shield, "turtle", "qilin")
	Fixture.field(shield, "phoenix", 5)
	var ally := shield.units[1]
	ally.hp = 1.0
	shield.enemy.hp = 1000.0
	shield.request_deploy()
	advance(shield, 0.85)
	expect(ally.hp == 21.0 and ally.shield > 0.0, "Bất Tử Quy heals and shields a teammate")

	var rebirth := Battle.new()
	_fuse_pair(rebirth, "phoenix", "qilin")
	Fixture.field(rebirth, "qilin", 5)
	var bird := rebirth.units[0]
	var teammate := rebirth.units[1]
	rebirth.drop(bird.slot,1)
	bird.hp = 1.0
	rebirth.enemy.hp = 1000.0
	rebirth.enemy.atk = 1000.0
	rebirth.request_deploy()
	advance(rebirth, 0.85)
	expect(bird.reborn and bird.hp > 0.0, "Niết Bàn Phụng survives the first lethal hit")
	near(rebirth.enemy.hp, 1000.0 - bird.atk * 3.0 - teammate.atk, "Rebirth also explodes for double ATK")
	advance(rebirth, 0.8)
	expect(bird.hp == 0.0, "Niết Bàn Phụng can only revive once each battle")

func _test_capacity() -> void:
	var game := Battle.new()
	for i in 7:
		game.summon(Data.BEAST_KEYS[i % 4], 5)
	expect(game.units.size() == 3 and game.bench.size() == 4, "Four bench spaces fill before field fallback")
	var balance := game.gold
	game.summon("dragon", 5)
	expect(game.gold == balance + Data.OVERFLOW_GOLD and game.roster().size() == 7, "Overflow refunds once")
	var a := game.unit_at(5)
	var b := game.unit_at(6)
	expect(game.drop(5,6) and game.unit_at(6) == a and game.unit_at(5) == b, "Bench swap preserves IDs")
	var sold := game.sell_value(a)
	expect(game.sell(6) and game.gold == balance + Data.OVERFLOW_GOLD + sold and not game.sell(6), "Sale pays once")
	expect(game.buy_exp() and game.experience == 4 and game.level == 1, "Buy EXP")
	game.request_spin()
	expect(game.level == 1 and game.experience == 5 and not game.buy_exp() and not game.drop(5,6), "Spin EXP unlocks tier odds; input locked")
	game.gain_exp(100)
	expect(game.level == 7 and game.experience == Data.LEVEL_EXP.back(), "Cap at level five")

func _test_roll_tiers() -> void:
	for tier in range(1, 8):
		var game := Battle.new()
		game.restart(42)
		game.gain_exp(Data.LEVEL_EXP[tier - 1])
		var rolled_two := 0
		var rolled_three := 0
		for sample in 3000:
			game.summon("dragon", 5)
			var unit := game.unit_at(Data.BOARD_SIZE)
			if unit.stars == 3:
				rolled_three += 1
				expect(game.fusion_unlocked, "Direct three-star unlocks fusion")
			if unit.stars == 2:
				rolled_two += 1
				expect(unit.copies == 1 and is_equal_approx(unit.atk, Data.BEASTS.dragon.atk * Data.TIER_FACTORS[1]), "Direct two-star has its own tier stats and fresh progress")
			game.sell(unit.slot)
			game.take_events()
		expect(absf(rolled_three / 30.0 - Data.THREE_STAR_ODDS[tier - 1]) < 2.5, "Direct three-star chance")
		var rate := rolled_two * 100.0 / 3000
		expect(absf(rate - Data.TWO_STAR_ODDS[tier - 1]) < 2.5, "Observed roll rate for level %d" % tier)

func _test_prep() -> void:
	var game := Battle.new()
	game.restart(42)
	expect(game.phase == Battle.Phase.PREP and game.gold == 30, "Fresh run starts with 30 Gold")
	expect(not game.request_deploy(), "Empty board with spins cannot deploy")
	Fixture.field(game, "phoenix", 0)
	game.enemy.ignite(4.0)
	var start_hp := game.enemy.hp
	advance(game, 10.0)
	near(game.enemy.hp, start_hp, "Prep has no attacks or burn damage")
	near(game.enemy.burn_clock, Data.ATTACK_INTERVAL, "Prep freezes burn clock")
	near(game.enemy.cooldown, Data.ATTACK_INTERVAL, "Prep freezes enemy clock")
	near(game.units[0].cooldown, Data.ATTACK_INTERVAL, "Prep freezes unit clock")
	for spin in 3:
		expect(game.request_spin(), "Each of three spins accepted")
		var grid := game.grid.duplicate()
		expect(not game.request_spin() and not game.request_deploy(), "Spin input/deployment locked while spinning")
		expect(game.grid == grid and game.gold == 20 - 10 * spin, "Repeated input does not consume RNG or spin")
		advance(game, 0.66)
		expect(game.phase == Battle.Phase.HIGHLIGHT, "Spin has full animation interval")
		expect(not game.request_deploy(), "Highlight blocks deployment")
		advance(game, 0.51)
		expect(game.phase == Battle.Phase.PREP, "Resolved spin returns to prep, never auto-combat")
		near(game.enemy.hp, start_hp, "Spins cannot damage idle enemy")
	expect(not game.request_spin() and game.spins == 3, "Spin with insufficient Gold and an occupied board is rejected")
	expect(game.request_deploy(), "Explicit deployment starts battle")
	expect(not game.request_deploy() and not game.request_spin(), "Battle rejects repeated deployment and spins")
	var count := game.units.size()
	game.summon("qilin", 0)
	expect(game.units.size() == count, "No battle summons")
	game.restart(42)
	Fixture.field(game, "dragon", 0)
	expect(game.request_deploy() and game.gold == 30, "Nonempty board may deploy early")
	game.restart(42)
	game.gold = 0
	game.emergency_used = true
	expect(game.request_deploy(), "Exhausted empty board may deploy")
	expect(game.phase == Battle.Phase.PREP and game.player_hp == 110 and game.gold == 0 and game.emergency_available(), "Empty deployment is normal same-wave retry")
	expect(not game.request_deploy(), "Repeated empty deployment cannot charge twice")
	advance(game, 100.0)
	expect(game.player_hp == 110 and game.wave == 1, "Idle retry cannot damage player")

func _test_gold() -> void:
	var losing_grid: Array[String] = ["dragon", "turtle", "phoenix", "qilin", "dragon", "turtle", "phoenix", "qilin", "turtle"]
	var game := Battle.new()
	game.gold = 4
	game.select_wild_level(5)
	expect(game.emergency_available() and not game.can_deploy(), "Empty board gets a free spin before fallback deployment")
	_resolve_test_spin(game, losing_grid)
	expect(game.units.is_empty() and not game.can_spin() and game.can_deploy(), "A failed emergency spin leaves a usable fallback")
	expect(game.gold == 4 and game.player_hp == 160 and game.last_spin_wild_level == 0, "Emergency spin costs neither Gold nor HP and excludes Wild")
	expect(game.request_deploy(), "Fallback resolves as a normal loss")
	expect(game.wave == 1 and game.gold == 4 and game.emergency_available() and game.wild_level == 5, "Retry keeps Gold and Wild tier with a fresh emergency chance")

	game.restart(12)
	game.select_wild_level(1)
	_resolve_test_spin(game, losing_grid)
	Fixture.field(game, "dragon", 0)
	game.request_deploy()
	game.enemy.hp = 1
	game.units[0].cooldown = 0
	game.advance(0.02)
	expect(game.gold == 40, "Sacrifice forfeits clean Gold bonus even when winning first attempt")
	advance(game, 1.0)
	expect(game.gold == 40, "Waiting in relic reward cannot duplicate Gold")
	game.choose_relic(Data.TRAN_DO)
	advance(game, 1.0)
	expect(game.wave == 2 and game.gold == 40 and game.wild_level == 1 and not game.lost_hp_this_wave, "Next wave preserves Gold and tier and resets bonus eligibility")
	game.request_deploy()
	game.units[0].hp = 0
	game.advance(0.02)
	expect(game.wave == 2 and game.gold == 40 and game.lost_hp_this_wave, "Wipe costs HP and preserves Gold and damage tracking")
	game.request_deploy()
	game.enemy.hp = 1
	game.units[0].cooldown = 0
	game.advance(0.02)
	expect(game.gold == 62, "Victory after a wipe pays only the base reward")


func _test_healing_and_combat() -> void:
	var game := Battle.new()
	Fixture.field(game, "dragon", 0)
	Fixture.field(game, "turtle", 2)
	game.units[0].hp = 35.0
	game.units[1].hp = 100.0
	game.take_events()
	game.summon("qilin", 0)
	var healed: Array = []
	for event in game.take_events():
		if event.type == "heal":
			healed.append(event.amount)
	expect(healed == [1.0, 15.0], "Qilin events report actual capped heals")
	game.summon("qilin", 1)
	near(game.units[1].hp, 145.0, "Nhan Qilin grants heal twice")
	game.drop(game.bench[0].slot, 3)
	game.enemy.atk = 8
	game.enemy.hp = 1000
	game.request_deploy()
	advance(game, 0.81)
	near(game.units[1].hp, 152.0, "Qilin combat heals 15 then nearest turtle takes 8")
	near(game.units[0].hp, 36.0, "Back/other allies not targeted instead of nearest")
	expect(game.units[0].slot == 0, "Attacks do not change formation slots")
	game.units[1].hp = 0.0
	game.enemy.hp = 1000.0
	advance(game, 0.8)
	near(game.units[0].hp, 28.0, "Enemy falls back to the next living slot in the fixed targeting order")
	var fire := Battle.new()
	Fixture.field(fire, "phoenix", 2)
	Fixture.field(fire, "turtle", 2)
	fire.enemy.hp = 100
	fire.request_deploy()
	advance(fire, 0.81)
	near(fire.enemy.hp, 77.5, "First fixed-position ranged and turtle attack")
	expect(fire.enemy.burn_ticks == 3, "Phoenix applies three burn ticks")
	fire.units[0].hp = 0.0
	fire.units[1].cooldown = 100.0
	advance(fire, 0.8)
	near(fire.enemy.hp, 73.9, "Burn remains after phoenix dies while team lives")
	expect(fire.units.size() == 2 and fire.units[0].hp == 0, "Dead roster member retained, cannot attack")
	near(fire.units[0].heal(15), 0, "Qilin cannot resurrect in battle")
	advance(fire, 1.6)
	near(fire.enemy.hp, 66.7, "Burn expires after exactly three ticks")
	expect(fire.enemy.burn_ticks == 0, "Burn exhausted")

func _test_lifecycle() -> void:
	var game := Battle.new()
	game.player_hp = 999
	near(game.player_hp, 160, "Player max HP clamp")
	game.player_hp = -50
	near(game.player_hp, 0, "Player zero HP clamp")
	game.restart(9)
	Fixture.field(game, "dragon", 0, 3)
	Fixture.field(game, "turtle", 0)
	var dragon := game.units[0]
	var turtle := game.units[1]
	var expected_gold := Data.START_GOLD
	var persistent := [dragon.id, dragon.slot, dragon.copies, dragon.stars, dragon.blessings, dragon.atk_factor, dragon.hp_factor, dragon.atk, dragon.max_hp]
	for wave_index in Data.WAVES.size():
		expect(game.wave == wave_index + 1, "Correct wave index")
		expect(game.enemy.title == Data.WAVES[wave_index].name and game.enemy.boss == (wave_index + 1 in [7,14,21]), "Enemy identity and act boss flag match the campaign roster")
		game.request_deploy()
		dragon.hp = 0
		turtle.hp = 1
		game.enemy.hp = 1
		game.enemy.shield = 0
		turtle.cooldown = 0
		game.advance(1.0 / 60.0)
		expected_gold += mini(5, floori(expected_gold / 10.0)) + Data.WAVE_GOLD[wave_index] + Data.CLEAN_WAVE_GOLD
		expect(game.gold == expected_gold, "Each wave rewards Gold once with carry-over and a clean bonus")
		expect(game.units.size() == 2 and dragon.hp == dragon.max_hp and turtle.hp == turtle.max_hp, "Victory restores entire roster, dead member included")
		expect([dragon.id, dragon.slot, dragon.copies, dragon.stars, dragon.blessings, dragon.atk_factor, dragon.hp_factor, dragon.atk, dragon.max_hp] == persistent, "Slots/tiers/blessings/buffs persist unchanged")
		if wave_index < 20:
			if wave_index + 1 in Data.RELIC_REWARD_WAVES:
				expect(game.phase == Battle.Phase.RELIC_REWARD and not game.request_spin() and not game.request_deploy(), "Reward locks spins and combat")
				advance(game, 2.0)
				expect(game.wave == wave_index + 1 and game.phase == Battle.Phase.RELIC_REWARD, "Reward waits for explicit choice")
				var options := game.available_relics()
				expect(options.size() == Data.RELICS.size() - game.relics.size(), "Rewards offer one fewer unowned relic each wave")
				expect(not game.choose_relic("unknown"), "Unknown relic cannot be selected")
				expect(game.choose_relic(options[0]), "Valid selection queues next prep")
				expect(not game.choose_relic(Data.AN_HOA), "Only one relic per reward")
			else:
				expect(game.available_relics().is_empty(), "Wave 2 does not grant a relic")
			expect(game.phase == Battle.Phase.TRANSITION and not game.request_spin() and not game.request_deploy(), "Transition locks both inputs")
			advance(game, 0.91)
			expect(game.phase == Battle.Phase.PREP and game.enemy.burn_ticks == 0, "New wave prep reset")
	expect(game.phase == Battle.Phase.VICTORY and game.wave == 21, "No fifth wave after boss")
	expect(game.relics.size() == Data.MAX_RELICS and game.available_relics().is_empty(), "Three unique relics and no reward after boss")
	advance(game, 100.0)
	game.summon("phoenix", 0)
	expect(game.wave == 21 and game.units.size() == 2 and not game.request_deploy() and not game.request_spin(), "Victory absorbing")
	game.restart(9)
	Fixture.field(game, "dragon", 0)
	var roster := game.units[0]
	for expected_hp in [110.0, 60.0, 10.0, 0.0]:
		game.request_deploy()
		roster.hp = 0
		game.enemy.ignite(9)
		game.advance(1.0 / 60.0)
		near(game.player_hp, expected_hp, "One wipe cost, last cost clamped")
		expect(game.units[0] == roster and roster.hp == roster.max_hp, "Retry retains same roster instance at full HP")
		expect(game.wave == 1 and game.enemy.hp == game.enemy.max_hp and game.enemy.burn_ticks == 0, "Retry same wave with fresh enemy")
		near(roster.cooldown, Data.ATTACK_INTERVAL, "Retry clears combat clocks")
		advance(game, 5.0)
		near(game.player_hp, expected_hp, "Loss is charged once, no real-time player damage")
	expect(game.phase == Battle.Phase.DEFEAT and not game.request_spin() and not game.request_deploy(), "Zero HP terminal")
	game.restart(123)
	expect(game.phase == Battle.Phase.PREP and game.can_spin() and game.units.is_empty() and game.player_hp == 160 and game.gold == 30, "Restart fully fresh")
	expect(game.events.is_empty() and game.next_id == 1 and game.spins == 0 and game.wave == 1, "Restart clears IDs/events/spins/wave")
	expect(game.streak == 0 and is_zero_approx(game.luck_debt) and game.no_win_waves == 0 and not game.wave_had_win, "Restart clears luck/pity state")
	expect(game.relics.is_empty() and game.relic_copy_wave == 0, "Restart clears relics and per-wave charge")

func _resolve_test_spin(game: Battle, grid: Array[String]) -> void:
	expect(game.request_spin(), "Fixture resolves through normal spin phases")
	game.grid = grid
	advance(game, 1.2)

func _test_relic_effects() -> void:
	var scroll := Battle.new()
	scroll.gold = 100
	scroll.level = 5
	scroll.relics.append(Data.TRAN_DO)
	_resolve_test_spin(scroll, ["dragon", "turtle", "phoenix", "qilin", "dragon", "qilin", "phoenix", "qilin", "turtle"])
	expect(scroll.relic_copy_wave == 0, "Losing spin doesn't use Trận Đồ")
	_resolve_test_spin(scroll, ["dragon", "dragon", "dragon", "turtle", "turtle", "turtle", "phoenix", "qilin", "phoenix"])
	expect(scroll.bench.size() == 4, "Only the first winning line gets a bonus copy")
	scroll.drop(5,0)
	scroll.request_deploy()
	for unit in scroll.units:
		unit.hp = 0
	scroll.advance(1.0 / 60.0)
	expect(scroll.wave == 1 and scroll.relics.has(Data.TRAN_DO), "Retry preserves relic ownership and wave")
	_resolve_test_spin(scroll, ["dragon", "dragon", "dragon", "turtle", "turtle", "turtle", "phoenix", "qilin", "phoenix"])
	expect(scroll.roster().size() == 7, "Retry doesn't renew a spent Trận Đồ")
	scroll.wave = 2
	_resolve_test_spin(scroll, ["phoenix", "dragon", "qilin", "turtle", "turtle", "turtle", "dragon", "phoenix", "qilin"])
	expect(scroll.roster().size() == 9 and scroll.gold == 60 + Data.OVERFLOW_GOLD, "Next wave renews Trận Đồ and Nhân grants three")

	for source in ["phoenix", "hoa_long_phung", "huyen_hoa_quy"]:
		var fire := Battle.new()
		fire.relics.append(Data.AN_HOA)
		var factor := 4.0 / 15.0
		match source:
			"phoenix": Fixture.field(fire, source, 5)
			"hoa_long_phung":
				_fuse_pair(fire, "dragon", "phoenix")
				factor = 0.35
			"huyen_hoa_quy":
				_fuse_pair(fire, "turtle", "phoenix")
				factor = 0.30
		fire.enemy.hp = 1000.0
		fire.request_deploy()
		advance(fire, 0.85)
		near(fire.enemy.burn_damage, fire.units[0].atk * factor * 1.25, "Ấn Hỏa boosts %s burn by 25%%" % source)
		expect(fire.enemy.burn_ticks == 3, "Ấn Hỏa retains exactly three burn ticks")

	var shield := Battle.new()
	shield.relics.append(Data.LINH_DAN)
	_fuse_pair(shield, "turtle", "qilin")
	Fixture.field(shield, "dragon", 5)
	shield.enemy.hp = 1000
	shield.request_deploy()
	near(shield.units[0].shield, 35.0, "Linh Đan caps the tank shield")
	near(shield.units[1].shield, 5.4, "Linh Đan uses 15% max HP for smaller units")
	advance(shield, 0.85)
	near(shield.units[1].shield, maxf(10, shield.units[0].atk * 0.3), "Bất Tử Quy replaces a weaker shield instead of adding")
	for unit in shield.units:
		unit.hp = 0
	shield.advance(1.0 / 60.0)
	expect(shield.units[0].shield == 0 and shield.units[1].shield == 0, "Retry prep clears both shields")
	shield.request_deploy()
	near(shield.units[0].shield, 35.0, "Linh Đan reactivates every deployment")

func _test_boss_roar() -> void:
	var game := Battle.new()
	game.wave = 21
	game.enemy = Enemy.new(21)
	expect(game.enemy.max_hp == Data.WAVES[-1].hp and game.enemy.atk == Data.WAVES[-1].atk, "Niên Thú has upgraded stats")
	game.enemy.atk = 80.0
	for slot in 5:
		var unit := Unit.new(slot + 1, "turtle", Slots.formation(2), slot)
		unit.max_hp = 500.0
		unit.hp = 500.0
		unit.cooldown = 99.0
		game.units.append(unit)
	game.request_deploy()
	advance(game, 1.61)
	expect(game.enemy.attack_count == 2 and game.units[1].hp == 340.0 and game.units[4].hp == 500.0, "First two attacks target only the frontline")
	advance(game, 0.80)
	var warning := game.take_events().filter(func(event: Dictionary) -> bool: return event.type == "boss_charge")
	expect(warning.size() == 1 and game.enemy.charging and game.units[1].hp == 340.0, "Third attack telegraphs before damage")
	game.units[4].shield = 10.0
	advance(game, 0.34)
	var hits := game.take_events()
	expect(hits.filter(func(event: Dictionary) -> bool: return event.type == "boss_roar").size() == 1, "Charge resolves as one roar")
	expect(hits.filter(func(event: Dictionary) -> bool: return event.type == "hit").size() == 5, "Roar targets all five living slots")
	near(game.units[1].hp, 292.0, "Roar deals 60% ATK to frontline")
	near(game.units[4].hp, 462.0, "Backline takes splash after shield absorption")
	advance(game, 2.4)
	expect(game.enemy.attack_count == 6 and game.enemy.charging, "Roar repeats on attack six")
	for unit in game.units:
		unit.hp = 0.0
	game.advance(1.0 / 60.0)
	expect(game.phase == Battle.Phase.PREP and game.enemy.attack_count == 0 and not game.enemy.charging, "Retry resets charge and attack count")

func scenario(wave_number: int, copies: int) -> Dictionary:
	var game := Battle.new()
	game.level = 5
	game.wave = wave_number
	game.enemy = Enemy.new(wave_number)
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		Fixture.field(game, kind, 5, 1 if copies == 1 else (2 if copies == 3 else 3))
	var total_hp := 0.0
	var total_atk := 0.0
	for unit in game.units:
		total_hp += unit.max_hp
		total_atk += unit.atk
	game.request_deploy()
	var elapsed := 0.0
	while game.phase == Battle.Phase.BATTLE and elapsed < 60:
		game.advance(1.0 / 60.0)
		elapsed += 1.0 / 60.0
	var won := game.phase in [Battle.Phase.TRANSITION, Battle.Phase.RELIC_REWARD, Battle.Phase.VICTORY]
	var result := {"wave": wave_number, "copies": copies, "team_hp": total_hp, "team_atk": total_atk, "seconds": snappedf(elapsed, 0.01), "won": won}
	print("BALANCE ", JSON.stringify(result))
	return result

func _test_balance() -> void:
	expect(not scenario(14, 1).won, "Zodiacs struggle against the second act boss")
	expect(scenario(7, 3).won, "A two-star team can defeat the first act boss")
	expect(not scenario(21, 3).won, "Final boss challenges a two-star team")

func _test_playable_run() -> void:
	var game := Battle.new()
	game.restart(1)
	var retry := false
	for frame in 60000:
		match game.phase:
			Battle.Phase.PREP: Bot.prepare(game,2,retry)
			Battle.Phase.RELIC_REWARD: Bot.choose_reward(game,2)
			Battle.Phase.VICTORY, Battle.Phase.DEFEAT: break
			_: game.advance(0.08)
		for event in game.take_events():
			if event.type == "retry": retry = true
			if event.type == "wave": retry = false
	expect(game.wave == 21 and game.phase == Battle.Phase.VICTORY, "Seeded 21-wave victory through legal actions")

func _test_affixes() -> void:
	var game := Battle.new()
	game.level = 7
	var tank := Fixture.field(game,"turtle",0)
	tank.max_hp = 10000
	tank.hp = tank.max_hp
	for affix in ["quick","burst","armor","ward","frenzy","cleave","roar"]:
		var row := Data.WAVES.filter(func(w): return w.affix == affix)[0] as Dictionary
		game.enemy = Enemy.new(Data.WAVES.find(row)+1)
		var foe := game.enemy
		foe.cooldown = 0
		var start := tank.hp
		match affix:
			"armor":
				near(foe.shield, foe.max_hp * Data.ARMOR_RATE, "Armor at spawn")
				near(foe.damage(1),0,"Armor absorbs the first point of damage")
			"ward":
				foe.attack_count = 3
				game._enemy_action()
				near(foe.shield, foe.max_hp * Data.WARD_RATE, "Stone king restores shield every fourth strike")
				expect(game.take_events().any(func(event): return event.type == "boss_ward"), "Stone boss announces its shield")
			"quick":
				game._enemy_action()
				near(foe.cooldown, Data.ATTACK_INTERVAL * Data.FAST_INTERVAL, "Quick affix reduces attack interval")
			"burst":
				foe.attack_count = 2
				game._enemy_action()
				near(start-tank.hp,foe.atk*Data.BURST_FACTOR,"Third fox strike deals burst damage")
				expect(game.take_events().any(func(event): return event.type == "boss_burst"), "Fox boss announces its burst strike")
			"frenzy","roar":
				foe.hp = foe.max_hp*0.39
				game._enemy_action()
				near(start-tank.hp,foe.atk*Data.ENRAGE_FACTOR,"Low-HP enrage increases normal attack damage")
			"cleave":
				foe.attack_count = 2
				game._enemy_action()
				expect(foe.charging, "Elite cleave telegraphs splash")

func _test_campaign() -> void:
	var game := Battle.new()
	for balance in [0, 9, 10, 49, 50, 51, 500]:
		game.gold = balance
		expect(game.interest() == mini(5,floori(balance / 10.0)), "Interest boundaries")
	game.summon("dragon",0)
	expect(not game.drop(5,2) and not game.drop(5,4), "Locked slots reject drops")
	game.gain_exp(Data.LEVEL_EXP[2])
	expect(game.board_capacity() == 4 and game.drop(5,2) and not game.drop(2,4), "Level three opens only the fourth slot")
	game.gain_exp(Data.LEVEL_EXP[4]-game.experience)
	expect(game.board_capacity() == 5 and game.drop(2,4), "Level five opens all slots")
	var unlock_events := game.take_events().filter(func(event): return event.type == "slot_unlock")
	expect(unlock_events.size() == 2 and unlock_events[0].slot == 2 and unlock_events[1].slot == 4, "Each gated slot announces its unlock exactly once")
	game.restart(77)
	game.level = 7
	for kind in Data.BEAST_KEYS:
		Fixture.field(game,kind,5,3)
	game.drop(game.units.back().slot,5)
	expect(game.eligible_lineages().is_empty(), "Owned bench and field threes thin all four lineages")
	game.gold = 100
	expect(game.request_spin() and game.blessing_spin and game.spin_pool.size() == 4, "All four owned safely switches reels to blessings")
	game.grid = ["dragon","dragon","dragon","phoenix","turtle","qilin","turtle","qilin","phoenix"]
	advance(game,1.2)
	expect(game.gold == 90 + Data.BLESSING_GOLD and game.roster().size() == 4 and game.units[0].blessings == 1, "Blessing line pays permanent stack and Gold, spawns no copies")
	game.fusion_unlocked = true
	expect(game.fuse([1,2]) and game.eligible_lineages().size() == 2, "Fusion returns consumed lineages")
	for i in 20:
		game.gold = 10
		game.request_spin()
		for symbol in game.grid:
			expect(symbol in game.spin_pool, "Thinned reel output uses the active pool")
		advance(game,1.2)
		game.restart(i)
		Fixture.field(game,"qilin",0,3)
	game.restart(82)
	game.level = 7
	game.fusion_unlocked = true
	var first := Fixture.field(game, "dragon", 0, 3)
	var second := Fixture.field(game, "dragon", 0, 3)
	var turtle := Fixture.field(game, "turtle", 0, 3)
	expect(game.fuse([first.id, turtle.id]) and "dragon" not in game.eligible_lineages(), "An additional owned three-star keeps its lineage excluded after fusion")
	expect(game.sell(second.slot) and "dragon" in game.eligible_lineages(), "Selling the last three-star restores its lineage")
	game.restart(83)
	game.level = 7
	for kind in ["dragon", "turtle", "phoenix"]:
		Fixture.field(game, kind, 0, 3)
	game.relics.append(Data.TRAN_DO)
	game.gold = Data.SPIN_COST
	expect(game.request_spin() and game.spin_pool == ["qilin"], "Only the fourth lineage remains eligible")
	advance(game, 1.2)
	for unit in game.roster():
		if unit.kind == "qilin":
			game.sell(unit.slot)
	expect(game.gold <= Data.SPIN_COST, "Selling every drop plus overflow from a single-lineage spin cannot generate net Gold")
	for w in [6,7,14,21]:
		game.restart()
		game.wave = w
		game.enemy = Enemy.new(w)
		game.player_hp = 50
		game.relics.append(Data.CAM_LO)
		Fixture.field(game,"dragon",0)
		game.request_deploy()
		game.enemy.hp = 1
		game.enemy.shield = 0
		game.units[0].cooldown = 0
		game.advance(0.01)
		near(game.player_hp, 50 + Data.PLAYER_HP*(Data.CAM_LO_HEAL + (0.25 if w in [7,14] else 0.0)), "Act recovery and Cam Lộ apply once")
