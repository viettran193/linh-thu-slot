extends Control

const Data = preload("res://scripts/game_data.gd")
const Battle = preload("res://scripts/battle_manager.gd")
const Slots = preload("res://scripts/slot_machine.gd")
const Symbol = preload("res://scripts/symbol_view.gd")
const Art = preload("res://scripts/sprite_assets.gd")
const Palette = preload("res://scripts/festival_palette.gd")
const Actor = preload("res://scripts/actor_view.gd")
const ArenaStats = preload("res://scripts/arena_stats.gd")
const HudPixels = preload("res://scripts/hud_pixels.gd")
const FormPanel = preload("res://scripts/form_panel.gd")
const CellScene = preload("res://scenes/slot_cell.tscn")
const UnitScene = preload("res://scenes/unit.tscn")
const EnemyScene = preload("res://scenes/enemy.tscn")
const STEP := 1.0 / 60.0
const AudioManager = preload("res://scripts/audio_manager.gd")
const GAME_BOUNDS := Rect2(0, 0, 720, 1280)
const UNLOCK_STORAGE_PREFIX := "linh_thu_slot.unlocked_form."
const HUD := Rect2(18, 8, 684, 92)
const ARENA := Rect2(18, 106, 684, 415)
const BENCH := Rect2(18, 525, 684, 105)
const Feedback = preload("res://scripts/drop_feedback.gd")
const MACHINE := Rect2(18, 636, 684, 396)
const RELIC_TRAY := Rect2(18, 1038, 684, 88)
const ACTION_BAR := Rect2(18, 1132, 684, 136)
const FORMATION_POSITIONS := [Vector2(268, 207), Vector2(268, 327), Vector2(268, 447), Vector2(96, 265), Vector2(96, 389)]
const BENCH_POSITIONS := [Vector2(227, 570), Vector2(356, 570), Vector2(485, 570), Vector2(614, 570)]
const ENEMY_POSITION := Vector2(551, 362)

var centers := FORMATION_POSITIONS + BENCH_POSITIONS
var feedback := Feedback.new()
var level_label: Label
var low_odds: Label
var high_odds: Label
var late_odds: Label
var interest_label: Label
var locks := {}
var pool_icons := {}
var exp_bar: ProgressBar
var exp_button: Button
var source_slot := -1
var pointer_id := -2
var press_point := Vector2.ZERO
var dragging := false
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
var wild_button: Button
var deploy_button: Button
var restart_button: Button
var book_button: Button
var fusion_button: Button
var info_button: Button
var form_panel: FormPanel
var result_discoveries: Label
var unlocked_forms: Dictionary = {}
var run_discoveries: Array[String] = []
var status: Label
var wave_label: Label
var player_label: Label
var gold_label: Label
var player_bar: ProgressBar
var phase_label: Label
var roster_label: Label
var banner: Label
var ui_flash: Tween
var backdrop: ColorRect
var hp_fill: StyleBoxFlat
var grant_messages: Dictionary = {}
var evolution_banner: Label
var evolution_tween: Tween
var evolution_queue: Array[String] = []
var relic_count: Label
var relic_slots: Dictionary = {}
var arena_stats: ArenaStats
var inspected_actor: Actor
var touch_inspection := false
var audio := AudioManager.new()
var audio_button: Button
var audio_icon: HudPixels
var locked_reels := 0

func _ready() -> void:
	visual_rng.randomize()
	add_child(audio)
	battle.form_created.connect(_remember_form)
	if OS.has_feature("web"):
		_load_discoveries()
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

func _load_discoveries() -> void:
	var ids := Data.PURE_FORM_IDS.values() + Data.FORMS.keys()
	var raw = JavaScriptBridge.eval("""
		(() => {
			try {
				return JSON.stringify(%s.filter(id => window.localStorage.getItem(%s + id) === "1"));
			} catch {
				return "[]";
			}
		})()
	""" % [JSON.stringify(ids), JSON.stringify(UNLOCK_STORAGE_PREFIX)])
	var stored = JSON.parse_string(str(raw))
	if stored is Array:
		for id in stored:
			if id in ids:
				unlocked_forms[id] = true

func _remember_form(form_id: String) -> void:
	if unlocked_forms.has(form_id):
		return
	unlocked_forms[form_id] = true
	var base = Data.PURE_FORM_IDS.find_key(form_id)
	run_discoveries.append("%s 3 sao" % Data.unit_name(base) if base != null else Data.unit_name(form_id))
	if not OS.has_feature("web"):
		return
	var stored = JavaScriptBridge.eval("""
		(() => {
			try {
				window.localStorage.setItem(%s, "1");
				return true;
			} catch {
				return false;
			}
		})()
	""" % JSON.stringify(UNLOCK_STORAGE_PREFIX + form_id))
	if stored != true:
		push_warning("Không lưu được dạng linh thú vào localStorage.")

func _process(delta: float) -> void:
	if form_panel.visible:
		return
	accumulator += minf(delta, 0.1)
	while accumulator >= STEP:
		accumulator -= STEP
		battle.advance(STEP)
		_handle_events()
	if battle.phase == Battle.Phase.SPINNING:
		var elapsed := Data.SPIN_SECONDS - battle.remaining
		var completed := clampi(floori((elapsed - 0.37) / 0.10) + 1, 0, 2)
		_lock_reels(completed)
		reel_clock -= delta
		if reel_clock <= 0.0:
			reel_clock = 0.065
			var symbols := battle.spin_pool.duplicate()
			if battle.last_spin_wild_level > 0:
				symbols.append(Slots.WILD)
			audio.play("spin_tick")
			for i in cells.size():
				if i % 3 >= locked_reels:
					cells[i].set_symbol(symbols[visual_rng.randi_range(0, symbols.size() - 1)])
	_sync_views()

func _input(event: InputEvent) -> void:
	if ((event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey)
			and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION):
		audio.unlock()
	if arena_stats == null or form_panel.visible or backdrop.visible:
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var mouse := event is InputEventMouseMotion or event is InputEventMouseButton
	if not touch and not mouse:
		return
	var id: int = event.index if touch else -1
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventScreenDrag or event is InputEventMouseMotion:
		if source_slot >= 0 and id == pointer_id:
			if press_point.distance_to(point) > 10 and not dragging:
				dragging = true
				audio.play("drag_pick")
				_inspect(null)
				feedback.actions.clear()
				for target in centers.size():
					feedback.actions.append(battle.drop_action(source_slot, target))
				feedback.price = battle.sell_value(battle.unit_at(source_slot))
				feedback.show()
			feedback.pointer = point
		elif mouse and pointer_id == -2:
			touch_inspection = false
			_inspect(_actor_at(point))
		return
	if mouse and event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if pointer_id != -2 or not (ARENA.has_point(point) or BENCH.has_point(point)):
			return
		pointer_id = id
		press_point = point
		var actor := _actor_at(point)
		if battle.phase == Battle.Phase.PREP:
			for unit in battle.roster():
				if views.get(unit.id) == actor:
					source_slot = unit.slot
					break
	elif pointer_id == id:
		if dragging and not event.canceled:
			if Feedback.SELL.has_point(point):
				if battle.sell(source_slot):
					audio.play("coin_clink")
					status.text = "Đã bán · +%d Vàng" % feedback.price
			else:
				for slot in centers.size():
					if _slot_bounds(slot).has_point(point):
						if battle.drop(source_slot, slot):
							audio.play("drag_drop")
							status.text = "Kéo linh thú từ Hàng chờ lên sân" if battle.units.is_empty() else "Sẵn sàng xuất trận"
						break
		elif not event.canceled and _actor_at(point) != null and not touch:
			audio.play("ui_click")
		elif touch and not event.canceled:
			touch_inspection = true
			var target := _actor_at(point)
			if target != null:
				audio.play("ui_click")
			_inspect(null if target == inspected_actor else target)
		_cancel_drag()
		_remove_consumed_views()
		_handle_events()
		_sync_views()

func _slot_bounds(slot: int) -> Rect2:
	if slot >= Data.BOARD_SIZE:
		return Rect2(centers[slot] - Vector2(54,38), Vector2(108,89))
	return Rect2(centers[slot] + Actor.UNIT_BOUNDS.position, Actor.UNIT_BOUNDS.size)

func _cancel_drag() -> void:
	pointer_id = -2
	source_slot = -1
	dragging = false
	feedback.hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_drag()
	if what == NOTIFICATION_WM_MOUSE_EXIT and arena_stats != null and not touch_inspection:
		_inspect(null)

func _actor_at(point: Vector2) -> Actor:
	if not ARENA.has_point(point) and not BENCH.has_point(point):
		return null
	if enemy_view.inspection_area().has_point(point):
		return enemy_view
	for view in views.values():
		if view.inspection_area().has_point(point):
			return view
	return null

func _inspect(target: Actor) -> void:
	if is_instance_valid(inspected_actor) and inspected_actor != target:
		inspected_actor.set_inspected(false)
	inspected_actor = target
	if inspected_actor != null:
		inspected_actor.set_inspected(true)
	_sync_inspection()

func _sync_inspection() -> void:
	if not is_instance_valid(inspected_actor):
		arena_stats.hide()
		return
	var stats := {"detail": "", "icon": "", "fusion": false}
	if inspected_actor == enemy_view:
		var foe := battle.enemy
		stats.merge({"title": foe.title, "hp": "%s/%s" % [Actor.number(foe.hp), Actor.number(foe.max_hp)],
			"atk": Actor.number(foe.atk), "stars": 3 if foe.boss else 1})
		if foe.affix in ["roar", "cleave"]:
			var progress: int = Data.BOSS_ROAR_EVERY if foe.charging else foe.attack_count % Data.BOSS_ROAR_EVERY
			stats.detail = "%d/%d" % [progress, Data.BOSS_ROAR_EVERY]
			stats.icon = "roar"
			if foe.affix == "roar" and foe.hp < foe.max_hp * Data.ENRAGE_THRESHOLD:
				stats.detail += " · Cuồng"
		elif not foe.affix.is_empty():
			stats.icon = "shield" if foe.affix in ["ward","armor"] else "sword"
			stats.detail = {"quick":"Nhanh", "burst":"Kích thứ 3", "armor":"Giáp", "ward":"Khiên mỗi 4 đòn", "frenzy":"Cuồng dưới 40%"}[foe.affix]
			if foe.shield > 0:
				stats.detail += " +%s" % Actor.number(foe.shield)
	else:
		for unit in battle.roster():
			if views.get(unit.id) != inspected_actor:
				continue
			var atk: float = unit.atk * (1.0 + Data.HOLY_DRAGON_GROWTH * unit.attack_stacks) if unit.kind == "thanh_long" else unit.atk
			stats.merge({"title": Data.unit_name(unit.kind, unit.stars), "hp": "%s/%s" % [Actor.number(unit.hp), Actor.number(unit.max_hp)],
				"atk": Actor.number(atk), "stars": unit.stars})
			stats.fusion = Data.FORMS.has(unit.kind)
			if unit.stars < 3:
				stats.detail = "%d/%d" % [unit.copies, Data.COPIES_PER_TIER]
				stats.icon = "copies"
			elif unit.blessings > 0:
				stats.detail = "+%d" % unit.blessings
				stats.icon = "blessing"
			break
	if stats.has("title"):
		var obstacles: Array[Rect2] = [fusion_button.get_rect(), book_button.get_rect()]
		if inspected_actor != enemy_view:
			obstacles.append(enemy_view.inspection_area())
		for view in views.values():
			if view != inspected_actor:
				obstacles.append(view.inspection_area())
		arena_stats.show_stats(stats, inspected_actor.inspection_area(), GAME_BOUNDS, obstacles)
	else:
		_inspect(null)

func _build_ui() -> void:
	theme = Theme.new()
	theme.default_font_size = 28
	_panel(GAME_BOUNDS, Palette.BACKGROUND, Palette.BACKGROUND)
	var edge := Palette.EDGE
	_panel(HUD, Palette.PANEL, edge)
	_festival_corners(HUD)
	wave_label = _label("", Vector2(32, 30), Vector2(135, 38), 23, Palette.GOLD)
	player_label = _label("", Vector2(171, 19), Vector2(172, 35), 25)
	player_bar = ProgressBar.new()
	player_bar.position = Vector2(171, 59)
	player_bar.size = Vector2(172, 16)
	player_bar.max_value = Data.PLAYER_HP
	player_bar.show_percentage = false
	hp_fill = StyleBoxFlat.new()
	player_bar.add_theme_stylebox_override("fill", hp_fill)
	player_bar.add_theme_stylebox_override("background", Palette.box(Palette.INSET, Palette.EDGE))
	add_child(player_bar)
	var gold_icon := HudPixels.new()
	gold_icon.icon = "gold"
	gold_icon.tint = Palette.GOLD
	gold_icon.pixel = 4.0
	gold_icon.position = Vector2(358, 29)
	gold_icon.size = Vector2(32, 39)
	add_child(gold_icon)
	gold_label = _label("", Vector2(395, 29), Vector2(110, 39), 26, Palette.GOLD)
	gold_label.name = "GoldBalance"
	interest_label = _label("", Vector2(395,65), Vector2(91,26), 18, Palette.GOLD)
	audio_button = _button("", Rect2(514, 10, 88, 88), _cycle_audio)
	audio_button.name = "AudioToggle"
	audio_icon = HudPixels.new()
	audio_button.add_child(audio_icon)
	audio_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	audio_icon.pixel = 4
	audio_icon.tint = Palette.GOLD
	_sync_audio_icon()
	info_button = _button("?", Rect2(608, 10, 88, 88), _open_rules)
	info_button.tooltip_text = "Luật Ngũ Linh và Trận Pháp"
	_panel(ARENA, Palette.ARENA, edge)
	phase_label = _label("", Vector2(31, 110), Vector2(342, 30), 23, Palette.GOLD)
	roster_label = _label("", Vector2(31, 140), Vector2(342, 24), 19, Palette.MUTED)
	_panel(BENCH, Palette.TILE, edge)
	_label("Hàng chờ", Vector2(36, 549), Vector2(135, 38), 24, Palette.GOLD)
	for slot in range(Data.BOARD_SIZE, centers.size()):
		_panel(_slot_bounds(slot), Palette.INSET, edge)
	feedback.centers = centers
	feedback.z_index = 8
	add_child(feedback)
	feedback.hide()
	level_label = _label("", Vector2(389, 216), Vector2(64, 38), 20, Palette.GOLD)
	for x in [461, 562, 577]:
		var star := HudPixels.new()
		star.icon = "star"
		star.tint = Palette.GOLD
		star.position = Vector2(x, 216)
		star.size = Vector2(18, 38)
		add_child(star)
	low_odds = _label("", Vector2(482, 216), Vector2(65, 38), 20, Palette.GOLD)
	high_odds = _label("", Vector2(601, 216), Vector2(68, 38), 20, Palette.GOLD)
	late_odds = _label("", Vector2(389,266), Vector2(300,28), 17, Palette.GOLD)
	for slot in Data.BOARD_SIZE:
		if Data.SLOT_LEVEL[slot] == 1:
			continue
		var lock := HudPixels.new()
		lock.icon = "lock"
		lock.position = centers[slot] - Vector2(15,22)
		lock.size = Vector2(30,30)
		lock.tint = Palette.MUTED.darkened(0.35)
		add_child(lock)
		var tag := _label("Lv %d" % Data.SLOT_LEVEL[slot], centers[slot] - Vector2(21,-7), Vector2(48,24), 16, Palette.MUTED)
		locks[slot] = [lock,tag]
	exp_bar = ProgressBar.new()
	exp_bar.add_theme_stylebox_override("background", Palette.box(Palette.INSET, Palette.EDGE))
	exp_bar.add_theme_stylebox_override("fill", Palette.box(Palette.GOLD, Palette.GOLD))
	exp_bar.show_percentage = false
	exp_bar.position = Vector2(389, 254)
	exp_bar.size = Vector2(292, 9)
	exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(exp_bar)
	for center in FORMATION_POSITIONS:
		var marker := Line2D.new()
		for vertex in 33:
			marker.add_point(center + Vector2.from_angle(TAU * vertex / 32.0) * 43)
		marker.width = 1.0
		marker.default_color = Palette.EDGE
		add_child(marker)
	actors = Node2D.new()
	actors.z_index = 5
	add_child(actors)
	effects = Node2D.new()
	add_child(effects)
	evolution_banner = _label("", Vector2(26, 110), Vector2(350, 56), 23, Color("ffe29b"))
	evolution_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	evolution_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	evolution_banner.z_index = 6
	var notice := StyleBoxFlat.new()
	notice.bg_color = Palette.SHADE
	notice.border_color = Color("bd9255")
	notice.set_border_width_all(2)
	notice.set_corner_radius_all(8)
	evolution_banner.add_theme_stylebox_override("normal", notice)
	evolution_banner.hide()
	_panel(MACHINE, Palette.PANEL, edge)
	for i in Data.BEAST_KEYS.size():
		var kind: String = Data.BEAST_KEYS[i]
		var dot := _panel(Rect2(476,676+i*23,12,12), Symbol.COLORS[kind], Palette.EDGE)
		pool_icons[kind] = dot
	for i in 9:
		var cell := CellScene.instantiate()
		add_child(cell)
		cell.position = Vector2(126 + (i % 3) * 140, 695 + (i / 3) * 96)
		cells.append(cell)
	lines = Node2D.new()
	add_child(lines)
	var badge_titles := ["THIÊN\n+50% ATK", "NHÂN\n2 bản sao", "ĐỊA\n+50% HP"]
	for row in 3:
		var top := 695 + row * 96 - 34
		_panel(Rect2(511, top, 166, 68), Palette.TILE, edge)
		var badge := _label(badge_titles[row], Vector2(511, top), Vector2(166, 68), 22, Palette.GOLD)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wild_button = _button("", Rect2(511, 938, 166, 88), _open_wild)
	wild_button.add_theme_font_size_override("font_size", 18)
	status = _label("10 Vàng mỗi lượt quay", Vector2(34, 944), Vector2(454, 76), 21, Palette.INK)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.max_lines_visible = 3
	_build_relic_tray(edge)
	_panel(ACTION_BAR, Palette.PANEL, edge)
	_festival_corners(ACTION_BAR)
	spin_button = _button("", Rect2(28, 1146, 241, 108), _spin)
	spin_button.name = "SpinButton"
	spin_button.add_theme_font_size_override("font_size", 24)
	exp_button = _button("EXP +%d\n%d VÀNG" % [Data.BUY_EXP, Data.EXP_COST], Rect2(277, 1146, 165, 108), _buy_exp)
	exp_button.add_theme_font_size_override("font_size", 23)
	deploy_button = _button("XUẤT TRẬN", Rect2(450, 1146, 242, 108), _deploy)
	deploy_button.name = "DeployButton"
	deploy_button.add_theme_font_size_override("font_size", 30)
	backdrop = ColorRect.new()
	backdrop.color = Palette.SHADE
	backdrop.size = Vector2(720, 1280)
	backdrop.z_index = 20
	add_child(backdrop)
	backdrop.hide()
	banner = _label("", Vector2(24, 390), Vector2(672, 170), 48, Color("f4d79b"))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.z_index = 21
	banner.hide()
	restart_button = _button("CHƠI LẠI", Rect2(28, 1146, 664, 108), _restart)
	restart_button.name = "RestartButton"
	restart_button.add_theme_font_size_override("font_size", 36)
	restart_button.z_index = 22
	restart_button.hide()
	result_discoveries = _label("", Vector2(70, 610), Vector2(580, 240), 30, Color("f4d79b"))
	result_discoveries.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_discoveries.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_discoveries.z_index = 21
	result_discoveries.hide()
	book_button = _button("", Rect2(545, 120, 142, 88), _open_book)
	book_button.add_theme_font_size_override("font_size", 22)
	book_button.z_index = 22
	fusion_button = _button("DUNG HỢP", Rect2(389, 120, 142, 88), _open_fusion)
	fusion_button.add_theme_font_size_override("font_size", 21)
	form_panel = FormPanel.new()
	add_child(form_panel)
	form_panel.button_clicked.connect(audio.play.bind("ui_click"))
	form_panel.fuse_requested.connect(_fuse)
	form_panel.relic_requested.connect(_choose_relic)
	form_panel.wild_requested.connect(_choose_wild)
	arena_stats = ArenaStats.new()
	add_child(arena_stats)
	form_panel.visibility_changed.connect(func() -> void:
		if form_panel.visible:
			_cancel_drag()
			_inspect(null))

func _build_relic_tray(edge: Color) -> void:
	_panel(RELIC_TRAY, Palette.PANEL, edge)
	relic_count = _label("", Vector2(36, 1052), Vector2(210, 34), 22, Palette.GOLD)
	relic_count.name = "RelicCount"
	_label("Tối đa %d mỗi ván" % Data.MAX_RELICS, Vector2(36, 1085), Vector2(300, 24), 18, Palette.MUTED)
	var index := 0
	for id in Data.RELICS:
		var left := 238 + index * 91
		var slot := _panel(Rect2(left, 1052, 86, 60), Palette.INSET, edge)
		slot.name = "RelicSlot%d" % (index + 1)
		var plate: StyleBoxFlat = slot.get_theme_stylebox("panel")
		var icon := Symbol.new()
		add_child(icon)
		icon.position = Vector2(left + 43, 1069)
		icon.scale = Vector2.ONE * 0.38
		icon.set_symbol(id)
		var title := _label(Data.RELICS[id].name, Vector2(left, 1084), Vector2(86, 25), 13)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		relic_slots[id] = {"plate": plate, "title": title, "icon": icon}
		index += 1

func _sync_relic_tray() -> void:
	relic_count.text = "Pháp Bảo %d/%d" % [battle.relics.size(), Data.RELICS.size()]
	for id in relic_slots:
		var active: bool = id in battle.relics
		var entry: Dictionary = relic_slots[id]
		entry.plate.bg_color = Color("65401f") if active else Palette.INSET
		entry.plate.border_color = Palette.GOLD if active else Palette.EDGE
		entry.title.modulate = Palette.GOLD if active else Palette.MUTED
		entry.icon.modulate = Color.WHITE if active else Color(0.58, 0.62, 0.68)

func _panel(rect: Rect2, fill: Color, border: Color) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Palette.box(fill, border))
	add_child(panel)
	return panel

func _festival_corners(rect: Rect2) -> void:
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	for corner in corners:
		var line := Line2D.new()
		line.position = rect.get_center() + corner * (rect.size * 0.5 - Vector2(5, 5))
		line.scale = -corner
		line.points = PackedVector2Array([Vector2(0, 17), Vector2(0, 0), Vector2(17, 0), Vector2(17, 4), Vector2(4, 4), Vector2(4, 17)])
		line.default_color = Palette.GOLD
		line.width = 1.5
		add_child(line)

func _label(text: String, at: Vector2, extent: Vector2, font_size: int, color: Color = Palette.INK) -> Label:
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
	button.pressed.connect(audio.play.bind("ui_click"))
	Palette.apply_button(button)
	add_child(button)
	return button

func _cycle_audio() -> void:
	audio.cycle_mode()
	_sync_audio_icon()

func _sync_audio_icon() -> void:
	audio_icon.icon = ["sound_all", "sound_effects", "sound_off"][audio.mode]
	audio_icon.queue_redraw()
	var label: String = ["Nhạc và hiệu ứng", "Chỉ hiệu ứng", "Tắt âm"][audio.mode]
	audio_button.tooltip_text = "Âm thanh · " + label

func _lock_reels(count: int) -> void:
	while locked_reels < count:
		for row in 3:
			var i := row * 3 + locked_reels
			cells[i].set_symbol(battle.grid[i])
		locked_reels += 1
		audio.play("reel_stop", 0.94 + 0.05 * locked_reels)

func _spin() -> void:
	var free_spin := battle.emergency_available()
	var was_blessing_spin := battle.blessing_spin
	if dragging or not battle.request_spin():
		return
	if battle.blessing_spin and not was_blessing_spin:
		audio.play("jackpot_roll")
	_inspect(null)
	_clear_children(lines)
	grant_messages.clear()
	locked_reels = 0
	reel_clock = 0.0
	status.text = "Đang quay cứu trợ…" if free_spin else "Đang quay…"
	_sync_views()

func _buy_exp() -> void:
	battle.buy_exp()
	_sync_views()

func _open_wild() -> void:
	if not wild_button.disabled:
		form_panel.open_wild(battle.wild_level)

func _choose_wild(level: int) -> void:
	if not battle.select_wild_level(level):
		return
	audio.play("linh_chau_tick", 1.0 + level * 0.045)
	form_panel.hide()
	status.text = "Linh Châu đã tắt" if level == 0 else "Linh Châu · Mất %s HP mỗi lượt quay" % Actor.number(battle.wild_hp_cost())
	_sync_views()

func _deploy() -> void:
	if not dragging and battle.request_deploy():
		_inspect(null)
		_handle_events()
		_sync_views()

func _open_book() -> void:
	if not book_button.disabled:
		if OS.has_feature("web"):
			_load_discoveries()
		_sync_views()
		form_panel.open_book(unlocked_forms)

func _open_rules() -> void:
	if not info_button.disabled:
		var buffs: Array[String] = []
		for unit in battle.roster():
			if Data.BEASTS.has(unit.kind):
				buffs.append("%s · +%d%% ATK / +%d%% HP" % [Data.unit_name(unit.kind, unit.stars), roundi((unit.atk_factor - 1.0) * 100), roundi((unit.hp_factor - 1.0) * 100)])
		form_panel.open_rules(battle.wild_level, buffs)

func _open_fusion() -> void:
	if not fusion_button.disabled:
		form_panel.open_fusion(battle)

func _fuse(ids: Array[int]) -> void:
	if battle.fuse(ids):
		form_panel.hide()
		_handle_events()
		_sync_views()

func _choose_relic(id: String) -> void:
	if battle.choose_relic(id):
		form_panel.hide()
		status.text = "Đã nhận %s · Sang màn %d" % [Data.RELICS[id].name, battle.wave + 1]
		_sync_views()

func _restart() -> void:
	battle.restart()
	audio.set_boss_mood(false)
	run_discoveries.clear()
	accumulator = 0.0
	reel_clock = 0.0
	if ui_flash != null:
		ui_flash.kill()
	player_label.modulate = Color.WHITE
	_reset_views()
	status.text = "%d Vàng mỗi lượt quay" % Data.SPIN_COST

func _clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _reset_views() -> void:
	locked_reels = 0
	_cancel_drag()
	_inspect(null)
	touch_inspection = false
	_clear_children(actors)
	_clear_children(effects)
	_clear_children(lines)
	if evolution_tween != null:
		evolution_tween.kill()
	evolution_queue.clear()
	evolution_banner.hide()
	phase_label.show()
	roster_label.show()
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
	result_discoveries.hide()
	form_panel.hide()
	restart_button.hide()
	_sync_views()

func _spawn_enemy_view() -> void:
	if is_instance_valid(enemy_view):
		if inspected_actor == enemy_view:
			_inspect(null)
		if enemy_view.get_parent() != null:
			enemy_view.get_parent().remove_child(enemy_view)
			enemy_view.queue_free()
	enemy_view = EnemyScene.instantiate()
	actors.add_child(enemy_view)
	enemy_view.position = ENEMY_POSITION
	var entry: Dictionary = Data.WAVES[battle.wave - 1]
	enemy_view.setup_enemy(entry.sprite, entry.scale, Color(entry.tint))

func _ensure_unit_views() -> void:
	for unit in battle.roster():
		if not views.has(unit.id):
			var view: Actor = UnitScene.instantiate()
			actors.add_child(view)
			view.setup_beast(unit.kind)
			views[unit.id] = view
		var view: Actor = views[unit.id]
		var lifted := dragging and source_slot == unit.slot
		view.position = feedback.pointer - Vector2(0, 16) if lifted else centers[unit.slot]
		view.scale = Vector2.ONE * (1.12 if lifted else (0.71 if unit.slot >= Data.BOARD_SIZE else 1.0))
		view.z_index = 6 if lifted else 0
		view.update_unit(unit)

func _remove_consumed_views() -> void:
	var active: Dictionary = {}
	for unit in battle.roster():
		active[unit.id] = true
	for id in views.keys():
		if active.has(id):
			continue
		var view: Actor = views[id]
		actors.remove_child(view)
		view.queue_free()
		views.erase(id)

func _sync_views() -> void:
	_ensure_unit_views()
	enemy_view.update_health(battle.enemy.hp, battle.enemy.max_hp)
	if arena_stats.visible:
		_sync_inspection()
	wave_label.text = "WAVE %d/%d" % [battle.wave, Data.WAVES.size()]
	var hp := clampf(battle.player_hp, 0.0, Data.PLAYER_HP)
	player_label.text = "HP  %s/%d" % [Actor.number(hp), Data.PLAYER_HP]
	gold_label.text = str(battle.gold)
	interest_label.text = "Lãi +%d" % battle.interest()
	for slot in locks:
		for item in locks[slot]:
			item.visible = not battle.slot_open(slot)
	var pool := battle.eligible_lineages()
	for kind in pool_icons:
		pool_icons[kind].modulate = Color.WHITE if kind in pool else Color(0.3,0.3,0.3)
	var three: int = Data.THREE_STAR_ODDS[battle.level - 1]
	late_odds.text = "Phúc · đủ bốn hệ" if pool.is_empty() else ("3 sao · %d%%" % three if three else "")
	var odds: int = Data.TWO_STAR_ODDS[battle.level - 1]
	level_label.text = "LV %d" % battle.level
	low_odds.text = "%d%%" % (100 - odds - three)
	high_odds.text = "%d%%" % odds
	var floor_exp: int = Data.LEVEL_EXP[battle.level - 1]
	var ceiling_exp: int = Data.LEVEL_EXP[mini(battle.level, Data.LEVEL_EXP.size()-1)]
	exp_bar.max_value = maxi(1, ceiling_exp - floor_exp)
	exp_bar.value = battle.experience - floor_exp if ceiling_exp > floor_exp else 1
	exp_button.disabled = not battle.can_buy_exp() or dragging
	exp_button.visible = not backdrop.visible
	player_bar.value = hp
	hp_fill.bg_color = Color("58d68d") if hp > Data.PLAYER_HP * 0.5 else (Color("f4d03f") if hp > Data.PLAYER_HP * 0.25 else Color("ec5665"))
	roster_label.text = "Hồi %d · Đội hình %d/%d" % [ceili(battle.wave/7.0), battle.units.size(), battle.board_capacity()]
	_sync_relic_tray()
	spin_button.text = "QUAY CỨU TRỢ" if battle.phase == Battle.Phase.PREP and battle.emergency_available() else "QUAY · %d VÀNG" % Data.SPIN_COST
	spin_button.disabled = dragging or not battle.can_spin()
	wild_button.text = "LINH CHÂU\nTẮT" if battle.wild_level == 0 else "LINH CHÂU\n%d%%/Ô · −%s HP" % [100 * Data.WILD_ODDS[battle.wild_level], Actor.number(battle.wild_hp_cost())]
	if battle.phase == Battle.Phase.PREP and battle.gold >= Data.SPIN_COST and hp <= battle.wild_hp_cost():
		wild_button.text = "LINH CHÂU\nHP THẤP"
	wild_button.disabled = battle.phase != Battle.Phase.PREP
	deploy_button.disabled = dragging or not battle.can_deploy()
	deploy_button.modulate = Color("ffe194") if not battle.can_spin() and battle.can_deploy() else Color.WHITE
	var terminal := battle.phase == Battle.Phase.VICTORY or battle.phase == Battle.Phase.DEFEAT
	spin_button.visible = not terminal
	deploy_button.visible = not terminal
	fusion_button.visible = not terminal
	fusion_button.text = "DUNG HỢP" if battle.fusion_unlocked else "DUNG HỢP\nCẦN 3 SAO"
	fusion_button.disabled = battle.phase != Battle.Phase.PREP or dragging
	book_button.text = "ĐỒ GIÁM\n%d/11" % unlocked_forms.size()
	book_button.disabled = battle.phase != Battle.Phase.PREP and not terminal
	info_button.disabled = battle.phase != Battle.Phase.PREP or terminal
	match battle.phase:
		Battle.Phase.PREP: phase_label.text = "DỰNG ĐỘI HÌNH"
		Battle.Phase.SPINNING, Battle.Phase.HIGHLIGHT: phase_label.text = "ĐANG GIẢI LƯỢT QUAY"
		Battle.Phase.BATTLE: phase_label.text = "GIAO CHIẾN"
		Battle.Phase.TRANSITION: phase_label.text = "HỒI ĐẦY TOÀN ĐỘI"
		Battle.Phase.RELIC_REWARD: phase_label.text = "CHỌN PHÁP BẢO"
		Battle.Phase.VICTORY: phase_label.text = "Đã hoàn thành cả 21 màn"
		Battle.Phase.DEFEAT: phase_label.text = "Hết HP người chơi"

func _handle_events() -> void:
	var cues := {}
	for event in battle.take_events():
		# Simultaneous paylines and area hits share a cue, preserving the melody.
		match event.type:
			"level_up": cues["level_up"] = true
			"rolled_two", "rolled_three": cues["jackpot_roll"] = true
			"blessed":
				cues["coin_clink"] = true
				cues["jackpot_roll"] = true
			"evolution", "fusion": cues["fusion_fanfare"] = true
			"overflow": cues["coin_clink"] = true
			"unit_ko": cues["unit_ko"] = true
			"enemy_hit", "hit": cues["hit"] = true
			"boss_burst", "boss_ward", "boss_roar": cues["boss_roar"] = true
			"clear", "relic_reward", "victory":
				cues["unit_ko"] = true
				cues["coin_clink"] = true
				cues["victory"] = true
				audio.set_boss_mood(false)
			"retry", "defeat":
				cues["defeat"] = true
				if event.type == "defeat":
					audio.set_boss_mood(false)
			"wave": audio.set_boss_mood(battle.enemy.boss)
		match event.type:
			"result": _show_result()
			"battle":
				_clear_children(lines)
				status.text = "Tự động giao chiến · Không tiếp viện"
			"grant":
				_ensure_unit_views()
				for unit in battle.roster():
					if unit.id == event.id:
						var rank_name: String = ["Con Giáp", "Tứ Linh", "Thần Thú"][unit.stars - 1]
						grant_messages[unit.id] = "%s: %d sao %s" % [Data.unit_name(unit.kind, unit.stars), unit.stars, rank_name]
			"evolution": _play_evolution(event.kind, event.slot, event.stars)
			"slot_unlock":
				_sparkle(centers[event.slot])
			"blessed": grant_messages[event.kind] = "%s +1 phúc" % Data.unit_name(event.kind)
			"rolled_two":
				_ensure_unit_views()
				if not views.has(event.id):
					continue
				_sparkle(views[event.id].position)
			"overflow": grant_messages["overflow"] = "Hết ô · +%d Vàng" % event.gold
			"capacity": status.text = "Đội hình đủ 5 ô · Không thể thêm " + Data.unit_name(event.kind, 1)
			"fusion":
				_remove_consumed_views()
				_ensure_unit_views()
				status.text = "Đã dung hợp %s!" % Data.unit_name(event.kind)
				_play_beam(views[event.id].position)
				if event.kind == Data.ANCIENT:
					_ancient_flash(views[event.id].position)
			"prepared":
				if battle.units.is_empty() and not battle.bench.is_empty():
					status.text = "Kéo linh thú từ Hàng chờ lên sân"
				elif not grant_messages.is_empty():
					status.text = " · ".join(grant_messages.values())
				elif battle.gold < Data.SPIN_COST and battle.units.is_empty():
					status.text = "Đội trống · Có lượt quay cứu trợ" if battle.emergency_available() else "Đội trống · XUẤT TRẬN để thử lại, mất tối đa 50 HP"
				elif battle.wins.is_empty():
					status.text = "Không trúng"
				if event.bonus_copy:
					status.text += "\nTrận Đồ đã dùng cho đường thắng đầu tiên"
			"heal":
				if views.has(event.id):
					_float_text(views[event.id].position, event.amount, true)
			"revive":
				status.text = "Niết Bàn Phụng tái sinh!"
				if views.has(event.id):
					_float_text(views[event.id].position, event.amount, true)
			"hit":
				if views.has(event.id):
					views[event.id].hit()
					_float_text(views[event.id].position, event.amount, false)
			"enemy_attack":
				enemy_view.attack()
			"boss_charge":
				enemy_view.charge_roar()
				status.text = "%s đang tụ lực gầm!" % battle.enemy.title
			"boss_roar":
				enemy_view.attack()
				_play_roar()
				status.text = "%s gầm · 60%% ATK lên cả đội" % battle.enemy.title
			"enemy_hit":
				enemy_view.hit()
				_float_text(enemy_view.position, event.amount, false)
				if views.has(event.source):
					views[event.source].attack()
				if event.ranged and views.has(event.source):
					_projectile(views[event.source].position, enemy_view.position)
			"player_heal": _float_text(Vector2(368,46), event.amount, true)
			"player_hit":
				_float_text(Vector2(368, 46), event.amount, false)
				if ui_flash != null:
					ui_flash.kill()
				player_label.modulate = Color("ff606b")
				ui_flash = create_tween()
				ui_flash.tween_property(player_label, "modulate", Color.WHITE, 0.3)
			"clear": status.text = "Qua màn · +%d Vàng\nHồi đầy cả đội" % int(event.gold)
			"relic_reward": form_panel.open_relic_reward(battle.wave, battle.available_relics(), event.gold, event.bonus)
			"wave", "retry":
				_clear_children(effects)
				_clear_children(lines)
				_spawn_enemy_view()
				banner.hide()
				status.text = ("Thử lại màn %d · Đội hình hồi đầy" % battle.wave if event.type == "retry" else "Màn %d · %s\nĐội hình hồi đầy" % [battle.wave, battle.enemy.title])
			"victory", "defeat":
				_inspect(null)
				banner.text = "CHIẾN THẮNG\nNiên Thú đã bị hạ!" if event.type == "victory" else "THUA\nHết HP người chơi"
				backdrop.show()
				banner.show()
				result_discoveries.text = "%d/11 Đồ Giám" % unlocked_forms.size()
				if not run_discoveries.is_empty():
					result_discoveries.text = "Đã khai mở\n" + ", ".join(run_discoveries) + "\n" + result_discoveries.text
				if event.type == "victory":
					result_discoveries.text = "+%d Vàng\n" % int(event.gold) + result_discoveries.text
				result_discoveries.show()
				restart_button.show()
				restart_button.grab_focus()

	for cue in cues:
		audio.play(cue)

func _show_result() -> void:
	_lock_reels(3)
	if not battle.wins.is_empty():
		audio.play("match_chime")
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
	text.z_index = 7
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

func _ancient_flash(at: Vector2) -> void:
	var radiance := ColorRect.new()
	radiance.size = Vector2(720, 1280)
	radiance.color = Color(1.0, 0.77, 0.29, 0.45)
	radiance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radiance.z_index = 10
	effects.add_child(radiance)
	for radius in [100.0, 175.0, 280.0, 440.0]:
		var ring := Line2D.new()
		ring.position = at
		ring.width = 4.0
		ring.default_color = Color("ffe9a4")
		for index in 65:
			ring.add_point(Vector2.from_angle(TAU * index / 64.0) * radius)
		radiance.add_child(ring)
	var tween := radiance.create_tween()
	tween.tween_property(radiance, "modulate:a", 0.0, 1.2)
	tween.tween_callback(radiance.queue_free)

func _play_evolution(kind: String, slot: int, stars: int) -> void:
	_play_beam(centers[slot])
	evolution_queue.append("%s %d★ - ĐỘ KIẾP!" % [Data.unit_name(kind), stars])
	if not evolution_banner.visible:
		_show_next_evolution()

func _sparkle(at: Vector2) -> void:
	for i in 5:
		var spark := Polygon2D.new()
		spark.polygon = PackedVector2Array([Vector2(0,-7), Vector2(3,0), Vector2(0,7), Vector2(-3,0)])
		spark.color = Palette.GOLD
		var ray := Vector2.from_angle(TAU * i / 5.0)
		spark.position = at + ray * 18
		effects.add_child(spark)
		var tween := spark.create_tween().set_parallel()
		tween.tween_property(spark, "position", at + ray * 46, 0.35)
		tween.tween_property(spark, "modulate:a", 0.0, 0.35)
		tween.chain().tween_callback(spark.queue_free)

func _play_beam(at: Vector2) -> void:
	var beam := Node2D.new()
	beam.name = "EvolutionBeam"
	beam.position = at
	beam.z_index = 4
	effects.add_child(beam, true)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var height := beam.position.y - ARENA.position.y - 4.0
	for layer in 3:
		var column := Polygon2D.new()
		var width := 37.0 - layer * 10.0
		column.polygon = PackedVector2Array([Vector2(-width * 0.65, -height), Vector2(width * 0.65, -height),
			Vector2(width, 21.0), Vector2(0, 37.0), Vector2(-width, 21.0)])
		column.color = Color(1.0, 0.75 + layer * 0.1, 0.28 + layer * 0.18, 0.055 + layer * 0.045)
		column.material = additive
		beam.add_child(column)
	beam.scale.x = 0.18
	var flash := beam.create_tween()
	flash.tween_property(beam, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash.tween_property(beam, "modulate:a", 0.0, 0.8).set_delay(0.12)
	flash.tween_callback(beam.queue_free)

func _play_roar() -> void:
	var ring := Line2D.new()
	ring.position = enemy_view.position
	ring.width = 3.0
	ring.closed = true
	ring.default_color = Color("ffc676")
	for index in 48:
		ring.add_point(Vector2.from_angle(TAU * index / 48.0) * 42.0)
	effects.add_child(ring)
	var wave_tween := ring.create_tween()
	wave_tween.tween_property(ring, "scale", Vector2.ONE * 5.0, 0.36).set_trans(Tween.TRANS_CUBIC)
	wave_tween.parallel().tween_property(ring, "modulate:a", 0.0, 0.36)
	wave_tween.tween_callback(ring.queue_free)

func _show_next_evolution() -> void:
	if evolution_queue.is_empty():
		evolution_banner.hide()
		phase_label.show()
		roster_label.show()
		return
	phase_label.hide()
	roster_label.hide()
	evolution_banner.text = evolution_queue.pop_front()
	evolution_banner.modulate.a = 1.0
	evolution_banner.show()
	evolution_tween = create_tween()
	evolution_tween.tween_property(evolution_banner, "modulate:a", 0.0, 0.25).set_delay(0.85)
	evolution_tween.tween_callback(_show_next_evolution)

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
	if evolution_tween != null:
		evolution_tween.kill()
