extends SceneTree

const MainScene = preload("res://main.tscn")
const Battle = preload("res://scripts/battle_manager.gd")
const Fixture = preload("res://tests/formation_fixture.gd")
const Data = preload("res://scripts/game_data.gd")
const Layout = preload("res://scripts/main.gd")
const Actor = preload("res://scripts/actor_view.gd")
const Art = preload("res://scripts/sprite_assets.gd")
const Symbol = preload("res://scripts/symbol_view.gd")
const Enemy = preload("res://scripts/enemy.gd")
var game: Control
var checks := 0
var failures := 0
var saw_damage := false
var saw_healing := false
var saw_projectile := false
var saved_lines := false
var saved_next_prep := false
var saved_boss := false
var saved_evolution := false
var heard: Array[String] = []
var visited_moods := {}
const EVIDENCE := "/tmp/linh-thu-item4"

func _initialize() -> void:
	_run.call_deferred()

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(EVIDENCE)
	game = MainScene.instantiate()
	root.add_child(game)
	game.audio.cue_requested.connect(func(id: String): heard.append(id))
	await process_frame
	expect(root.get_visible_rect().size == Vector2(720, 1280), "Portrait viewport 720x1280")
	for button in [game.spin_button, game.deploy_button, game.restart_button]:
		expect(button.size.y >= 96 and button.position.y + button.size.y <= 1280, "Touch-sized control within viewport")
	expect(game.spin_button.text == "QUAY · 10 VÀNG" and game.gold_label.text == "30" and game.deploy_button.disabled, "Fresh prep input labels and gating")
	expect(game.wave_label.text == "WAVE 1/21", "Wave label fits in the compact HUD")
	expect(not game.audio.unlocked and Layout.HUD.encloses(game.audio_button.get_rect()) and not game.audio_button.get_rect().intersects(game.info_button.get_rect()), "Audio button fits next to rules and starts gesture-locked")
	for icon in ["sound_effects", "sound_off", "sound_all"]:
		await click(game.audio_button)
		expect(game.audio.unlocked and game.audio_icon.icon == icon, "Audio cycles to " + icon)
	var machine_panel: Panel
	for node in game.get_children():
		if node is Panel and node.get_rect() == Layout.MACHINE:
			machine_panel = node
	for dot in game.pool_icons.values():
		expect(machine_panel != null and dot.get_index() > machine_panel.get_index() and Layout.MACHINE.encloses(dot.get_rect()), "Visible lineage indicator is drawn above the reel frame")
	expect(game.interest_label.text == "Lãi +3" and game.battle.board_capacity() == 3, "Initial interest preview and three open slots")
	var tiers := [Layout.HUD, Layout.ARENA, Layout.BENCH, Layout.MACHINE, Layout.RELIC_TRAY, Layout.ACTION_BAR]
	for index in range(tiers.size() - 1):
		expect(tiers[index].end.y <= tiers[index + 1].position.y, "Five tiers are vertical and disjoint")
	expect(Layout.HUD.encloses(game.info_button.get_rect()) and Layout.HUD.encloses(game.player_bar.get_rect()), "Rule control and HP bar stay in the HUD")
	expect(Layout.ACTION_BAR.encloses(game.spin_button.get_rect()) and Layout.ACTION_BAR.encloses(game.deploy_button.get_rect()), "Main controls stay in the action bar")
	expect(game.get_node("RelicCount").text == "Pháp Bảo 0/5", "Relic tray starts empty")
	expect(game.battle.units.is_empty() and game.views.is_empty() and game.battle.gold == 30, "Fresh Wave 1 has no leftover units")
	for id in Art.PACK_FILES:
		expect(Art.texture(id) != null, "Imported pixel art exists for " + id)
	expect(Art.PIXEL_FILES.size() == 12, "Five symbols, four enemies and three relics")
	for id in Art.PIXEL_FILES:
		var texture := Art.texture(id)
		expect(texture != null and texture.resource_path == "res://assets/sprites/" + Art.PIXEL_FILES[id], "Pixel sprite loaded: " + id)
		if texture != null:
			var side := 192 if id == "nien_thu" else 128
			expect(texture.get_size() == Vector2(side, side) and not texture.get_image().has_mipmaps(), "Original size, no mipmaps: " + id)
	expect(game.cells[0].icon.current_kind == "dragon", "Initial reels use Four Symbols")
	for kind in Data.SYMBOLS:
		game.cells[0].set_symbol(kind)
		var sprite: Sprite2D = game.cells[0].icon.art
		expect(sprite.texture == Art.texture(Art.asset_id(kind)) and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest reel sprite: " + kind)
	game.cells[0].set_symbol(game.battle.grid[0])
	for id in [Data.AN_HOA, Data.LINH_DAN, Data.TRAN_DO]:
		expect(game.relic_slots[id].icon.art.texture == Art.texture(id), "Tray uses pixel icon: " + id)
	expect(not game.fusion_button.disabled and "3 SAO" in game.fusion_button.text, "Fresh run shows the Fusion requirement")
	var all_forms: Dictionary = {}
	for kind in Data.BEAST_KEYS:
		all_forms[Data.PURE_FORM_IDS[kind]] = true
	for kind in Data.FORMS:
		all_forms[kind] = true
	game.form_panel.open_book(all_forms)
	await process_frame
	var book_grid: GridContainer = game.form_panel.content.get_child(2)
	expect(book_grid.get_child_count() == 11, "Bestiary contains eleven cards")
	for card in book_grid.get_children():
		var mark: Symbol = card.get_child(0).get_child(0).get_child(0)
		expect(mark.art.visible and not mark.shape.visible, "Bestiary displays sprite for " + mark.current_kind)
	await capture("17-festival-bestiary")
	await click(game.form_panel.close_button)
	expect(Art.texture("unused_test_sprite") == null, "Missing optional asset returns no texture")
	for index in range(1, 6):
		expect(Layout.RELIC_TRAY.encloses(game.get_node("RelicSlot%d" % index).get_rect()), "Relic placeholder is inside its tier")
	await click(game.info_button)
	expect(game.form_panel.visible and game.form_panel.content.get_child(0).text == "NGŨ LINH & TRẬN PHÁP", "HUD question mark opens rules in a modal")
	await capture("14-rules")
	await click(game.form_panel.close_button)
	expect(not game.form_panel.visible, "Close returns to the original prep")
	expect(game.wild_button.size.y >= 88 and "TẮT" in game.wild_button.text, "Touch-sized Wild control starts off")
	await click(game.wild_button)
	expect(game.form_panel.visible and game.form_panel.wild_choices.size() == 6, "Wild opens five paid tiers and an off option")
	await capture("13-wild-levels")
	await click(game.form_panel.wild_choices[5])
	expect(game.battle.wild_level == 5 and "5%" in game.wild_button.text and game.gold_label.text == "30", "Selecting a tier updates the control without paying")
	await click(game.wild_button)
	await click(game.form_panel.wild_choices[0])
	expect(game.battle.wild_level == 0 and "TẮT" in game.wild_button.text, "Wild can be turned off from the selector")
	for cell in game.cells:
		expect(Layout.MACHINE.encloses(Rect2(cell.position - Vector2(68, 46), Vector2(136, 92))), "Slot and pulse fit inside the machine")
	await capture("01-ready")
	game.battle.restart(18)
	game.battle.select_wild_level(2)
	await click(game.spin_button)
	expect(game.battle.spins == 1 and game.gold_label.text == "20" and is_equal_approx(game.battle.player_hp, 156.8), "Spin through UI charges Gold and selected HP")
	expect(game.wild_button.disabled, "Joker toggle is locked while reels are spinning")
	await click(game.spin_button)
	await click(game.deploy_button)
	expect(game.battle.spins == 1 and game.battle.phase == Battle.Phase.SPINNING, "Repeated spin and premature deploy ignored")
	# All run results below come from seeded draws and actual UI inputs.
	Engine.time_scale = 1.0
	var first_roster: Dictionary = {}
	for frame in 30000:
		await process_frame
		_observe_effects()
		if game.battle.phase == Battle.Phase.PREP and not visited_moods.has(game.battle.wave):
			visited_moods[game.battle.wave] = true
			var monster: Sprite2D = game.enemy_view.symbol.art
			var enemy_id: String = Data.WAVES[game.battle.wave - 1].sprite
			expect(monster.texture == Art.texture(enemy_id), "Enemy sprite for wave %d" % game.battle.wave)
			var foot := monster.to_global(Vector2(0, monster.get_rect().end.y - Art.FOOT_PADDING))
			expect(is_equal_approx(foot.y, Layout.ENEMY_POSITION.y + Actor.ENEMY_FLOOR), "Stable foot anchor: " + enemy_id)
			expect(game.audio.boss_mood == (game.battle.wave in [7, 14, 21]), "Correct music at wave %d" % game.battle.wave)

		if saw_projectile and Engine.time_scale == 1.0:
			await capture("12-phoenix-projectile")
			Engine.time_scale = 20.0
		if game.battle.phase == Battle.Phase.HIGHLIGHT and not saved_lines and not game.battle.wins.is_empty():
			expect(game.lines.get_child_count() == game.battle.wins.size(), "Every winning payline displayed")
			await capture("02-winning-lines")
			saved_lines = true
		if game.battle.wave == 2 and game.battle.phase == Battle.Phase.PREP and not saved_next_prep:
			expect(game.battle.gold == Data.WAVE_GOLD[0], "Wave two carries the base Gold reward after paid HP sacrifice")
			for unit in game.battle.units:
				expect(first_roster.has(unit.id) and first_roster[unit.id] == unit.slot and unit.hp == unit.max_hp, "Wave two retains occupied slots and full HP")
			await capture("03-next-wave-prep")
			saved_next_prep = true
		for unit in game.battle.units:
			if unit.stars >= 2 and not saved_evolution:
				await capture("04-legal-evolution")
				saved_evolution = true
		if game.battle.wave == 21 and not saved_boss:
			var boss: Sprite2D = game.enemy_view.symbol.art
			var height := boss.scale.y * Art.ENEMY_HEIGHT.nien_thu
			expect(boss.texture == Art.texture("nien_thu") and height >= 1.5 * Actor.ENEMY_HEIGHT and height <= 2.0 * Actor.ENEMY_HEIGHT, "Boss height uses opaque bounds without stacking multipliers")
			expect(game.enemy_view.inspection_area().end.y < Layout.ARENA.end.y, "Boss hitbox and HP fit the arena")
			expect(game.enemy_view.caption.get_global_rect().position.y > game.enemy_view.bar.get_global_rect().end.y, "Boss HP text clears its health bar")
			await capture("05-boss")
			saved_boss = true
		if game.battle.phase == Battle.Phase.VICTORY or game.battle.phase == Battle.Phase.DEFEAT:
			break
		if game.battle.phase == Battle.Phase.RELIC_REWARD:
			var reward_wave: int = game.battle.wave
			expect(game.form_panel.visible and not game.form_panel.close_button.visible, "Relic reward is a mandatory modal")
			expect(game.spin_button.disabled and game.deploy_button.disabled, "Relic reward locks combat and spins")
			expect(game.form_panel.relic_buttons.size() == 5 - Data.RELIC_REWARD_WAVES.find(reward_wave), "Reward excludes already claimed relics")
			var options: Array[String] = game.battle.available_relics()
			for index in options.size():
				var id := options[index]
				if Art.PIXEL_FILES.has(id):
					var choice: Button = game.form_panel.relic_buttons[index]
					expect(choice.icon == Art.texture(id) and choice.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Reward card uses pixel icon: " + id)
			await capture("16-relic-reward-%d" % game.battle.wave)
			await click(game.form_panel.relic_buttons[0])
			expect(not game.form_panel.visible and game.relic_count.text == "Pháp Bảo %d/5" % (Data.RELIC_REWARD_WAVES.find(reward_wave) + 1), "Choosing relic at wave %d closes modal and updates tray (visible=%s, tray=%s)" % [reward_wave, game.form_panel.visible, game.relic_count.text])
		elif game.battle.phase == Battle.Phase.PREP and await _arrange_one():
			continue
		elif game.battle.can_spin():
			await click(game.spin_button)
		elif game.battle.can_deploy():
			if game.battle.wave == 1:
				first_roster.clear()
				for unit in game.battle.units:
					first_roster[unit.id] = unit.slot
			expect(game.spin_button.disabled and not game.deploy_button.disabled, "Zero-spin deployment highlighted and enabled")
			expect(game.deploy_button.modulate == Color("ffe194"), "Deployment has visible zero-spin emphasis")
			await click(game.deploy_button)
			if game.battle.phase == Battle.Phase.BATTLE:
				expect(game.spin_button.disabled and game.deploy_button.disabled, "Both controls locked in battle")
	expect(visited_moods.size() >= 20 and not game.audio.boss_mood, "Victory resolves boss music after traversing three acts")
	expect(game.battle.phase == Battle.Phase.VICTORY, "Legal UI playthrough completes 21 waves")
	expect(game.restart_button.visible and game.backdrop.visible and game.banner.visible, "Terminal overlay visible above units")
	expect(game.banner.z_index > game.backdrop.z_index and game.backdrop.color.a >= 0.8, "Dark backdrop behind readable victory text")
	await capture("06-victory")
	print("SURFACE LEGAL seed=18 spins=%d HP=%.1f damage=%s heal=%s projectile=%s" % [game.battle.spins, game.battle.player_hp, saw_damage, saw_healing, saw_projectile])
	expect(saved_lines and saved_next_prep and saved_boss and saved_evolution, "Observed paylines, fresh next prep, evolution, boss")
	expect(saw_damage and saw_healing and saw_projectile, "Damage, actual healing and ranged cues rendered")
	await click(game.restart_button)
	expect(game.battle.units.is_empty() and game.battle.gold == 30 and game.battle.player_hp == 160 and game.battle.wave == 1, "Victory restart clears all progression")
	expect(game.relic_count.text == "Pháp Bảo 0/5" and not game.unlocked_forms.is_empty(), "Restart clears relics while preserving discoveries")
	expect(game.effects.get_child_count() == 0 and game.lines.get_child_count() == 0 and not game.backdrop.visible, "Restart disposes effects and overlay")
	await capture("07-restarted")
	# Explicit native fixtures for geometry and rare edge UI, not legal-run proof.
	Engine.time_scale = 1.0
	game.battle.level = 5
	for kind in Data.BEAST_KEYS:
		Fixture.field(game.battle, kind, 0)
	game._handle_events()
	game._sync_views()
	for unit in game.battle.units:
		var beast: Actor = game.views[unit.id]
		expect(beast.symbol.current_kind == unit.kind and beast.symbol.art.texture == Art.texture(Art.asset_id(unit.kind)), "1-star arena unit matches its reel sprite")
		expect(is_equal_approx(beast.symbol.scale.x, Actor.UNIT_SCALE * Actor.TIER_SCALE[0]), "1-star arena scale is 0.85× the 2-star scale")
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		var target = game.battle.units.filter(func(u): return u.kind == kind)[0]
		for copy in 2:
			game.battle.summon(kind, 0)
			game.battle.bench.back().set_rank(1,1,{"atk":1.5,"hp":1.0})
			game.battle.drop(game.battle.bench.back().slot, target.slot)
	game._handle_events()
	game._sync_views()
	await process_frame
	await process_frame
	for unit in game.battle.units:
		var view = game.views[unit.id]
		expect(view.aura.get_child_count() == 1 and view.orbits.get_child_count() == 0, "Tier two has Polygon2D aura but no orbit dots")
		expect(view.star_marks.rating == 2 and view.caption == null and view.pulse != null, "Two earned pips and a transient evolution pulse without arena text")
		expect(view.symbol.current_kind == unit.kind, "2-star unit retains its Four Symbol sprite")
	expect(game.evolution_banner.text == "Thanh Long 2★ - ĐỘ KIẾP!" and "fusion_fanfare" in heard, "2-star transformation cues beam and fanfare")
	await capture("08-fixture-two-stars")
	for frame in 570:
		await process_frame
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		var target = game.battle.units.filter(func(u): return u.kind == kind)[0]
		for copy in 2:
			game.battle.summon(kind, 2)
			var source = game.battle.bench.back()
			source.set_rank(2, 1, {"atk": 1.0, "hp": 1.5})
			game.battle.drop(source.slot, target.slot)
	game._handle_events()
	game._sync_views()
	await process_frame
	await process_frame
	var beams := 0
	for effect in game.effects.get_children():
		if effect.name.begins_with("EvolutionBeam"):
			beams += 1
			expect(effect.get_child(0) is Polygon2D and effect.get_child(0).material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD, "Evolution beam is additive WebGL geometry")
	expect(beams == 4 and game.evolution_queue.size() == 3, "Each pure evolution gets a beam and its own queued notice")
	expect(game.evolution_banner.visible and game.evolution_banner.text == "Thanh Long 3★ - ĐỘ KIẾP!", "Third star announces the first pure evolution")
	await capture("15-evolution-beam")
	var bars: Dictionary = {}
	for unit in game.battle.units:
		var view = game.views[unit.id]
		expect(view.aura.get_child_count() == 3 and view.orbits.get_child_count() == 3, "Tier three has three layered rings and exactly three glowing dots")
		expect(view.star_marks.rating == 3 and view.caption == null and view.burst != null, "Three pips and evolution burst without persistent stat labels")
		expect(view.symbol.art.visible and view.symbol.art.flip_h == (Art.asset_id(unit.kind) in Art.FLIPPED), "Beast art loads with the specified facing")
		bars[unit.id] = view.bar.global_position
		var bounds := Rect2(view.position + Actor.UNIT_BOUNDS.position, Actor.UNIT_BOUNDS.size)
		expect(Layout.ARENA.encloses(bounds) and bounds.end.x < 360.0, "Max-tier name/HP envelope fits left half of arena")
		expect(bounds.encloses(view.bar.get_global_rect()) and bounds.encloses(view.star_marks.get_global_rect()), "Bar and pips fit the slot without text")
		expect(view.position.x + 44 + 18 < Layout.ENEMY_POSITION.x - 100, "Aura/lunge has safe gap to enemy HP/name envelope")
		for other in game.battle.units:
			if other.id != unit.id:
				var other_bounds := Rect2(Layout.FORMATION_POSITIONS[other.slot] + Actor.UNIT_BOUNDS.position, Actor.UNIT_BOUNDS.size)
				expect(not bounds.intersects(other_bounds), "Fixed occupied slots have nonoverlapping label envelopes")
	await click(game.info_button)
	var details = game.form_panel.content.get_child(-1)
	expect("Thanh Long · +50% ATK / +50% HP" in details.text, "Earned buffs appear in the rules popup")
	await click(game.form_panel.close_button)
	for a in Layout.FORMATION_POSITIONS:
		for b in Layout.FORMATION_POSITIONS:
			if a != b:
				expect(not Rect2(a + Actor.UNIT_BOUNDS.position, Actor.UNIT_BOUNDS.size).intersects(Rect2(b + Actor.UNIT_BOUNDS.position, Actor.UNIT_BOUNDS.size)), "All five slot envelopes are collision-free")
	for frame in 60:
		await process_frame
	for unit in game.battle.units:
		var view = game.views[unit.id]
		expect(view.bar.global_position == bars[unit.id], "Aura and scale pulse do not displace the HP bar")
		expect(view.symbol.scale.is_equal_approx(Vector2.ONE * Actor.UNIT_SCALE * Actor.TIER_SCALE[2]), "Tier three sprite settles at 1.15× the Four Symbol scale")
	await capture("09-fixture-three-stars")
	game._restart()
	expect(not game.evolution_banner.visible and game.evolution_queue.is_empty(), "Restart clears pending evolution FX and labels")
	var wild_col_grid: Array[String] = ["orb", "turtle", "phoenix", "orb", "qilin", "dragon", "orb", "phoenix", "dragon"]
	game.battle.select_wild_level(2)
	game.battle.phase = Battle.Phase.SPINNING
	game.battle.remaining = 0.001
	game.battle.grid = wild_col_grid
	game.battle.advance(0.02)
	game._handle_events()
	expect(game.lines.get_child_count() == 1 and "CỘT 1" in game.status.text, "Column payline renders and labels CỘT 1")
	expect(game.cells[0].icon.letter.text == "*" and game.cells[3].icon.letter.text == "*", "Wild orb displays cleanly in grid")
	game.battle.advance(Data.HIGHLIGHT_SECONDS + 0.05)
	game._handle_events()
	expect(game.battle.bench.size() == 1 and game.battle.bench[0].kind in Data.BEAST_KEYS, "All-Wild column summons random beast cleanly")
	game._restart()
	game.battle.gold = 0
	game.battle.emergency_used = true
	game._sync_views()
	await process_frame
	await click(game.deploy_button)
	expect(game.battle.player_hp == 110 and game.battle.wave == 1 and game.battle.gold == 0 and game.spin_button.text == "QUAY CỨU TRỢ", "Empty deployment visibly retries same wave with emergency spin")
	await capture("10-fixture-retry")
	for hp in [60.0, 10.0, 0.0, 999.0]:
		game.battle.player_hp = hp
		await process_frame
		await process_frame
		expect(game.player_bar.value == clampf(hp, 0, 160), "Player bar clamps to range")
		expect(game.hp_fill.bg_color == (Color("58d68d") if hp > 80 else (Color("f4d03f") if hp > 40 else Color("ec5665"))), "Player HP green/yellow/red")
	game.battle.player_hp = 10
	game.battle.gold = 0
	game.battle.emergency_used = true
	game._sync_views()
	await process_frame
	await click(game.deploy_button)
	expect(game.battle.phase == Battle.Phase.DEFEAT and game.banner.text.begins_with("THUA"), "Final wipe produces defeat overlay")
	await capture("11-fixture-defeat")
	await click(game.restart_button)
	expect(game.battle.player_hp == 160 and game.battle.gold == 30 and not game.backdrop.visible, "Defeat restart works through button")
	expect(game.battle.units.is_empty() and game.views.is_empty() and game.battle.relics.is_empty(), "Replay removes units, views and permanent buffs from prior run")
	await _test_shop_drag()
	await _test_qilin_fusion_art()
	await _test_arena_inspection()
	print("MVP surface: %d assertions, %d failures; screenshots: %s" % [checks, failures, EVIDENCE])
	quit(0 if failures == 0 else 1)

func _test_shop_drag() -> void:
	game._restart()
	await click(game.exp_button)
	expect(game.battle.gold == 20 and game.battle.experience == 4, "EXP purchase through the HUD")
	game.battle.summon("turtle", 5)
	game.battle.summon("phoenix", 5)
	game._handle_events()
	game._sync_views()
	var start: Vector2 = game.centers[5]
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	root.push_input(press, true)
	await _hover(start + Vector2(8,0))
	expect(not game.dragging, "Short mouse movement leaves the roster intact")
	await _hover(game.centers[6])
	expect(game.dragging and game.feedback.visible, "Mouse drag exposes the sell zone")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = game.centers[6]
	root.push_input(release, true)
	await process_frame
	expect(game.battle.unit_at(6).kind == "turtle", "Mouse release swaps occupied bench slots")
	await _drag(game.centers[6], game.feedback.SELL.get_center())
	expect(game.battle.unit_at(6) == null and game.battle.gold == 20 + Data.SELL_GOLD[0], "Touch sale clears the slot and updates Gold")

func _arrange_one() -> bool:
	for unit in game.battle.bench:
		for target in game.battle.roster():
			if game.battle.drop_action(unit.slot, target.slot) in ["merge", "fuse"]:
				await _drag(game.centers[unit.slot], game.centers[target.slot])
				return true
		var slot: int = game.battle.free_board_slot(unit.kind)
		if slot >= 0:
			await _drag(game.centers[unit.slot], game.centers[slot])
			return true
	return false

func _drag(start: Vector2, end: Vector2) -> void:
	var press := InputEventScreenTouch.new()
	press.pressed = true
	press.position = start
	root.push_input(press, true)
	var motion := InputEventScreenDrag.new()
	motion.position = end
	root.push_input(motion, true)
	await process_frame
	expect(game.dragging and game.feedback.visible, "Touch drag lifts actor and shows drop targets")
	var release := InputEventScreenTouch.new()
	release.position = end
	root.push_input(release, true)
	await process_frame

func _test_qilin_fusion_art() -> void:
	for recipe in [["turtle", "bat_tu_quy", "bat_tu_quy", 1.0], ["dragon", "thanh_long", "long_lan", 1.25], ["phoenix", "niet_ban_phung", "phung_lan", 1.25]]:
		game._restart()
		game.battle.fusion_unlocked = true
		Fixture.field(game.battle, recipe[0], 0, 3)
		Fixture.field(game.battle, "qilin", 0, 3)
		game._handle_events()
		game._sync_views()
		await process_frame
		await click(game.fusion_button)
		await process_frame
		await click(game.form_panel.content.get_child(2))
		await click(game.form_panel.content.get_child(3))
		var icon: Symbol = game.form_panel.preview_icon
		expect(icon.is_visible_in_tree() and icon.current_kind == recipe[1], "Fusion modal displays the correct result")
		expect(icon.art.texture == Art.texture(recipe[2]) and not icon.art.flip_h and not icon.shape.visible, "Fusion preview uses the front-facing PNG")
		expect(is_equal_approx(icon.art.scale.x, 80.0 * float(recipe[3]) / 48.0), "Fusion preview uses the tuned scale")
		if recipe[2] == "long_lan":
			await capture("18-festival-fusion-preview")
		await click(game.form_panel.confirm)
		var unit = game.battle.units[0]
		var view: Actor = game.views[unit.id]
		expect(view.symbol.art.texture == icon.art.texture and view.symbol.idle_tween.is_running(), "Fused unit uses the same sprite and an idle tween in the arena")
		expect(float(recipe[3]) == 1.0 or recipe[2] in Art.FLYING, "Long Lân and Phụng Lân use the floating animation")
	await capture("19-festival-fusion-arena")

func _test_arena_inspection() -> void:
	game._restart()
	game.battle.wave = 21
	game.battle.level = 7
	game.battle.enemy = Enemy.new(21)
	game._spawn_enemy_view()
	Fixture.field(game.battle, "dragon", 5, 3)
	Fixture.field(game.battle, "qilin", 5, 3)
	game.battle.fusion_unlocked = true
	var ingredients: Array[int] = [1, 2]
	game.battle.fuse(ingredients)
	for kind in Data.BEAST_KEYS:
		Fixture.field(game.battle, kind, 5, 3 if kind == "dragon" else (2 if kind == "turtle" else 1))
	game._handle_events()
	game._sync_views()
	for frame in 120:
		await process_frame
	await process_frame
	expect(game.views.size() == 5 and not game.arena_stats.visible, "The five-unit arena starts with no tooltip")
	expect(game.enemy_view.caption.text == str(int(Data.WAVES[-1].hp)) and not game.enemy_view.star_marks.visible, "Boss has just numeric HP and a bar")
	await capture("20-arena-minimal-full")

	var boss_hitbox: Rect2 = game.enemy_view.inspection_area()
	for unit in game.battle.units:
		var view: Actor = game.views[unit.id]
		var area := view.inspection_area()
		expect(not area.intersects(boss_hitbox) and view.caption == null, "Each occupied slot clears the boss and has no permanent label")
		await _hover(area.get_center())
		expect(game.arena_stats.visible and view.inspected and game.arena_stats.heading.text == Data.unit_name(unit.kind, unit.stars), "Hover inspects each Zodiac, Four Symbol and Fusion")
		expect(Layout.GAME_BOUNDS.encloses(game.arena_stats.get_global_rect()), "Tooltip is inside the 720 × 1280 viewport")
		expect(not area.intersects(game.arena_stats.get_global_rect()), "Tooltip does not cover the selected actor")
		expect(game.arena_stats.rating.rating == unit.stars, "Star pips represent earned stars")
		if unit.kind == "thanh_long":
			expect(game.arena_stats.rating.fusion and not game.arena_stats.detail.get_parent().visible, "Fusion uses glowing stars with no copy progress")
		if unit.kind == "dragon":
			expect(not game.arena_stats.detail.get_parent().visible, "Blessing row uses a lotus and a number")
		if unit.kind == "turtle":
			expect(game.arena_stats.detail.text == "1/3" and game.arena_stats.detail_icon.icon == "copies", "Two-star progress counts towards six copies")
			await capture("21-arena-tooltip-unit")
		if unit.kind == "phoenix":
			expect(game.arena_stats.detail.text == "1/3", "One-star progress counts towards three copies")

	game.battle.enemy.attack_count = 2
	await _hover(game.enemy_view.position)
	expect(game.arena_stats.heading.text == "Niên Thú" and game.arena_stats.hp.text == "%d/%d" % [Data.WAVES[-1].hp, Data.WAVES[-1].hp] and game.arena_stats.attack.text == str(int(Data.WAVES[-1].atk)), "Boss tooltip shows numeric HP and ATK")
	expect(game.arena_stats.detail_icon.icon == "roar" and game.arena_stats.detail.text == "2/3", "Boss tooltip reports roar counter")
	game.battle.enemy.charging = true
	await process_frame
	expect(game.arena_stats.detail.text == "3/3", "Tooltip updates while the boss charges")
	await capture("22-arena-tooltip-boss")
	await _hover(Vector2(360, 880))
	expect(not game.arena_stats.visible and not game.enemy_view.inspected, "Pointer leaving the arena dismisses inspection")

	var first: Actor = game.views.values()[0]
	await _tap(first.position)
	expect(game.arena_stats.visible and first.inspected, "Tap pins the selected unit")
	await _tap(first.position)
	expect(not game.arena_stats.visible and not first.inspected, "Second tap on the same unit dismisses")
	await _tap(first.position)
	await _tap(Vector2(365, 440))
	expect(not game.arena_stats.visible, "Tapping empty arena dismisses")
	await _tap(game.enemy_view.position)
	await click(game.spin_button)
	expect(not game.arena_stats.visible and game.battle.spins == 1, "Tooltip never intercepts the spin button")

func _hover(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	await process_frame

func _tap(at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = true
	root.push_input(touch, true)
	await process_frame
	var release := InputEventScreenTouch.new()
	release.position = at
	root.push_input(release, true)
	await process_frame

func _observe_effects() -> void:
	for effect in game.effects.get_children():
		if effect is Label:
			saw_damage = saw_damage or effect.text.begins_with("−")
			saw_healing = saw_healing or effect.text.begins_with("+")
		elif effect is Polygon2D:
			saw_projectile = true

func click(button: Button) -> void:
	# A new modal may still be sorting its containers after the model changed phase.
	await process_frame
	await process_frame
	var at := button.get_global_rect().get_center()
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = at
	down.global_position = at
	down.pressed = true
	root.push_input(down, true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = at
	up.global_position = at
	up.pressed = false
	root.push_input(up, true)
	await process_frame

func capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(EVIDENCE.path_join(filename + ".png"))
	expect(error == OK, "Screenshot written: " + filename)
