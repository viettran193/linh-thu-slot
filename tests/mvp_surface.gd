extends SceneTree

const MainScene = preload("res://main.tscn")
const Battle = preload("res://scripts/battle_manager.gd")
const Data = preload("res://scripts/game_data.gd")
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
	await process_frame
	expect(root.get_visible_rect().size == Vector2(720, 1280), "Portrait viewport 720x1280")
	for button in [game.spin_button, game.deploy_button, game.restart_button]:
		expect(button.size.y >= 96 and button.position.y + button.size.y <= 1280, "Touch-sized control within viewport")
	expect(game.spin_button.text == "QUAY (3/3)" and game.deploy_button.disabled, "Fresh prep input labels and gating")
	for cell in game.cells:
		expect(cell.position.y > 700 and cell.position.y <= 1000, "Slots remain in lower half")
	await capture("01-ready")
	game.battle.restart(8)
	await click(game.spin_button)
	expect(game.battle.spins == 1, "Real input starts spin")
	await click(game.spin_button)
	await click(game.deploy_button)
	expect(game.battle.spins == 1 and game.battle.phase == Battle.Phase.SPINNING, "Repeated spin and premature deploy ignored")
	# All run results below come from seeded draws and actual UI inputs.
	Engine.time_scale = 1.0
	var first_roster: Dictionary = {}
	for frame in 6000:
		await process_frame
		_observe_effects()
		if saw_projectile and Engine.time_scale == 1.0:
			await capture("12-phoenix-projectile")
			Engine.time_scale = 20.0
		if game.battle.phase == Battle.Phase.HIGHLIGHT and not saved_lines and not game.battle.wins.is_empty():
			expect(game.lines.get_child_count() == game.battle.wins.size(), "Every winning payline displayed")
			await capture("02-winning-lines")
			saved_lines = true
		if game.battle.wave == 2 and game.battle.phase == Battle.Phase.PREP and not saved_next_prep:
			expect(game.battle.spins_left == 3, "Wave two restores exactly three spins")
			for unit in game.battle.units:
				expect(first_roster.has(unit.id) and first_roster[unit.id] == unit.slot and unit.hp == unit.max_hp, "Wave two retains occupied slots and full HP")
			await capture("03-next-wave-prep")
			saved_next_prep = true
		for unit in game.battle.units:
			if unit.stars >= 2 and not saved_evolution:
				await capture("04-legal-evolution")
				saved_evolution = true
		if game.battle.wave == 4 and not saved_boss:
			await capture("05-boss")
			saved_boss = true
		if game.battle.phase == Battle.Phase.VICTORY or game.battle.phase == Battle.Phase.DEFEAT:
			break
		if game.battle.can_spin():
			await click(game.spin_button)
		elif game.battle.phase == Battle.Phase.PREP and game.battle.spins_left == 0:
			if game.battle.wave == 1:
				first_roster.clear()
				for unit in game.battle.units:
					first_roster[unit.id] = unit.slot
			expect(game.spin_button.disabled and not game.deploy_button.disabled, "Zero-spin deployment highlighted and enabled")
			expect(game.deploy_button.modulate == Color("ffe194"), "Deployment has visible zero-spin emphasis")
			await click(game.deploy_button)
			if game.battle.phase == Battle.Phase.BATTLE:
				expect(game.spin_button.disabled and game.deploy_button.disabled, "Both controls locked in battle")
	expect(game.battle.phase == Battle.Phase.VICTORY, "Legal UI playthrough completes all four waves")
	expect(game.restart_button.visible and game.backdrop.visible and game.banner.visible, "Terminal overlay visible above units")
	expect(game.banner.z_index > game.backdrop.z_index and game.backdrop.color.a >= 0.8, "Dark backdrop behind readable victory text")
	await capture("06-victory")
	print("SURFACE LEGAL seed=8 spins=%d HP=%.1f damage=%s heal=%s projectile=%s" % [game.battle.spins, game.battle.player_hp, saw_damage, saw_healing, saw_projectile])
	expect(saved_lines and saved_next_prep and saved_boss and saved_evolution, "Observed paylines, fresh next prep, evolution, boss")
	expect(saw_damage and saw_healing and saw_projectile, "Damage, actual healing and ranged cues rendered")
	await click(game.restart_button)
	expect(game.battle.units.is_empty() and game.battle.spins_left == 3 and game.battle.player_hp == 160 and game.battle.wave == 1, "Victory restart clears all progression")
	expect(game.effects.get_child_count() == 0 and game.lines.get_child_count() == 0 and not game.backdrop.visible, "Restart disposes effects and overlay")
	await capture("07-restarted")
	# Explicit native fixtures for geometry and rare edge UI, not legal-run proof.
	Engine.time_scale = 1.0
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		for copy in 3:
			game.battle.summon(kind, 0)
	await process_frame
	await process_frame
	for unit in game.battle.units:
		var view = game.views[unit.id]
		expect(view.aura.get_child_count() == 1 and view.orbits.get_child_count() == 0, "Tier two has Polygon2D aura but no orbit dots")
		expect(view.star_marks.get_child_count() == 2 and view.indicator.text == "3/6" and view.pulse != null, "Two visible geometric stars, progress and pulse")
	await capture("08-fixture-two-stars")
	for kind in ["dragon", "turtle", "phoenix", "qilin"]:
		for copy in 3:
			game.battle.summon(kind, 2)
	await process_frame
	await process_frame
	var captions: Dictionary = {}
	for unit in game.battle.units:
		var view = game.views[unit.id]
		expect(view.aura.get_child_count() == 3 and view.orbits.get_child_count() == 3, "Tier three has three layered rings and exactly three glowing dots")
		expect(view.star_marks.get_child_count() == 3 and view.indicator.text == "+0 phúc" and view.burst != null, "Three visible geometric stars, blessing count and evolution burst")
		captions[unit.id] = view.caption.global_position
		var bounds := Rect2(view.position + Vector2(-90, -86), Vector2(180, 162))
		expect(bounds.position.x >= 0 and bounds.end.y <= 696, "Max-tier name/HP envelope fits arena")
		expect(view.position.x + 44 + 18 < Data.ENEMY_POSITION.x - 100, "Aura/lunge has safe gap to enemy HP/name envelope")
		for other in game.battle.units:
			if other.id != unit.id:
				var other_bounds := Rect2(other.position() + Vector2(-90, -86), Vector2(180, 162))
				expect(not bounds.intersects(other_bounds), "Fixed occupied slots have nonoverlapping label envelopes")
	expect(game.buff_label.get_global_rect().end.y <= 696, "All four earned-buff rows remain above slot panel")
	for a in Data.FORMATION:
		for b in Data.FORMATION:
			if a != b:
				expect(not Rect2(a + Vector2(-90, -86), Vector2(180, 162)).intersects(Rect2(b + Vector2(-90, -86), Vector2(180, 162))), "All five slot envelopes are collision-free")
	for frame in 60:
		await process_frame
	for unit in game.battle.units:
		var view = game.views[unit.id]
		expect(view.caption.global_position == captions[unit.id], "Aura and scale pulse do not displace labels")
		expect(view.symbol.scale.is_equal_approx(Vector2.ONE * 0.72 * 1.35), "Tier three shape scale settles at 1.35")
	await capture("09-fixture-three-stars")
	game._restart()
	var wild_col_grid: Array[String] = ["orb", "turtle", "phoenix", "orb", "qilin", "dragon", "orb", "phoenix", "dragon"]
	game.battle.phase = Battle.Phase.SPINNING
	game.battle.remaining = 0.001
	game.battle.grid = wild_col_grid
	game.battle.advance(0.02)
	game._handle_events()
	expect(game.lines.get_child_count() == 1 and "CỘT 1" in game.status.text, "Column payline renders and labels CỘT 1")
	expect(game.cells[0].icon.letter.text == "*" and game.cells[3].icon.letter.text == "*", "Wild orb displays cleanly in grid")
	game.battle.advance(Data.HIGHLIGHT_SECONDS + 0.05)
	game._handle_events()
	expect(game.battle.units.size() == 1 and game.battle.units[0].kind in Data.BEAST_KEYS, "All-Wild column summons random beast cleanly")
	game._restart()
	game.battle.spins_left = 0
	await process_frame
	await click(game.deploy_button)
	expect(game.battle.player_hp == 110 and game.battle.wave == 1 and game.battle.spins_left == 3, "Empty deployment visibly retries same wave")
	await capture("10-fixture-retry")
	for hp in [60.0, 10.0, 0.0, 999.0]:
		game.battle.player_hp = hp
		await process_frame
		await process_frame
		expect(game.player_bar.value == clampf(hp, 0, 160), "Player bar clamps to range")
		expect(game.hp_fill.bg_color == (Color("58d68d") if hp > 80 else (Color("f4d03f") if hp > 40 else Color("ec5665"))), "Player HP green/yellow/red")
	game.battle.player_hp = 10
	game.battle.spins_left = 0
	await process_frame
	await click(game.deploy_button)
	expect(game.battle.phase == Battle.Phase.DEFEAT and game.banner.text.begins_with("THUA"), "Final wipe produces defeat overlay")
	await capture("11-fixture-defeat")
	await click(game.restart_button)
	expect(game.battle.player_hp == 160 and game.battle.spins_left == 3 and not game.backdrop.visible, "Defeat restart works through button")
	print("MVP surface: %d assertions, %d failures; screenshots: %s" % [checks, failures, EVIDENCE])
	quit(0 if failures == 0 else 1)

func _observe_effects() -> void:
	for effect in game.effects.get_children():
		if effect is Label:
			saw_damage = saw_damage or effect.text.begins_with("−")
			saw_healing = saw_healing or effect.text.begins_with("+")
		elif effect is Polygon2D:
			saw_projectile = true

func click(button: Button) -> void:
	var at := button.position + button.size * 0.5
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = at
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = at
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame

func capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(EVIDENCE.path_join(filename + ".png"))
	expect(error == OK, "Screenshot written: " + filename)
