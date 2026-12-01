extends Control

const Data = preload("res://scripts/game_data.gd")
const Battle = preload("res://scripts/battle_manager.gd")
const Slots = preload("res://scripts/slot_machine.gd")
const Symbol = preload("res://scripts/symbol_view.gd")
const Actor = preload("res://scripts/actor_view.gd")
const CellScene = preload("res://scenes/slot_cell.tscn")
const UnitScene = preload("res://scenes/unit.tscn")
const EnemyScene = preload("res://scenes/enemy.tscn")
const STEP := 1.0 / 60.0

var battle := Battle.new()
var visual_rng := RandomNumberGenerator.new()
var accumulator := 0.0
var reel_clock := 0.0
var cells: Array[Node2D] = []
var views: Dictionary = {}
var enemy_view: Actor
var actors: Node2D
var effects: Node2D
var lines: Node2D
var spin_button: Button
var deploy_button: Button
var restart_button: Button
var status: Label
var wave_label: Label
var player_label: Label
var player_bar: ProgressBar
var enemy_label: Label
var phase_label: Label
var roster_label: Label
var banner: Label
var ui_flash: Tween
var backdrop: ColorRect
var buff_label: Label
var hp_fill: StyleBoxFlat
var grant_messages: Dictionary = {}

func _ready() -> void:
	visual_rng.randomize()
	# Optional reproducible run, using the same RNG and legal inputs as normal.
	var seed_text := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_text = argument.trim_prefix("--seed=")
	if OS.has_feature("web"):
		var query = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('seed') || ''")
		if query != null:
			seed_text = str(query)
	if seed_text.is_valid_int():
		battle.restart(int(seed_text))
	_build_ui()
	_reset_views()

func _process(delta: float) -> void:
	accumulator += minf(delta, 0.1)
	while accumulator >= STEP:
		accumulator -= STEP
		battle.advance(STEP)
		_handle_events()
	if battle.phase == Battle.Phase.SPINNING:
		reel_clock -= delta
		if reel_clock <= 0.0:
			reel_clock = 0.065
			for cell in cells:
				cell.set_symbol(Data.SYMBOLS[visual_rng.randi_range(0, 4)])
	_sync_views()

func _build_ui() -> void:
	theme = Theme.new()
	theme.default_font_size = 28
	_panel(Rect2(0, 0, 720, 1280), Color("0c1422"), Color("0c1422"))
	_label("LINH THÚ / ĐỘ KIẾP", Vector2(24, 18), Vector2(480, 44), 32, Color("f4d79b"))
	wave_label = _label("", Vector2(510, 24), Vector2(190, 38), 28)
	player_label = _label("", Vector2(24, 76), Vector2(450, 36), 28)
	player_bar = ProgressBar.new()
	player_bar.position = Vector2(482, 85)
	player_bar.size = Vector2(214, 18)
	player_bar.max_value = Data.PLAYER_HP
	player_bar.show_percentage = false
	hp_fill = StyleBoxFlat.new()
	player_bar.add_theme_stylebox_override("fill", hp_fill)
	add_child(player_bar)
	phase_label = _label("", Vector2(24, 123), Vector2(672, 38), 28, Color("93e7c3"))
	roster_label = _label("", Vector2(24, 163), Vector2(672, 34), 26, Color("adbed5"))
	_panel(Rect2(18, 200, 684, 496), Color("121f31"), Color("394a62"))
	for i in Data.FORMATION.size():
		var marker := Line2D.new()
		for vertex in 33:
			marker.add_point(Data.FORMATION[i] + Vector2.from_angle(TAU * vertex / 32.0) * 43)
		marker.width = 1.0
		marker.default_color = Color("34465f")
		add_child(marker)
	enemy_label = _label("", Vector2(452, 300), Vector2(220, 38), 28)
	enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buff_label = _label("", Vector2(410, 540), Vector2(280, 140), 18, Color("bfcfe5"))
	actors = Node2D.new()
	add_child(actors)
	effects = Node2D.new()
	add_child(effects)
	_panel(Rect2(18, 700, 684, 448), Color("111c2e"), Color("394a62"))
	_label("8 ĐƯỜNG · WILD = LINH CHÂU *", Vector2(36, 707), Vector2(648, 36), 27, Color("f4d79b"))
	for i in 9:
		var cell := CellScene.instantiate()
		add_child(cell)
		cell.position = Vector2(108 + (i % 3) * 144, 800 + (i / 3) * 100)
		cells.append(cell)
	lines = Node2D.new()
	add_child(lines)
	_label("THIÊN\n+50% ATK", Vector2(484, 760), Vector2(208, 84), 28, Color("f4d79b"))
	_label("NHÂN\n2 bản sao", Vector2(484, 860), Vector2(208, 84), 28, Color("f4d79b"))
	_label("ĐỊA\n+50% HP", Vector2(484, 960), Vector2(208, 84), 28, Color("f4d79b"))
	_label("Chéo: +30% ATK/HP · Cột: triệu hồi · Buff cao nhất", Vector2(36, 1048), Vector2(648, 30), 21, Color("c3d0e2"))
	status = _label("3 lượt dựng đội · Sau đó XUẤT TRẬN", Vector2(36, 1080), Vector2(648, 64), 22, Color("93e7c3"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	spin_button = _button("", Rect2(24, 1160, 324, 96), _spin)
	spin_button.name = "SpinButton"
	spin_button.add_theme_font_size_override("font_size", 32)
	deploy_button = _button("XUẤT TRẬN", Rect2(364, 1160, 332, 96), _deploy)
	deploy_button.name = "DeployButton"
	deploy_button.add_theme_font_size_override("font_size", 30)
	backdrop = ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.06, 0.88)
	backdrop.size = Vector2(720, 1280)
	backdrop.z_index = 20
	add_child(backdrop)
	backdrop.hide()
	banner = _label("", Vector2(24, 390), Vector2(672, 170), 48, Color("f4d79b"))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.z_index = 21
	banner.hide()
	restart_button = _button("CHƠI LẠI", Rect2(24, 1160, 672, 96), _restart)
	restart_button.name = "RestartButton"
	restart_button.add_theme_font_size_override("font_size", 36)
	restart_button.z_index = 22
	restart_button.hide()

func _panel(rect: Rect2, fill: Color, border: Color) -> void:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

func _label(text: String, at: Vector2, extent: Vector2, font_size: int, color: Color = Color("edf2fa")) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.size = extent
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label

func _button(text: String, rect: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.pressed.connect(action)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("275e61")
	style.border_color = Color("7ce0ba")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = Color("337b79")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	add_child(button)
	return button

func _spin() -> void:
	if not battle.request_spin():
		return
	_clear_children(lines)
	grant_messages.clear()
	reel_clock = 0.0
	status.text = "Đang quay…"
	_sync_views()

func _deploy() -> void:
	if battle.request_deploy():
		_handle_events()
		_sync_views()

func _restart() -> void:
	battle.restart()
	accumulator = 0.0
	reel_clock = 0.0
	if ui_flash != null:
		ui_flash.kill()
	player_label.modulate = Color.WHITE
	_reset_views()
	status.text = "3 lượt dựng đội · Sau đó XUẤT TRẬN"

func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _reset_views() -> void:
	_clear_children(actors)
	_clear_children(effects)
	_clear_children(lines)
	grant_messages.clear()
	views.clear()
	_spawn_enemy_view()
	for i in 9:
		if cells[i].pulse != null:
			cells[i].pulse.kill()
		cells[i].scale = Vector2.ONE
		cells[i].set_symbol(battle.grid[i])
	banner.hide()
	backdrop.hide()
	restart_button.hide()
	_sync_views()

func _spawn_enemy_view() -> void:
	if is_instance_valid(enemy_view):
		if enemy_view.get_parent() != null:
			enemy_view.get_parent().remove_child(enemy_view)
			enemy_view.queue_free()
	enemy_view = EnemyScene.instantiate()
	actors.add_child(enemy_view)
	enemy_view.position = Data.ENEMY_POSITION
	enemy_view.setup_enemy(battle.enemy.boss)
	enemy_label.text = battle.enemy.title

func _ensure_unit_views() -> void:
	for unit in battle.units:
		if not views.has(unit.id):
			var view: Actor = UnitScene.instantiate()
			actors.add_child(view)
			view.setup_beast(unit.kind)
			views[unit.id] = view
		var view: Actor = views[unit.id]
		view.position = unit.position()
		view.update_unit(unit)

func _sync_views() -> void:
	_ensure_unit_views()
	enemy_view.update_health(battle.enemy.hp, battle.enemy.max_hp)
	wave_label.text = "WAVE %d / 4" % battle.wave
	var hp := clampf(battle.player_hp, 0.0, Data.PLAYER_HP)
	player_label.text = "NGƯỜI CHƠI   %s / 160 HP" % Actor.number(hp)
	player_bar.value = hp
	hp_fill.bg_color = Color("58d68d") if hp > Data.PLAYER_HP * 0.5 else (Color("f4d03f") if hp > Data.PLAYER_HP * 0.25 else Color("ec5665"))
	roster_label.text = "Lượt quay: %d/3   ·   Đội hình: %d/5" % [battle.spins_left, battle.units.size()]
	var buffs: Array[String] = ["Buff vĩnh viễn · ATK/HP"]
	for unit in battle.units:
		buffs.append("%s  +%d%% / +%d%%" % [Symbol.LETTERS[unit.kind], roundi((unit.atk_factor - 1.0) * 100), roundi((unit.hp_factor - 1.0) * 100)])
	buff_label.text = "\n".join(buffs)
	spin_button.text = "QUAY (%d/3)" % battle.spins_left
	spin_button.disabled = not battle.can_spin()
	deploy_button.disabled = not battle.can_deploy()
	deploy_button.modulate = Color("ffe194") if battle.spins_left == 0 and battle.can_deploy() else Color.WHITE
	var terminal := battle.phase == Battle.Phase.VICTORY or battle.phase == Battle.Phase.DEFEAT
	spin_button.visible = not terminal
	deploy_button.visible = not terminal
	match battle.phase:
		Battle.Phase.PREP: phase_label.text = "DỰNG ĐỘI HÌNH · Không giao chiến"
		Battle.Phase.SPINNING, Battle.Phase.HIGHLIGHT: phase_label.text = "DỰNG ĐỘI HÌNH · Đang giải lượt quay"
		Battle.Phase.BATTLE: phase_label.text = "GIAO CHIẾN · Đã khóa quay"
		Battle.Phase.TRANSITION: phase_label.text = "QUA MÀN · Hồi đầy toàn đội"
		Battle.Phase.VICTORY: phase_label.text = "Đã hoàn thành cả 4 màn"
		Battle.Phase.DEFEAT: phase_label.text = "Hết HP người chơi"

func _handle_events() -> void:
	for event in battle.take_events():
		match event.type:
			"result": _show_result()
			"battle":
				_clear_children(lines)
				status.text = "Tự động giao chiến · Kỳ Lân hồi 15 HP\nChu Tước thiêu đốt · Không tiếp viện"
			"grant":
				_ensure_unit_views()
				for unit in battle.units:
					if unit.id == event.id:
						var rank_name: String = ["Sơ Cấp", "Linh Thú", "Thần Thú"][unit.stars - 1]
						grant_messages[unit.id] = "%s: %d sao %s" % [Data.BEASTS[unit.kind].name, unit.stars, rank_name]
			"capacity": status.text = "Đội hình đủ 5 ô · Không thể thêm " + Data.BEASTS[event.kind].name
			"prepared":
				if not grant_messages.is_empty():
					status.text = " · ".join(grant_messages.values())
				elif battle.spins_left == 0 and battle.units.is_empty():
					status.text = "Đội trống · XUẤT TRẬN mất 50 HP\nThử lại cùng màn, nhận 3 lượt mới"
				elif battle.wins.is_empty():
					status.text = "Không trúng · Còn %d lượt" % battle.spins_left
			"heal":
				if views.has(event.id):
					_float_text(views[event.id].position, event.amount, true)
			"hit":
				if views.has(event.id):
					views[event.id].hit()
					_float_text(views[event.id].position, event.amount, false)
			"enemy_hit":
				enemy_view.hit()
				_float_text(enemy_view.position, event.amount, false)
				if views.has(event.source):
					views[event.source].attack()
				if event.ranged and views.has(event.source):
					_projectile(views[event.source].position, enemy_view.position)
			"player_hit":
				_float_text(Vector2(160, 85), event.amount, false)
				if ui_flash != null:
					ui_flash.kill()
				player_label.modulate = Color("ff606b")
				ui_flash = create_tween()
				ui_flash.tween_property(player_label, "modulate", Color.WHITE, 0.3)
			"clear": status.text = "Qua màn · Giữ ô, sao, phúc và buff\nHồi đầy cả đội, kể cả quân đã ngã"
			"wave", "retry":
				_clear_children(effects)
				_clear_children(lines)
				_spawn_enemy_view()
				banner.hide()
				status.text = ("Thua trận −50 HP · Thử lại màn %d" % battle.wave if event.type == "retry" else "Màn %d · %s" % [battle.wave, battle.enemy.title]) + "\nĐội hình hồi đầy · 3 lượt mới"
			"victory", "defeat":
				banner.text = "CHIẾN THẮNG\nNiên Thú đã bị hạ!" if event.type == "victory" else "THUA\nHết HP người chơi"
				backdrop.show()
				banner.show()
				restart_button.show()
				restart_button.grab_focus()

func _show_result() -> void:
	for i in 9:
		cells[i].set_symbol(battle.grid[i])
	var messages: Array[String] = []
	var celebrated: Dictionary = {}
	for win in battle.wins:
		var line := Line2D.new()
		line.width = 4.0
		line.default_color = Color(1.0, 0.9, 0.55, 0.8)
		for index in Slots.PATHS[win.line]:
			line.add_point(cells[index].position)
			if not celebrated.has(index):
				cells[index].celebrate()
				celebrated[index] = true
		lines.add_child(line)
		messages.append(Slots.LINE_NAMES[win.line])
	if messages.is_empty():
		status.text = "Không trúng · Không gây sát thương."
	else:
		status.text = "Trận pháp: " + " · ".join(messages)
		if battle.last_repaired > 0:
			status.text += " · " + ("Pity" if battle.last_pity else "Hidden luck")

func _float_text(at: Vector2, amount: float, healing: bool) -> void:
	var text := Label.new()
	effects.add_child(text)
	text.text = ("+" if healing else "−") + Actor.number(amount)
	text.position = at + Vector2(visual_rng.randf_range(-44.0, 16.0), visual_rng.randf_range(-42.0, -25.0))
	text.add_theme_font_size_override("font_size", 23)
	text.add_theme_color_override("font_color", Color("6cf3a1") if healing else Color("ff6475"))
	text.add_theme_color_override("font_shadow_color", Color("0c1422"))
	text.add_theme_constant_override("shadow_offset_x", 2)
	text.add_theme_constant_override("shadow_offset_y", 2)
	var tween := text.create_tween().set_parallel(true)
	tween.tween_property(text, "position:y", text.position.y - 38.0, 0.65)
	tween.tween_property(text, "modulate:a", 0.0, 0.65)
	tween.chain().tween_callback(text.queue_free)

func _projectile(from: Vector2, to: Vector2) -> void:
	var bolt := Polygon2D.new()
	bolt.polygon = PackedVector2Array([Vector2(-7, 0), Vector2(0, -5), Vector2(7, 0), Vector2(0, 5)])
	bolt.color = Color("e74c3c")
	bolt.position = from
	effects.add_child(bolt)
	var tween := bolt.create_tween()
	tween.tween_property(bolt, "position", to, 0.16)
	tween.tween_callback(bolt.queue_free)

func _exit_tree() -> void:
	if ui_flash != null:
		ui_flash.kill()
