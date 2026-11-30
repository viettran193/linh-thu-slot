extends Control

const Slot = preload("res://slot_machine.gd")
const Combat = preload("res://combat.gd")
const Relics = preload("res://relics.gd")
const EnemyPortrait = preload("res://enemy_portrait.gd")
const SaveSystem = preload("res://save_system.gd")
const START_COINS := 1000
const PRICE := 10
const DEFEAT_COST := 50
const UPGRADE_PRICE := 75
const SAMPLE := 100000
const REEL_STOPS := [6, 9, 12]
const INKS := [Color("68e0b5"), Color("89c6f9"), Color("ffaa77"), Color("f3aed5"), Color("d5bdff")]
# Original vector fallbacks for Web builds without an emoji font.
const GLYPH_ART := [
	'<path d="M7 38c15 8 26 2 24-8-2-7-16-4-16-13 0-6 7-8 11-6l7-5 1 8 10 5-4 8-11-2c13 15-1 25-17 21z"/><circle cx="33" cy="18" r="2" fill="#162239"/>',
	'<path d="M10 23 4 17l6-4 8 7m6 16-4 9h8l3-9m7-4 5 7h-8l-3-5"/><circle cx="41" cy="22" r="6"/><ellipse cx="24" cy="26" rx="17" ry="12"/><path d="m10 27 9-8 11 1 7 8-9 7-10-2z" fill="#162239" opacity=".4"/>',
	'<path d="M26 4c3 10-1 13-2 20 6-3 9-6 9-10 7 7 11 13 9 21-2 8-8 13-16 13S9 42 9 33c0-7 5-13 7-15 0 6 2 7 3 8 0-8 7-15 7-22z"/><path d="M27 28c1 6 7 7 7 13a8 8 0 0 1-16 0c0-5 4-7 9-13z" fill="#ffe2ab"/>',
	'<path d="M10 43c4-9 2-16 8-23l-3-9 9 4L35 5l-3 12 12 13-5 7-11-5-5 13z"/><circle cx="31" cy="23" r="2" fill="#162239"/><path d="M21 16C8 17 5 29 9 36l11-14z" fill="#fff" opacity=".45"/>',
	'<circle cx="25" cy="22" r="17"/><path d="M14 39h22l5 7H9z"/><path d="m25 9 2 9 9 4-9 3-2 9-4-9-8-3 8-4z" fill="#fff" opacity=".8"/>',
]

var rng := RandomNumberGenerator.new()
var reward_rng := RandomNumberGenerator.new()
var relics := Relics.new()
var combat := Combat.new(relics)
var coins := START_COINS
var spins := 0
var wins := 0
var streak := 0
var debt := 0.0
var spinning := false
var comparing := false
var battle_pending := false
var save_system := SaveSystem.new()
var saved_progress: Dictionary = {}
var slot_tiles: Array[PanelContainer] = []
var slot_icons: Array[Label] = []
var slot_art: Array[TextureRect] = []
var fallback_icons: Array[Texture2D] = []
var reel_faces: Array[Control] = []
var comparison_lines: Array[Label] = []
var board: GridContainer
var overlay: Control
var active_paths: Array[Vector2i] = []
var spin_button: Button
var restart_button: Button
var balance: Label
var slot_status: Label
var enemy_title: Label
var enemy_bar: ProgressBar
var enemy_health: Label
var battle_status: Label
var roster_title: Label
var roster_cards: Array[PanelContainer] = []
var roster_labels: Array[Label] = []
var roster_ids: PackedInt64Array
var roster_style: StyleBoxFlat
var absorb_style: StyleBoxFlat
var absorb_target := -1
var tapped_ally := -1
var pressed_ally := -1
var press_position := Vector2.ZERO
var drag_source := -1
var stats: Label
var wild_control: SpinBox
var luck_control: CheckButton
var compare_button: Button
var compare_status: Label
var battle_timer: Timer
var finishing_skill := false
var deferred_boss_victory: Dictionary = {}
var scroll: ScrollContainer
var portrait: EnemyPortrait
var relic_badges: RichTextLabel
var reward_screen: ColorRect
var reward_cards: VBoxContainer
var upgrade_screen: ColorRect
var upgrade_summary: Label
var upgrade_buttons: Array[Button] = []
var next_wave_button: Button
var promotion_screen: ColorRect
var promotion_title: Label
var promotion_buttons: Array[Button] = []
var start_screen: ColorRect
var saved_summary: Label
var continue_button: Button
var boss_banner: Label
var flash: ColorRect
var entrance: Tween
var shake: Tween
var normal_hp_fill: StyleBoxFlat
var boss_hp_fill: StyleBoxFlat


func _ready() -> void:
	rng.randomize()
	reward_rng.randomize()
	_build_ui()
	battle_timer = Timer.new()
	battle_timer.wait_time = Combat.TURN_INTERVAL
	battle_timer.timeout.connect(_combat_step)
	add_child(battle_timer)
	battle_timer.start()
	saved_progress = save_system.load()
	if not saved_progress.is_empty():
		saved_summary.text = "Wave %d  ·  %s xu" % [int(saved_progress.wave), _group(int(saved_progress.coins))]
		start_screen.show()
		continue_button.grab_focus()
	_refresh()


func _build_ui() -> void:
	theme = Theme.new()
	theme.default_font_size = 16
	for i in range(GLYPH_ART.size()):
		var color: Color = INKS[i]
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="52" height="52" fill="#%s">%s</svg>' % [
			color.to_html(false), GLYPH_ART[i]]
		var image := Image.new()
		image.load_svg_from_string(svg)
		fallback_icons.append(ImageTexture.create_from_image(image))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 12
	scroll.scroll_started.connect(func() -> void: pressed_ally = -1)
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit_scroll)
	_fit_scroll()
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 12)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	_label(column, "Linh Thú Slot", 28)
	relic_badges = RichTextLabel.new()
	relic_badges.fit_content = true
	relic_badges.scroll_active = false
	relic_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relic_badges.add_theme_font_size_override("normal_font_size", 14)
	relic_badges.add_theme_color_override("default_color", Color("ffd17d"))
	column.add_child(relic_badges)
	relic_badges.hide()

	var machine := _card(column)
	balance = _label(machine, "", 17, Color("9aecd1"))
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	frame.custom_minimum_size.y = 162
	machine.add_child(frame)
	board = GridContainer.new()
	board.mouse_filter = Control.MOUSE_FILTER_PASS
	board.columns = 3
	board.add_theme_constant_override("h_separation", 7)
	board.add_theme_constant_override("v_separation", 7)
	frame.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(9):
		var tile := PanelContainer.new()
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.clip_contents = true
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		board.add_child(tile)
		var cell := Control.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(cell)
		var face := Control.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(face)
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var icon := _label(face, "", 30)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var art := TextureRect.new()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		art.offset_left = -21
		art.offset_top = -21
		art.offset_right = 21
		art.offset_bottom = 21
		slot_tiles.append(tile)
		slot_icons.append(icon)
		slot_art.append(art)
		reel_faces.append(face)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_paths)
	board.resized.connect(overlay.queue_redraw)
	_clear_grid()

	spin_button = _button(machine, "QUAY  ·  10 XU", _spin)
	spin_button.custom_minimum_size.y = 56
	restart_button = _button(machine, "Chơi lại với 1.000 xu", _restart)
	slot_status = _label(machine, "Quay để triệu hồi linh thú.")

	var arena := _card(column)
	_label(arena, "CHIẾN TRƯỜNG", 13, Color("68e0b5"))
	enemy_title = _label(arena, "", 22)
	enemy_bar = ProgressBar.new()
	enemy_bar.show_percentage = false
	enemy_bar.custom_minimum_size.y = 10
	enemy_bar.add_theme_stylebox_override("background", _box(Color("293853"), 5))
	normal_hp_fill = _box(Color("ff9a85"), 5)
	boss_hp_fill = _box(Color("e04647"), 5)
	boss_hp_fill.border_color = Color("ffd17d")
	boss_hp_fill.set_border_width_all(2)
	enemy_bar.add_theme_stylebox_override("fill", normal_hp_fill)
	arena.add_child(enemy_bar)
	enemy_health = _label(arena, "", 14, Color("bac9df"))
	portrait = EnemyPortrait.new()
	arena.add_child(portrait)
	_build_roster(arena)
	battle_status = _label(arena, "Đang chờ linh thú xuất trận.", 14, Color("bac9df"))
	var skill_toggle := CheckButton.new()
	skill_toggle.text = "Xem kỹ năng linh thú"
	skill_toggle.custom_minimum_size.y = 50
	arena.add_child(skill_toggle)
	var skill_book := VBoxContainer.new()
	arena.add_child(skill_book)
	skill_book.hide()
	_label(skill_book, "Tự kích hoạt mỗi %d lượt hành động của từng linh thú." % Combat.SKILL_INTERVAL, 14)
	for kind in Combat.ALLY_NAMES.size():
		_label(skill_book, "%s · %s" % [Combat.ALLY_NAMES[kind], Combat.SKILL_NAMES[kind]], 15, INKS[kind])
		_label(skill_book, Combat.SKILL_HINTS[kind], 14, Color("bac9df"))
	skill_toggle.toggled.connect(skill_book.set_visible)

	var lab := _card(column)
	_label(lab, "THỐNG KÊ & CÀI ĐẶT", 13, Color("68e0b5"))
	stats = _label(lab, "", 15)
	var wild_row := HBoxContainer.new()
	lab.add_child(wild_row)
	_label(wild_row, "Tỉ lệ Linh Châu (0–0,05)").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wild_control = SpinBox.new()
	wild_control.min_value = 0.0
	wild_control.max_value = 0.05
	wild_control.step = 0.001
	wild_control.value = 0.02
	wild_control.custom_minimum_size.y = 50
	wild_row.add_child(wild_control)
	luck_control = CheckButton.new()
	luck_control.text = "Bật hidden luck và pity"
	luck_control.custom_minimum_size.y = 50
	luck_control.button_pressed = true
	lab.add_child(luck_control)
	luck_control.toggled.connect(func(_enabled: bool) -> void: _refresh())
	compare_button = _button(lab, "So sánh tỉ lệ thắng · 100.000 lượt", _compare)
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 14)
	lab.add_child(table)
	for title in ["Hidden luck", "Thắng / lượt", "Tỉ lệ"]:
		_label(table, title, 14, Color("bac9df")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for mode in ["Tắt", "Bật"]:
		_label(table, mode)
		comparison_lines.append(_label(table, "—"))
		comparison_lines.append(_label(table, "—"))
	compare_status = _label(lab, "Cùng lưới gốc cho hai chế độ, tính từ wave 2.", 14, Color("bac9df"))
	_build_overlays()


func _fit_scroll() -> void:
	var gutter := maxf(0.0, (size.x - 500.0) / 2.0)
	scroll.offset_left = gutter
	scroll.offset_right = -gutter


func _build_overlays() -> void:
	flash = ColorRect.new()
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1.0, 0.72, 0.34, 0.0)
	add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_banner = _label(self, "NIÊN THÚ XUẤT HIỆN!", 27, Color("ffd17d"))
	boss_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	boss_banner.position.y = 38
	boss_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_banner.add_theme_stylebox_override("normal", _box(Color("672128"), 7))
	boss_banner.hide()

	reward_screen = ColorRect.new()
	reward_cards = _modal_card(reward_screen)
	_label(reward_cards, "NIÊN THÚ ĐÃ BỊ ĐÁNH BẠI", 14, Color("ffd17d"))
	_label(reward_cards, "Chọn một Pháp Bảo", 23)

	upgrade_screen = ColorRect.new()
	var upgrades := _modal_card(upgrade_screen)
	_label(upgrades, "Nâng cấp linh thú", 23)
	upgrade_summary = _label(upgrades, "", 16, Color("ffd17d"))
	_label(upgrades, "Mỗi cấp: +%d HP tối đa, +%d công gốc cho cả loại.\nGiữ lại %d xu cho lượt quay." % [
		Combat.LEVEL_HP, Combat.LEVEL_DAMAGE, PRICE], 14, Color("bac9df"))
	for kind in Combat.ALLY_NAMES.size():
		var button := _button(upgrades, "", _buy_upgrade.bind(kind))
		button.custom_minimum_size.y = 56
		upgrade_buttons.append(button)
	next_wave_button = _button(upgrades, "", _close_upgrades)

	promotion_screen = ColorRect.new()
	var promotions := _modal_card(promotion_screen)
	_label(promotions, "THĂNG HẠNG · CẤP 5", 14, Color("ffd17d"))
	promotion_title = _label(promotions, "", 23)
	_label(promotions, "Chọn một nhánh. Không thể đổi lại.", 14, Color("bac9df"))
	for branch in [1, 2]:
		var button := _button(promotions, "", _choose_promotion.bind(branch))
		button.custom_minimum_size.y = 82
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		promotion_buttons.append(button)

	start_screen = ColorRect.new()
	var start_card := _modal_card(start_screen)
	_label(start_card, "Linh Thú Slot", 24)
	saved_summary = _label(start_card, "", 16, Color("ffd17d"))
	continue_button = _button(start_card, "Tiếp tục", _continue_run)
	_button(start_card, "Chơi mới", _restart)


func _modal_card(shade: ColorRect) -> VBoxContainer:
	shade.color = Color(0.025, 0.035, 0.065, 0.86)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var modal_scroll := ScrollContainer.new()
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	modal_scroll.scroll_deadzone = 12
	shade.add_child(modal_scroll)
	modal_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_scroll.offset_top = 12
	modal_scroll.offset_bottom = -12
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_scroll.add_child(center)
	shade.visibility_changed.connect(func() -> void:
		if shade.visible:
			modal_scroll.scroll_vertical = 0)
	var stack := VBoxContainer.new()
	stack.custom_minimum_size.x = 300
	center.add_child(stack)
	shade.hide()
	return _card(stack)


func _continue_run() -> void:
	if saved_progress.is_empty():
		return
	var progress := saved_progress
	saved_progress = {}
	start_screen.hide()
	combat.wave = int(progress.wave)
	coins = int(progress.coins)
	spins = int(progress.total_spins)
	wins = int(progress.total_wins)
	streak = int(progress.loss_streak)
	debt = float(progress.luck_debt)
	relics.owned = Relics.ids(progress.relics)
	if progress.has("ally_levels"):
		for kind in combat.levels.size():
			combat.levels[kind] = int(progress.ally_levels[kind])
	combat.restore_roster(progress.roster)
	relics.show_owned(relic_badges)
	portrait.set_enemy(combat.is_boss)
	if progress.pending_relic_pick:
		combat.enemy_hp = 0
		battle_status.text = "Niên Thú đã bị đánh bại."
		if progress.has("pending_relic_options"):
			relics.choices = Relics.ids(progress.pending_relic_options)
		else:
			relics.boss_reward(reward_rng)
			_autosave()
		_show_reward()
	elif progress.get("pending_upgrades", false):
		_show_upgrades()
	else:
		_offer_promotion()
		if combat.is_boss and not promotion_screen.visible:
			_boss_intro()
	_refresh()


func _autosave() -> void:
	save_system.save({
		"version": SaveSystem.VERSION,
		"wave": combat.wave,
		"coins": coins,
		"relics": Relics.names(relics.owned),
		"total_spins": spins,
		"loss_streak": streak,
		"luck_debt": debt,
		"total_wins": wins,
		"pending_relic_pick": not relics.choices.is_empty(),
		"pending_relic_options": Relics.names(relics.choices),
		"ally_levels": combat.levels,
		"pending_upgrades": upgrade_screen.visible,
		"roster": combat.export_roster(),
	})


func _show_reward() -> void:
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_get_focus_owner().release_focus()
	relics.show_choices(reward_cards, _choose_relic)
	reward_screen.show()
	reward_cards.get_child(2).grab_focus()


func _choose_relic(id: int) -> void:
	if not relics.choose(id):
		return
	for index in range(reward_cards.get_child_count() - 1, 1, -1):
		var card := reward_cards.get_child(index)
		reward_cards.remove_child(card)
		card.queue_free()
	reward_screen.hide()
	relics.show_owned(relic_badges)
	_next_wave()


func _show_upgrades() -> void:
	upgrade_screen.show()
	next_wave_button.text = "Vào wave %d" % combat.wave
	next_wave_button.grab_focus()


func _buy_upgrade(kind: int) -> void:
	if not upgrade_screen.visible:
		return
	var level := combat.levels[kind]
	var price := UPGRADE_PRICE * level
	if level >= Combat.MAX_LEVEL or coins - price < PRICE:
		return
	coins -= price
	combat.upgrade_kind(kind)
	_autosave()
	_refresh()


func _close_upgrades() -> void:
	if not upgrade_screen.visible:
		return
	upgrade_screen.hide()
	_autosave()
	_offer_promotion()
	if combat.is_boss and not promotion_screen.visible:
		_boss_intro()
	_refresh()
	if not spin_button.disabled:
		spin_button.grab_focus()


func _boss_intro() -> void:
	if entrance:
		entrance.kill()
	boss_banner.show()
	flash.color.a = 0.26
	entrance = create_tween()
	entrance.tween_property(flash, "color:a", 0.0, 0.28)
	entrance.tween_interval(1.22)
	entrance.tween_callback(boss_banner.hide)
	_shake_screen()


func _shake_screen() -> void:
	if shake:
		shake.kill()
	shake = create_tween()
	for x in [4.0, -3.0, 2.0, 0.0]:
		shake.tween_property(scroll, "position:x", x, 0.045)


func _spin() -> void:
	var price := relics.spin_price(spins, PRICE)
	if spinning or _decision_pending() or coins < price:
		return
	spinning = true
	coins -= price
	var paid_streak := combat.wave >= 2
	var raw := Slot.draw_grid(wild_control.value, rng)
	var result := Slot.resolve(raw, streak if paid_streak else 0,
		luck_control.button_pressed and paid_streak, rng)
	var result_grid: PackedInt32Array = result.grid
	var result_wins: Array[Vector2i] = result.wins
	active_paths.clear()
	overlay.queue_redraw()
	slot_status.text = "Đang quay…"
	_refresh()
	# Cosmetic symbols depend only on tick and cell, not the gameplay RNG.
	for tick in range(12):
		for col in range(3):
			if tick >= REEL_STOPS[col]:
				continue
			for row in range(3):
				var i := row * 3 + col
				var symbol := result_grid[i] if tick + 1 >= REEL_STOPS[col] else (row + col + tick) % 5
				_paint_tile(i, symbol, false)
				if tick + 1 < REEL_STOPS[col]:
					var face := reel_faces[i]
					face.position.y = -face.size.y * 0.55
					create_tween().tween_property(face, "position:y", 0.0, 0.045)
		await get_tree().create_timer(0.055).timeout
	var count := result_wins.size()
	active_paths = result_wins
	for i in range(9):
		var lit := false
		for line in active_paths:
			if i in Slot.PATHS[line.x]:
				lit = true
				break
		_paint_tile(i, result_grid[i], lit)
	overlay.queue_redraw()
	var payout := Slot.payout(count)
	coins += payout
	spins += 1
	if count > 0:
		wins += 1
		streak = 0
		debt = clampf(debt - 0.7726, -3.0, 3.0)
		var tier := Slot.tier(count)
		slot_status.text = "%s%d đường thắng · +%d xu" % [(tier + " · ") if not tier.is_empty() else "", count, payout]
		var kinds := PackedInt32Array()
		for line in active_paths:
			for _copy in relics.copies(line.x):
				kinds.append(line.y)
		var fusions := combat.summon_batch(kinds, count, rng)
		if fusions > 0:
			slot_status.text += " · Hợp nhất %d bộ ba" % fusions
	else:
		if paid_streak:
			streak += 1
		debt = clampf(debt + 0.2274, -3.0, 3.0)
		slot_status.text = "Không có đường thắng" + (" · −%d xu" % price if price > 0 else "")
	if result.repaired > 0:
		slot_status.text += " · %s sửa %d ô" % ["Pity" if result.pity else "Hidden luck", result.repaired]
	if price == 0:
		slot_status.text += " · Linh Đan: lượt miễn phí"
	spinning = false
	if not deferred_boss_victory.is_empty():
		var victory := deferred_boss_victory
		deferred_boss_victory = {}
		battle_pending = false
		_apply_turn(victory)
		return
	_autosave()
	if battle_pending:
		battle_pending = false
		_combat_step()
		battle_timer.start()
	_refresh()


func _process(delta: float) -> void:
	if absorb_target >= 0 and (not roster_cards[absorb_target].get_global_rect().has_point(get_global_mouse_position()) \
			or not _can_absorb(drag_source, roster_ids[absorb_target])):
		_highlight_absorb(-1)
	if not combat.is_boss or _decision_pending():
		return
	var turn := combat.advance_boss(delta)
	if turn.is_empty():
		return
	if spinning and turn.outcome == "victory":
		deferred_boss_victory = turn
	else:
		_apply_turn(turn)
	if turn.roared:
		portrait.roar()
		_shake_screen()
	if turn.attacked:
		portrait.attack(combat.attack_interval())


func _combat_step() -> void:
	if combat.allies.is_empty() or _decision_pending():
		return
	if spinning:
		battle_pending = true
		return
	var was_enraged := combat.enraged
	var turn := combat.step()
	if combat.enraged and not was_enraged:
		portrait.enrage()
	if turn.triggered_skills != 0:
		portrait.play_skills(turn.triggered_skills)
		if turn.outcome != "ongoing":
			# Keep the finishing move visible before a modal or wave reset.
			finishing_skill = true
			battle_status.text = turn.message
			_refresh()
			await get_tree().create_timer(EnemyPortrait.SKILL_DURATION).timeout
			finishing_skill = false
	_apply_turn(turn)


func _apply_turn(turn: Dictionary) -> void:
	battle_status.text = turn.message
	if turn.outcome == "victory":
		if combat.is_boss:
			var reward := relics.boss_reward(reward_rng)
			if reward == 0:
				_autosave()
				_show_reward()
				_refresh()
				return
			coins += reward
			battle_status.text += " Đủ Pháp Bảo: +%d xu." % reward
		_next_wave()
		return
	elif turn.outcome == "defeat":
		coins = maxi(0, coins - DEFEAT_COST)
		combat.start_wave()
		portrait.set_enemy(combat.is_boss)
		if combat.is_boss:
			_boss_intro()
		battle_status.text += " Phạt 50 xu (tối đa số dư); thử lại wave này."
	if not spinning and (turn.outcome == "defeat" or not combat.allies.is_empty()):
		_autosave()
	_refresh()


func _next_wave() -> void:
	combat.wave += 1
	combat.start_wave()
	portrait.set_enemy(combat.is_boss)
	_show_upgrades()
	battle_status.text += " Đã mở wave %d." % combat.wave
	_autosave()
	_refresh()


func _restart() -> void:
	if not save_system.clear_save():
		var message := "Không xóa được ván đã lưu."
		if start_screen.visible:
			saved_summary.text = message
		else:
			slot_status.text = message
		return
	saved_progress = {}
	start_screen.hide()
	upgrade_screen.hide()
	promotion_screen.hide()
	deferred_boss_victory = {}
	tapped_ally = -1
	pressed_ally = -1
	battle_pending = false
	coins = START_COINS
	spins = 0
	wins = 0
	streak = 0
	debt = 0.0
	relics = Relics.new()
	relics.show_owned(relic_badges)
	combat = Combat.new(relics)
	portrait.set_enemy(false)
	if entrance:
		entrance.kill()
	boss_banner.hide()
	flash.color.a = 0.0
	_clear_grid()
	slot_status.text = "Quay để triệu hồi linh thú."
	battle_status.text = "Đang chờ linh thú xuất trận."
	_refresh()


func _decision_pending() -> bool:
	return finishing_skill or not saved_progress.is_empty() or not relics.choices.is_empty() \
		or upgrade_screen.visible or promotion_screen.visible


func _refresh() -> void:
	var price := relics.spin_price(spins, PRICE)
	var choosing := _decision_pending()
	spin_button.text = "QUAY  ·  MIỄN PHÍ" if price == 0 else "QUAY  ·  %d XU" % price
	spin_button.disabled = spinning or choosing or coins < price
	restart_button.visible = not spinning and not choosing and coins < price
	wild_control.editable = not spinning and not choosing
	luck_control.disabled = spinning or choosing
	compare_button.disabled = comparing or choosing
	balance.text = "%s xu  ·  Wave %d" % [_group(coins), combat.wave]
	if upgrade_screen.visible:
		upgrade_summary.text = "Đã qua wave %d  ·  %s xu" % [combat.wave - 1, _group(coins)]
		for kind in combat.levels.size():
			var level := combat.levels[kind]
			var upgrade_price := UPGRADE_PRICE * level
			var at_cap := level >= Combat.MAX_LEVEL
			var button := upgrade_buttons[kind]
			button.text = "%s · Cấp %d\n%s" % [Combat.ALLY_NAMES[kind], level,
				"Đã đạt cấp tối đa" if at_cap else "Lên cấp %d · %s xu" % [level + 1, _group(upgrade_price)]]
			button.disabled = at_cap or coins - upgrade_price < PRICE
			if button.disabled and button.has_focus():
				next_wave_button.grab_focus()
	enemy_title.text = "BOSS  ·  " + combat.enemy_name if combat.is_boss else combat.enemy_name
	enemy_title.add_theme_color_override("font_color", Color("ffd17d") if combat.is_boss else Color("eaf2ff"))
	enemy_bar.custom_minimum_size.y = 18 if combat.is_boss else 10
	enemy_bar.add_theme_stylebox_override("fill", boss_hp_fill if combat.is_boss else normal_hp_fill)
	enemy_bar.max_value = combat.enemy_max_hp
	enemy_bar.value = combat.enemy_hp
	enemy_health.text = "HP %s / %s  ·  Công %s" % [_health(combat.enemy_hp), _group(combat.enemy_max_hp), _health(combat.attack_damage())]
	_refresh_roster()
	var chance := Slot.repair_chance(streak) if combat.wave >= 2 and luck_control.button_pressed else 0.0
	var rate := 100.0 * wins / maxi(1, spins)
	stats.text = "Quay %s · Thắng %s · %s%%\nChuỗi thua %d · Nợ %s · Sửa %.0f%%" % [
		_group(spins), _group(wins), _decimal(rate, 2), streak, _decimal(debt, 4), 100.0 * chance]


func _build_roster(arena: VBoxContainer) -> void:
	roster_title = _label(arena, "", 16, Color("9aecd1"))
	_label(arena, "Chạm linh thú nguồn, rồi chạm mục tiêu cùng loại để hấp thụ.", 14, Color("bac9df"))
	var grid := GridContainer.new()
	grid.columns = 2
	arena.add_child(grid)
	roster_style = _box(Color("23354d"), 8)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		roster_style.set_content_margin(side, 8)
	absorb_style = roster_style.duplicate()
	absorb_style.bg_color = Color("245349")
	absorb_style.border_color = Color("68e0b5")
	absorb_style.set_border_width_all(2)
	roster_ids.resize(Combat.MAX_ALLIES)
	for index in Combat.MAX_ALLIES:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.add_theme_stylebox_override("panel", roster_style)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_default_cursor_shape = Control.CURSOR_DRAG
		card.gui_input.connect(_roster_input.bind(index))
		if not DisplayServer.is_touchscreen_available():
			card.set_drag_forwarding(_drag_ally.bind(index), _test_ally_drop.bind(index), _drop_ally.bind(index))
		grid.add_child(card)
		roster_cards.append(card)
		roster_labels.append(_label(card, "", 14))


func _refresh_roster() -> void:
	roster_title.text = "Đội hình: %d/%d" % [combat.allies.size(), Combat.MAX_ALLIES]
	for index in roster_cards.size():
		var card := roster_cards[index]
		var present := index < combat.allies.size()
		card.visible = present
		if not present:
			roster_ids[index] = 0
			continue
		var unit: Dictionary = combat.allies[index]
		roster_ids[index] = unit.id
		var kind: int = unit.kind
		var unit_name: String = Combat.ALLY_NAMES[kind] if unit.promotion == 0 else Combat.PROMOTION_NAMES[kind][unit.promotion - 1]
		var xp := "%d/%d XP" % [unit.xp, unit.level * 100] if unit.level < Combat.MAX_LEVEL else "Tối đa"
		var shield := " · Khiên" if unit.shield_hits > 0 or unit.heal_shield > 0.0 else ""
		roster_labels[index].text = "%s · Cấp %d\n%s/%d HP · Công %d\n%s · Ấn Ký %d\n%s %d/%d%s" % [
			unit_name, unit.level, _health(unit.hp), unit.max_hp, unit.core_damage, xp, unit.imprint,
			Combat.SKILL_NAMES[kind], unit.skill_turns, Combat.SKILL_INTERVAL, shield]
		roster_labels[index].add_theme_color_override("font_color", INKS[kind])
	if tapped_ally != -1 and (not roster_ids.has(tapped_ally) or spinning or _decision_pending()):
		tapped_ally = -1
	_paint_roster_cards()


func _roster_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseMotion and event.position.distance_to(press_position) > 12.0:
		pressed_ally = -1
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var id := roster_ids[index]
	if event.pressed:
		pressed_ally = id
		press_position = event.position
		return
	var was_pressed := pressed_ally == id
	pressed_ally = -1
	if not was_pressed or id == 0 or spinning or _decision_pending():
		return
	if id == tapped_ally:
		tapped_ally = -1
	elif _can_absorb(tapped_ally, id):
		var source := tapped_ally
		tapped_ally = -1
		_absorb(source, id)
	else:
		tapped_ally = id
	_paint_roster_cards()


func _paint_roster_cards() -> void:
	for index in roster_cards.size():
		if roster_ids[index] == 0:
			continue
		var id := roster_ids[index]
		var selected := index == absorb_target or id == tapped_ally \
			or (tapped_ally != -1 and _can_absorb(tapped_ally, id))
		roster_cards[index].add_theme_stylebox_override("panel", absorb_style if selected else roster_style)


func _drag_ally(_position: Vector2, index: int) -> Variant:
	if spinning or _decision_pending() or roster_ids[index] == 0:
		return null
	tapped_ally = -1
	pressed_ally = -1
	_paint_roster_cards()
	var preview := Label.new()
	preview.text = roster_labels[index].text.get_slice("\n", 0)
	preview.add_theme_stylebox_override("normal", absorb_style)
	roster_cards[index].set_drag_preview(preview)
	drag_source = roster_ids[index]
	return drag_source


func _can_absorb(source: int, target: int) -> bool:
	return not spinning and not _decision_pending() and combat.can_absorb(source, target)


func _test_ally_drop(_position: Vector2, data: Variant, index: int) -> bool:
	var allowed := data is int and _can_absorb(data, roster_ids[index])
	_highlight_absorb(index if allowed else -1)
	return allowed


func _drop_ally(_position: Vector2, data: Variant, index: int) -> void:
	if data is int:
		_absorb(data, roster_ids[index])
	_highlight_absorb(-1)


func _highlight_absorb(index: int) -> void:
	if index == absorb_target:
		return
	if absorb_target >= 0:
		roster_cards[absorb_target].add_theme_stylebox_override("panel", roster_style)
	absorb_target = index
	if index >= 0:
		roster_cards[index].add_theme_stylebox_override("panel", absorb_style)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		drag_source = -1
		_highlight_absorb(-1)


func _absorb(source: int, target: int) -> void:
	if not _can_absorb(source, target) or not combat.absorb(source, target):
		return
	battle_status.text = "Hấp thụ thành công: +100 XP và +1 Ấn Ký."
	_offer_promotion()
	_autosave()
	_refresh()


func _offer_promotion() -> void:
	var unit := combat.pending_promotion()
	promotion_screen.visible = not unit.is_empty()
	if unit.is_empty():
		return
	promotion_title.text = Combat.ALLY_NAMES[unit.kind]
	for index in promotion_buttons.size():
		promotion_buttons[index].text = "%s\n%s" % [
			Combat.PROMOTION_NAMES[unit.kind][index], Combat.PROMOTION_HINTS[unit.kind][index]]
	promotion_buttons[0].grab_focus()


func _choose_promotion(branch: int) -> void:
	if not promotion_screen.visible:
		return
	var unit := combat.pending_promotion()
	if unit.is_empty() or not combat.promote(unit.id, branch):
		return
	battle_status.text = "%s đã thăng hạng thành %s." % [Combat.ALLY_NAMES[unit.kind], Combat.PROMOTION_NAMES[unit.kind][branch - 1]]
	_offer_promotion()
	_autosave()
	_refresh()


func _health(value: float) -> String:
	return _decimal(value, 1) if fmod(value, 1.0) != 0.0 else str(int(value))


func _compare() -> void:
	if comparing or _decision_pending():
		return
	comparing = true
	compare_button.disabled = true
	var wild := wild_control.value
	var sampler := RandomNumberGenerator.new()
	sampler.randomize()
	var score := {"off": 0, "on": 0, "streak": 0}
	const CHUNK := 2000
	for start in range(0, SAMPLE, CHUNK):
		compare_status.text = "Đang mô phỏng %s / %s…" % [_group(start), _group(SAMPLE)]
		await get_tree().process_frame
		Slot.compare_batch(mini(CHUNK, SAMPLE - start), wild, sampler, score)
	for mode in range(2):
		var count: int = score.off if mode == 0 else score.on
		comparison_lines[mode * 2].text = "%s / %s" % [_group(count), _group(SAMPLE)]
		comparison_lines[mode * 2 + 1].text = _decimal(100.0 * count / SAMPLE, 2) + "%"
	compare_status.text = "Bật − tắt: %s điểm phần trăm · Linh Châu %s%%" % [
		_decimal(100.0 * (score.on - score.off) / SAMPLE, 2), _decimal(wild * 100.0, 1)]
	comparing = false
	_refresh()


func _clear_grid() -> void:
	active_paths.clear()
	for i in range(9):
		_paint_tile(i, -1, false)
	overlay.queue_redraw()


func _paint_tile(index: int, symbol: int, highlighted: bool) -> void:
	var ink: Color = INKS[symbol] if symbol >= 0 else Color("8a9bbc")
	var style := _box(Color("162239").lerp(ink, 0.25 if highlighted else 0.12), 10)
	style.set_border_width_all(2 if highlighted else 1)
	style.border_color = Color("ffe4a0") if highlighted else ink.darkened(0.55)
	slot_tiles[index].add_theme_stylebox_override("panel", style)
	slot_tiles[index].tooltip_text = Slot.NAMES[symbol] if symbol >= 0 else ""
	var icon := slot_icons[index]
	var glyph: String = Slot.ICONS[symbol] if symbol >= 0 else "·"
	var has_glyph := symbol < 0 or icon.get_theme_font("font").has_char(glyph.unicode_at(0))
	icon.text = glyph if has_glyph else ""
	icon.add_theme_color_override("font_color", ink)
	slot_art[index].texture = null if has_glyph else fallback_icons[symbol]


func _draw_paths() -> void:
	for win in active_paths:
		var path: Array = Slot.PATHS[win.x]
		var first := slot_tiles[path[0]].get_rect().get_center()
		var last := slot_tiles[path[2]].get_rect().get_center()
		overlay.draw_line(first, last, Color(1.0, 0.87, 0.52, 0.55), 3.0, true)


func _card(parent: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var background := _box(Color("18253b"), 15)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		background.set_content_margin(side, 13)
	panel.add_theme_stylebox_override("panel", background)
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	return content


func _label(parent: Control, text: String, font_size: int = 16, ink: Color = Color("eaf2ff")) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 50
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_stylebox_override("normal", _box(Color("2d4c56"), 8))
	button.add_theme_stylebox_override("hover", _box(Color("386576"), 8))
	button.add_theme_stylebox_override("pressed", _box(Color("25515e"), 8))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style


func _decimal(value: float, digits: int) -> String:
	return String.num(value, digits).replace(".", ",")


func _group(value: int) -> String:
	var digits := str(value)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ".")
	return digits
