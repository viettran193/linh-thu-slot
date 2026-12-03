extends SceneTree

const LegacyGame = preload("res://main.gd")
const Slot = preload("res://slot_machine.gd")
const Relics = preload("res://relics.gd")
const Combat = preload("res://combat.gd")
const SaveSystem = preload("res://save_system.gd")

var path := "user://save-test-%s-%s.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var disk := SaveSystem.new(path)
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _open():
	var game = LegacyGame.new()
	game.save_system = disk
	root.add_child(game)
	game.battle_timer.stop()
	game.set_process(false)
	return game


func _unit(kind: int, level: int, xp: int, hp: float, imprint: int, line_damage: int) -> Dictionary:
	return {"kind": kind, "level": level, "xp": xp, "hp": hp, "imprint": imprint,
		"promotion": 0, "line_damage": line_damage}


func _legacy(progress: Dictionary) -> Dictionary:
	var legacy := progress.duplicate(true)
	legacy.version = 1
	legacy.erase("roster")
	return legacy


func _check_roster_validation(progress: Dictionary) -> void:
	var missing := progress.duplicate(true)
	missing.erase("roster")
	disk.save(missing)
	_check(disk.load().is_empty(), "V2 rejects a missing roster")
	var unit: Dictionary = progress.roster[0]
	var overflow: Array = []
	overflow.resize(Combat.MAX_ALLIES + 1)
	overflow.fill(unit)
	for invalid in [{}, [1], overflow]:
		var bad := progress.duplicate(true)
		bad.roster = invalid
		disk.save(bad)
		_check(disk.load().is_empty(), "V2 rejects an invalid roster type, entry, or size")
	var missing_hp := unit.duplicate()
	missing_hp.erase("hp")
	var invalid_units := [missing_hp]
	for fields in [
		{"kind": Combat.RANDOM}, {"level": 0}, {"level": Combat.MAX_LEVEL + 1},
		{"xp": -1}, {"xp": Combat.xp_requirement(int(unit.level))}, {"xp": 0.5},
		{"level": Combat.MAX_LEVEL, "xp": 1}, {"hp": 0}, {"hp": "17.5"},
		{"hp": Combat.max_health(int(unit.kind), int(unit.line_damage),
			int(progress.ally_levels[int(unit.kind)]), int(unit.level), int(unit.imprint), 0) + 1},
		{"imprint": 2147483648}, {"promotion": 1}, {"level": Combat.PROMOTION_LEVEL, "promotion": 3},
		{"line_damage": 5},
	]:
		var bad_unit := unit.duplicate()
		bad_unit.merge(fields, true)
		invalid_units.append(bad_unit)
	for invalid in invalid_units:
		var bad := progress.duplicate(true)
		bad.roster = [invalid]
		disk.save(bad)
		_check(disk.load().is_empty(), "V2 rejects invalid unit fields: %s" % [invalid])


func _run() -> void:
	var game = _open()
	_check(not game.start_screen.visible and not disk.has_save(), "No save starts a fresh game")
	game.combat.enemy_hp = 1
	game.combat.summon_batch(PackedInt32Array([Combat.THANH_LONG]), 1, game.rng)
	var survivor_id: int = game.combat.allies[0].id
	game._combat_step()
	_check(game.upgrade_screen.visible and game.spin_button.disabled and game.combat.wave == 2,
		"Victory pauses at the upgrade screen before wave 2")
	_check(game.combat.allies.size() == 1 and game.combat.allies[0].id == survivor_id,
		"Victory keeps the same surviving ally")
	game.coins = 84
	game._refresh()
	_check(game.upgrade_buttons[0].disabled, "Can't spend the coins reserved for a spin")
	game.upgrade_buttons[0].pressed.emit()
	_check(game.coins == 84 and game.combat.levels[0] == 1, "Unaffordable purchase leaves progress unchanged")
	game.coins = 1000
	game._refresh()
	game.upgrade_buttons[0].pressed.emit()
	_check(game.coins == 925 and game.combat.levels == [2, 1, 1, 1]
		and game.upgrade_buttons[0].text.contains("150 xu"), "Purchase upgrades one kind and updates price")
	_check(game.combat.allies.size() == 1 and game.combat.allies[0].id == survivor_id
		and game.combat.allies[0].max_hp == 32 and game.combat.allies[0].core_damage == 6,
		"Purchase updates the surviving ally's stats in place")
	var shop_save := disk.load()
	game.free()

	game = _open()
	game.continue_button.pressed.emit()
	_check(game.upgrade_screen.visible and game.coins == 925 and game.combat.levels == [2, 1, 1, 1],
		"Reload restores the open shop and the completed purchase")
	_check(game.combat.allies.size() == 1 and game.combat.allies[0].max_hp == 32
		and game.combat.allies[0].core_damage == 6, "Reload restores the upgraded survivor")
	game.next_wave_button.pressed.emit()
	_check(not game.spin_button.disabled and not disk.load().get("pending_upgrades", true),
		"Skipping further upgrades starts the next wave and commits the decision")
	game.combat.summon_batch(PackedInt32Array([Combat.THANH_LONG, Combat.HUYEN_VU]), 1, game.rng)
	_check(game.combat.allies.size() == 3
		and game.combat.allies[1].max_hp == 32 and game.combat.allies[1].core_damage == 6
		and game.combat.allies[2].max_hp == 72 and game.combat.allies[2].core_damage == 4,
		"New summons use their respective type upgrade levels")
	game._next_wave()
	game.next_wave_button.pressed.emit()
	var roster := [
		_unit(Combat.THANH_LONG, 3, 123, 17.5, 2, 7),
		_unit(Combat.HUYEN_VU, 2, 0, 63, 1, 4),
		_unit(Combat.CHU_TUOC, 1, 50, 32, 0, 4),
		_unit(Combat.KY_LAN, 1, 0, 40, 0, 4),
	]
	game.combat.restore_roster(roster)
	for seed_id in range(100):
		game.rng.seed = seed_id
		if Slot.evaluate(Slot.draw_grid(0.02, game.rng)).is_empty():
			game.rng.seed = seed_id
			break
	game.spin_button.pressed.emit()
	while game.spinning:
		await process_frame
	game.combat.enemy_hp = 10
	var data := disk.load()
	_check(data.get("wave") == 3 and data.get("coins") == 915 and data.get("total_spins") == 1,
		"Spin and wave completion autosave")
	_check(not data.has("enemy_hp"), "Encounter HP is not saved")
	_check(data.get("version") == 2 and data.get("roster", []).size() == 4,
		"Spin autosave stores the four-unit roster in V2")
	game.free()

	game = _open()
	_check(game.start_screen.visible and game.spin_button.disabled, "Saved game prompts before gameplay")
	game.continue_button.pressed.emit()
	_check(not game.upgrade_screen.visible and game.combat.wave == 3 and game.coins == 915
		and game.combat.enemy_hp == 225, "Resume wave 3 at full HP without reopening the shop")
	_check(game.spins == 1 and game.wins == 0 and game.streak == 1 and is_equal_approx(game.debt, 0.2274),
		"Spin stats, hidden-luck streak and debt survive reload")
	var restored: Array = game.combat.export_roster()
	_check(restored == roster, "Resume restores four allies in order with residual XP and wounded HP")
	_check(game.combat.allies.size() == 4 and game.combat.allies[0].max_hp
		== Combat.max_health(Combat.THANH_LONG, 7, 2, 3, 2, 0)
		and game.combat.allies[0].hp == 17.5, "Resume derives stats without healing the wounded ally")
	game._next_wave()
	game.next_wave_button.pressed.emit()
	game._next_wave()
	game.next_wave_button.pressed.emit()
	game.rng.seed = 2026
	game.reward_rng.seed = 10
	game.combat.enemy_hp = 1
	game._combat_step()
	_check(game.reward_screen.visible and disk.load().get("pending_relic_pick") == true,
		"Boss defeat saves before player picks a relic")
	var relic_save := disk.load()
	var choices: Array[int] = game.relics.choices.duplicate()
	game.free()

	game = _open()
	game.continue_button.pressed.emit()
	_check(game.reward_screen.visible and game.relics.choices == choices and game.combat.wave == 5,
		"Pending boss reward restores the same cards")
	if game.reward_screen.visible:
		game.reward_cards.get_child(2).pressed.emit()
	var chosen: Array[int] = game.relics.owned.duplicate()
	_check(chosen.size() == 1 and game.combat.wave == 6 and disk.load().get("pending_relic_pick") == false,
		"Choosing a relic commits it and unlocks the next wave")
	_check(game.upgrade_screen.visible and not game.reward_screen.visible,
		"After a boss, the upgrade screen only opens once the relic is chosen")
	game.next_wave_button.pressed.emit()
	game.free()

	game = _open()
	game.continue_button.pressed.emit()
	_check(game.combat.wave == 6 and game.coins == 915 and game.relics.owned == chosen
		and game.relic_badges.visible and game.combat.enemy_hp == game.combat.enemy_max_hp,
		"Resume after reward restores relic, coins and a fresh encounter")
	game.free()

	game = _open()
	game.continue_button.get_parent().get_child(3).pressed.emit()
	_check(not game.start_screen.visible and game.coins == 1000 and game.combat.wave == 1
		and game.relics.owned.is_empty() and game.combat.levels == [1, 1, 1, 1]
		and not disk.has_save(), "New game deletes the old save and resets upgrades")
	game.free()

	var legacy := _legacy(data)
	legacy.erase("ally_levels")
	legacy.erase("pending_upgrades")
	disk.save(legacy)
	var legacy_text := FileAccess.get_file_as_string(path)
	var migrated := disk.load()
	_check(migrated.get("version") == 2 and migrated.get("roster") == []
		and FileAccess.get_file_as_string(path) == legacy_text, "Read migrates V1 without rewriting the file")
	game = _open()
	game.continue_button.pressed.emit()
	_check(game.combat.wave == 3 and game.coins == 915 and game.combat.levels == [1, 1, 1, 1]
		and game.combat.allies.is_empty() and not game.upgrade_screen.visible,
		"Legacy saves keep progress with default type levels and an empty roster")
	game.free()

	disk.save(_legacy(shop_save))
	game = _open()
	game.continue_button.pressed.emit()
	_check(game.upgrade_screen.visible and game.combat.levels == [2, 1, 1, 1]
		and game.combat.allies.is_empty(), "V1 migration preserves the open shop and purchased upgrades")
	game.free()
	disk.save(_legacy(relic_save))
	game = _open()
	game.continue_button.pressed.emit()
	_check(game.reward_screen.visible and game.relics.choices == choices
		and game.combat.allies.is_empty(), "V1 migration preserves the pending relic cards")
	game.free()

	var promotion_save := data.duplicate(true)
	promotion_save.roster[0].level = Combat.PROMOTION_LEVEL
	disk.save(promotion_save)
	game = _open()
	game.continue_button.pressed.emit()
	_check(game.promotion_screen.visible and game.spin_button.disabled,
		"Resume offers the saved ally's pending promotion")
	if game.promotion_screen.visible:
		game.promotion_buttons[1].pressed.emit()
	var promoted := disk.load()
	_check(not game.promotion_screen.visible and game.combat.allies.size() == 4
		and game.combat.allies[0].promotion == 2 and promoted.get("roster", []).size() == 4
		and promoted.roster[0].promotion == 2, "Choosing a branch closes the modal and saves the promotion")
	game.free()
	game = _open()
	game.continue_button.pressed.emit()
	_check(not game.promotion_screen.visible and game.combat.allies.size() == 4
		and game.combat.allies[0].promotion == 2, "Resume restores the branch without offering promotion again")
	game.free()

	_check_roster_validation(data)

	for invalid in ["{", '{"version":1}', JSON.stringify({
		"version": 1, "wave": 3, "coins": 990, "relics": ["Linh Đan", 8], "total_spins": 1,
		"loss_streak": 1, "luck_debt": 0, "total_wins": 0, "pending_relic_pick": false,
	})]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(invalid)
		file.close()
		game = _open()
		_check(not game.start_screen.visible and game.combat.wave == 1 and game.coins == 1000,
			"Invalid or incomplete JSON falls back to a fresh game")
		game.free()

	disk.clear_save()
	if failures == 0:
		print("Save/load, persistent roster, promotion, upgrades, boss reward, legacy save, and new game verified.")
	quit(1 if failures else 0)
