extends SceneTree

const Data = preload("res://scripts/game_data.gd")
const Slots = preload("res://scripts/slot_machine.gd")
const Battle = preload("res://scripts/battle_manager.gd")
const Unit = preload("res://scripts/unit.gd")
const Enemy = preload("res://scripts/enemy.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	_test_wilds()
	_test_formations()
	_test_weights_and_winrate()
	_test_hidden_luck_and_debt()
	_test_wave4_pity()
	_test_evolution()
	_test_capacity()
	_test_prep()
	_test_healing_and_combat()
	_test_lifecycle()
	_test_balance()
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
	var wins := Slots.evaluate(["orb", "orb", "orb", "orb", "orb", "orb", "orb", "orb", "orb"])
	expect(wins.size() == 8, "All Wild yields eight simultaneous wins across rows, diagonals, and columns")
	for i in wins.size():
		expect(wins[i].line == i and wins[i].kind == "orb", "Simultaneous all-Wild lines resolve in stable 8-payline order")
		game.summon(wins[i].kind, wins[i].line)
	expect(not game.units.is_empty(), "All-Wild lines summon valid linh thu units")
	var total_copies := 0
	for unit in game.units:
		expect(unit.kind in Data.BEAST_KEYS, "All-Wild summons resolve to real linh thu, never orb")
		total_copies += unit.copies
	expect(total_copies == 9, "Eight all-Wild lines (with middle row x2) grant 9 total copies")
	var seen_random_kinds: Dictionary = {}
	for sample in 64:
		var random_check := Battle.new()
		random_check.restart(100 + sample)
		random_check.summon("orb", 5)
		expect(random_check.units.size() == 1 and random_check.units[0].kind in Data.BEAST_KEYS, "Single Wild win spawns one random linh thu")
		seen_random_kinds[random_check.units[0].kind] = true
	expect(seen_random_kinds.size() == 4, "All-Wild wins can spawn all 4 linh thu species")

func _test_formations() -> void:
	var hp_multipliers := [1.0, 1.0, 1.5, 1.3, 1.3, 1.0, 1.0, 1.0]
	var atk_multipliers := [1.5, 1.0, 1.0, 1.3, 1.3, 1.0, 1.0, 1.0]
	for kind in Data.BEASTS:
		for line in 8:
			var game := Battle.new()
			game.summon(kind, line)
			expect(game.units.size() == 1, "Every species/line merges into one occupied slot")
			var unit := game.units[0]
			expect(unit.copies == (2 if line == 1 else 1), "Nhan grants two sequential copies")
			near(unit.max_hp, Data.BEASTS[kind].hp * hp_multipliers[line], "Line HP")
			near(unit.atk, Data.BEASTS[kind].atk * atk_multipliers[line], "Line ATK")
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
	# Wave 1..3 lose without wins (using summon to survive waves 1..3 without spinning a win).
	game.summon("dragon", 0)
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
	game.summon("dragon", 0)
	var unit := game.units[0]
	var original_slot := unit.slot
	game.summon("dragon", 1)
	expect(unit.copies == 3 and unit.stars == 2, "Nhan crosses 1 to 2 stars from one copy")
	near(unit.atk, 67.5, "2-star ATK retains Thien")
	near(unit.max_hp, 72.0, "2-star HP x1.8")
	game.summon("dragon", 2)
	game.summon("dragon", 1)
	expect(unit.copies == 6 and unit.stars == 3 and unit.blessings == 0, "Nhan reaches 3 stars exactly")
	near(unit.atk, 120.0, "3-star ATK x3.2")
	near(unit.max_hp, 192.0, "Dia persists with Thien")
	game.summon("dragon", 3)
	expect(unit.blessings == 1, "Only the seventh copy is first blessing")
	near(unit.atk, 138.0, "Blessing +15% tier/buff ATK")
	near(unit.max_hp, 220.8, "Blessing +15% tier/buff HP")
	game.summon("dragon", 4)
	near(unit.atk, 156.0, "Two blessings additive +30%, not compounded")
	near(unit.max_hp, 249.6, "Weaker diagonal never erases HP buff")
	expect(unit.slot == original_slot and game.units.size() == 1, "Merges never move or duplicate roster")
	var crossing := Battle.new()
	for i in 5:
		crossing.summon("turtle", 0)
	crossing.summon("turtle", 1)
	expect(crossing.units[0].copies == 7 and crossing.units[0].blessings == 1, "Nhan crossing tier 3 gives one tier copy then one blessing")
	var mixed := Battle.new()
	for line in [3, 0, 4, 2]:
		mixed.summon("phoenix", line)
	near(mixed.units[0].atk, 40.5, "Mixed buffs use max per axis")
	near(mixed.units[0].max_hp, 135.0, "Mixed buffs retain independent HP axis")

func _test_capacity() -> void:
	var game := Battle.new()
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		game.summon(kind, 0)
	expect(game.units.size() == 4, "Four species naturally occupy four of five slots")
	expect([game.units[0].slot, game.units[1].slot, game.units[2].slot, game.units[3].slot] == [0, 1, 3, 4], "Front/back preferred slots are deterministic")
	for a in game.units:
		for b in game.units:
			if a != b:
				expect(a.position() != b.position(), "Unique fixed model positions")
	# Defensive fixture: normal merge-by-type cannot fill all five slots.
	var full := Battle.new()
	for i in 5:
		full.units.append(Unit.new(i + 1, "turtle", Slots.formation(0), i))
	full.take_events()
	full.summon("dragon", 0)
	expect(full.units.size() == 5 and full.next_id == 1, "Full roster cannot create overlapping sixth actor or consume ID")
	expect(full.take_events()[0].type == "capacity", "Capacity rejection is visible feedback")
	full.summon("turtle", 0)
	expect(full.units.size() == 5 and full.units[0].copies == 2, "Matching species still merges at capacity")
	var fallback := Battle.new()
	for i in 3:
		fallback.units.append(Unit.new(i + 1, "turtle", Slots.formation(0), i))
	fallback.summon("dragon", 0)
	expect(fallback.units[3].slot == 3, "Occupied preferred front falls back to free back slot")

func _test_prep() -> void:
	var game := Battle.new()
	game.restart(42)
	expect(game.phase == Battle.Phase.PREP and game.spins_left == 3, "Fresh wave has exactly three spins")
	expect(not game.request_deploy(), "Empty board with spins cannot deploy")
	game.summon("phoenix", 0)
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
		expect(game.grid == grid and game.spins_left == 2 - spin, "Repeated input does not consume RNG or spin")
		advance(game, 0.66)
		expect(game.phase == Battle.Phase.HIGHLIGHT, "Spin has full animation interval")
		expect(not game.request_deploy(), "Highlight blocks deployment")
		advance(game, 0.51)
		expect(game.phase == Battle.Phase.PREP, "Resolved spin returns to prep, never auto-combat")
		near(game.enemy.hp, start_hp, "Spins cannot damage idle enemy")
	expect(not game.request_spin() and game.spins == 3, "Fourth spin rejected")
	expect(game.request_deploy(), "Explicit deployment starts battle")
	expect(not game.request_deploy() and not game.request_spin(), "Battle rejects repeated deployment and spins")
	var count := game.units.size()
	game.summon("qilin", 0)
	expect(game.units.size() == count, "No battle summons")
	game.restart(42)
	game.summon("dragon", 0)
	expect(game.request_deploy() and game.spins_left == 3, "Nonempty board may deploy early")
	game.restart(42)
	game.spins_left = 0
	expect(game.request_deploy(), "Exhausted empty board may deploy")
	expect(game.phase == Battle.Phase.PREP and game.player_hp == 110 and game.spins_left == 3, "Empty deployment is normal same-wave retry")
	expect(not game.request_deploy(), "Repeated empty deployment cannot charge twice")
	advance(game, 100.0)
	expect(game.player_hp == 110 and game.wave == 1, "Idle retry cannot damage player")

func _test_healing_and_combat() -> void:
	var game := Battle.new()
	game.summon("dragon", 0)
	game.summon("turtle", 2)
	game.units[0].hp = 35.0
	game.units[1].hp = 100.0
	game.take_events()
	game.summon("qilin", 0)
	var healed: Array = []
	for event in game.take_events():
		if event.type == "heal":
			healed.append(event.amount)
	expect(healed == [5.0, 15.0], "Qilin events report actual capped heals")
	game.summon("qilin", 1)
	near(game.units[1].hp, 145.0, "Nhan Qilin grants heal twice")
	game.request_deploy()
	advance(game, 0.81)
	near(game.units[1].hp, 152.0, "Qilin combat heals 15 then nearest turtle takes 8")
	near(game.units[0].hp, 40.0, "Back/other allies not targeted instead of nearest")
	expect(game.units[0].position() == Data.FORMATION[0], "Attacks do not move model positions")
	var fire := Battle.new()
	fire.summon("phoenix", 2)
	fire.summon("turtle", 2)
	fire.request_deploy()
	advance(fire, 0.81)
	near(fire.enemy.hp, 75.0, "First fixed-position ranged and turtle attack")
	expect(fire.enemy.burn_ticks == 3, "Phoenix applies three burn ticks")
	fire.units[0].hp = 0.0
	fire.units[1].cooldown = 100.0
	advance(fire, 0.8)
	near(fire.enemy.hp, 71.0, "Burn remains after phoenix dies while team lives")
	expect(fire.units.size() == 2 and fire.units[0].hp == 0, "Dead roster member retained, cannot attack")
	near(fire.units[0].heal(15), 0, "Qilin cannot resurrect in battle")
	advance(fire, 1.6)
	near(fire.enemy.hp, 63.0, "Burn expires after exactly three ticks")
	expect(fire.enemy.burn_ticks == 0, "Burn exhausted")

func _test_lifecycle() -> void:
	var game := Battle.new()
	game.player_hp = 999
	near(game.player_hp, 160, "Player max HP clamp")
	game.player_hp = -50
	near(game.player_hp, 0, "Player zero HP clamp")
	game.restart(9)
	for i in 7:
		game.summon("dragon", 0)
	game.summon("dragon", 2)
	game.summon("turtle", 0)
	var dragon := game.units[0]
	var turtle := game.units[1]
	var persistent := [dragon.id, dragon.slot, dragon.copies, dragon.stars, dragon.blessings, dragon.atk_factor, dragon.hp_factor, dragon.atk, dragon.max_hp]
	for wave_index in 4:
		expect(game.wave == wave_index + 1, "Correct wave index")
		expect(game.enemy.title == Data.WAVES[wave_index].name and game.enemy.boss == (wave_index == 3), "Four enemy identities, boss only wave four")
		game.request_deploy()
		dragon.hp = 0
		turtle.hp = 1
		game.enemy.hp = 1
		turtle.cooldown = 0
		game.advance(1.0 / 60.0)
		expect(game.units.size() == 2 and dragon.hp == dragon.max_hp and turtle.hp == turtle.max_hp, "Victory restores entire roster, dead member included")
		expect([dragon.id, dragon.slot, dragon.copies, dragon.stars, dragon.blessings, dragon.atk_factor, dragon.hp_factor, dragon.atk, dragon.max_hp] == persistent, "Slots/tiers/blessings/buffs persist unchanged")
		if wave_index < 3:
			expect(game.phase == Battle.Phase.TRANSITION and not game.request_spin() and not game.request_deploy(), "Transition locks both inputs")
			advance(game, 0.91)
			expect(game.phase == Battle.Phase.PREP and game.spins_left == 3 and game.enemy.burn_ticks == 0, "New wave prep reset")
	expect(game.phase == Battle.Phase.VICTORY and game.wave == 4, "No fifth wave after boss")
	advance(game, 100.0)
	game.summon("phoenix", 0)
	expect(game.wave == 4 and game.units.size() == 2 and not game.request_deploy() and not game.request_spin(), "Victory absorbing")
	game.restart(9)
	game.summon("dragon", 0)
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
	expect(game.phase == Battle.Phase.PREP and game.can_spin() and game.units.is_empty() and game.player_hp == 160 and game.spins_left == 3, "Restart fully fresh")
	expect(game.events.is_empty() and game.next_id == 1 and game.spins == 0 and game.wave == 1, "Restart clears IDs/events/spins/wave")
	expect(game.streak == 0 and is_zero_approx(game.luck_debt) and game.no_win_waves == 0 and not game.wave_had_win, "Restart clears luck/pity state")

func scenario(wave_number: int, copies: int) -> Dictionary:
	var game := Battle.new()
	game.wave = wave_number
	game.enemy = Enemy.new(wave_number)
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		game.summon(kind, 0)
		var unit: Unit = game.units.back()
		unit.atk_factor = 1.0
		for copy in range(1, copies):
			unit.grant_copy({"atk": 1.0, "hp": 1.0})
		# Recompute the initial neutral copy without adding progression.
		if copies == 1:
			unit.atk = Data.BEASTS[kind].atk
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
	var won := game.phase == Battle.Phase.TRANSITION or game.phase == Battle.Phase.VICTORY
	var result := {"wave": wave_number, "copies": copies, "team_hp": total_hp, "team_atk": total_atk, "seconds": snappedf(elapsed, 0.01), "won": won}
	print("BALANCE ", JSON.stringify(result))
	return result

func _test_balance() -> void:
	expect(not scenario(3, 1).won, "Neutral 1-star squad struggles at wave 3")
	expect(scenario(3, 3).won, "Same squad at 2 stars wins wave 3")
	expect(not scenario(4, 3).won, "Neutral 2-star squad struggles against final boss")
	expect(scenario(4, 6).won, "Same squad at 3 stars beats final boss")

func _test_playable_run() -> void:
	var game := Battle.new()
	game.restart(8)
	var visited: Dictionary = {}
	for frame in 60 * 240:
		if game.can_spin():
			game.request_spin()
		elif game.phase == Battle.Phase.PREP and game.spins_left == 0:
			var roster: Array = []
			for unit in game.units:
				roster.append({"kind": unit.kind, "copies": unit.copies, "hp": unit.max_hp, "atk": unit.atk, "slot": unit.slot})
			print("LEGAL DEPLOY wave=%d HP=%.1f roster=%s" % [game.wave, game.player_hp, JSON.stringify(roster)])
			visited[game.wave] = true
			game.request_deploy()
		game.advance(1.0 / 60.0)
		game.take_events()
		if game.phase == Battle.Phase.VICTORY or game.phase == Battle.Phase.DEFEAT:
			break
	expect(game.phase == Battle.Phase.VICTORY and visited.size() == 4, "Seed 8 full four-wave victory from legal spins/transitions")
	expect(game.wave == 4, "Legal playthrough has no phantom fifth wave")
	print("Seed 8 run: wave=%d spins=%d player_hp=%.1f outcome=%d" % [game.wave, game.spins, game.player_hp, game.phase])
