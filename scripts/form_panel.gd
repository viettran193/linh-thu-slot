extends ColorRect

signal button_clicked
signal fuse_requested(ids: Array[int])
signal relic_requested(id: String)
signal wild_requested(level: int)

const Data = preload("res://scripts/game_data.gd")
const Battle = preload("res://scripts/battle_manager.gd")
const Art = preload("res://scripts/sprite_assets.gd")
const Symbol = preload("res://scripts/symbol_view.gd")
const Palette = preload("res://scripts/festival_palette.gd")
const GOLD := Palette.GOLD
const INK := Palette.INK
const MUTED := Palette.MUTED

var body: VBoxContainer
var scroll: ScrollContainer
var content: VBoxContainer
var close_button: Button
var preview: Label
var preview_icon: Symbol
var preview_art: Control
var confirm: Button
var battle: Battle
var selection: Array[int] = []
var relic_buttons: Array[Button] = []
var wild_choices: Array[Button] = []

func _ready() -> void:
	color = Palette.SHADE
	size = Vector2(720, 1280)
	z_index = 30
	var shell := PanelContainer.new()
	shell.position = Vector2(28, 76)
	shell.size = Vector2(664, 1128)
	shell.add_theme_stylebox_override("panel", Palette.box(Palette.PANEL, Palette.GOLD, 24))
	add_child(shell)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	shell.add_child(body)
	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.hide()
	body.add_child(content)
	close_button = _button(body, "ĐÓNG", 84)
	close_button.pressed.connect(hide)
	hide()

func open_book(unlocked: Dictionary) -> void:
	_clear_content()
	_label(content, "ĐỒ GIÁM LINH THÚ", 36, GOLD)
	_label(content, "Đã khai mở %d / 11" % unlocked.size(), 26, MUTED)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	content.add_child(grid)
	for kind in Data.BEAST_KEYS:
		_book_card(grid, kind, unlocked.has(Data.PURE_FORM_IDS[kind]))
	for kind in Data.FORMS:
		_book_card(grid, kind, unlocked.has(kind))
	show()
	close_button.grab_focus()

func open_relic_reward(wave: int, options: Array[String], gold: int, bonus: int) -> void:
	_clear_content(options.size() > 3)
	close_button.hide()
	_label(content, "CHỌN PHÁP BẢO", 36, GOLD)
	_label(content, "Đã thắng màn %d · Chọn một món cho các màn còn lại." % wave, 25, INK)
	_label(content, "+%d Vàng%s" % [gold, " · gồm %d Vàng thưởng giữ HP" % bonus if bonus > 0 else ""], 23, GOLD)
	for id in options:
		var relic: Dictionary = Data.RELICS[id]
		var choice := _button(content, relic.name, 86)
		if Art.PIXEL_FILES.has(id):
			choice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			choice.expand_icon = true
			choice.add_theme_constant_override("icon_max_width", 64)
			choice.icon = Art.texture(id)
			if choice.icon == null:
				var glyph := Art.fallback_icon(id, choice.get_theme_font("font"))
				if not glyph.is_empty():
					choice.text = glyph + " " + relic.name
		choice.pressed.connect(func() -> void: relic_requested.emit(id))
		relic_buttons.append(choice)
		_label(content, relic.effect, 24, INK)
		_label(content, relic.timing, 21, MUTED)
	show()
	relic_buttons[0].grab_focus()

func open_wild(current: int) -> void:
	_clear_content()
	_label(content, "LINH CHÂU", 36, GOLD)
	_label(content, "Mỗi lượt trả %d Vàng. Chọn lượng HP tối đa muốn đổi lấy cơ hội xuất hiện Linh Châu trên từng ô." % Data.SPIN_COST, 25, INK)
	for level in range(Data.MAX_WILD_LEVEL + 1):
		var text := "TẮT · 0 HP, 0% mỗi ô" if level == 0 else "%d%% HP tối đa · %d%% mỗi ô" % [100 * Data.WILD_HP[level], 100 * Data.WILD_ODDS[level]]
		var button := _button(content, text, 88)
		button.toggle_mode = true
		button.set_pressed_no_signal(level == current)
		button.pressed.connect(func() -> void: wild_requested.emit(level))
		wild_choices.append(button)
	show()
	wild_choices[current].grab_focus()

func open_rules(wild_level: int, buffs: Array[String]) -> void:
	_clear_content(true)
	_label(content, "NGŨ LINH & TRẬN PHÁP", 36, GOLD)
	_label(content, "NGŨ LINH", 26, GOLD)
	_label(content, "Thanh Long thiên về công, Huyền Vũ chống chịu, Chu Tước thiêu đốt và Kỳ Lân hồi máu. Linh Châu thay một loài trên đường thắng. Ba Linh Châu gọi một loài ngẫu nhiên.", 25, INK)
	_label(content, "Linh Châu %s" % ("%d%% HP tối đa mỗi lượt · %d%% mỗi ô" % [100 * Data.WILD_HP[wild_level], 100 * Data.WILD_ODDS[wild_level]] if wild_level > 0 else "đang tắt"), 24, MUTED)
	_label(content, "8 ĐƯỜNG THẮNG", 26, GOLD)
	_label(content, "Thiên · Hàng trên +50% ATK\nNhân · Hàng giữa nhận 2 bản sao\nĐịa · Hàng dưới +50% HP\nHai đường chéo · +30% ATK và HP\nBa cột · Triệu hồi một bản sao", 25, INK)
	_label(content, "Kéo từ Hàng chờ lên sân. Ghép ba quân cùng loài và cùng bậc để lên một sao. Kéo vào Bán để nhận Vàng.", 24, MUTED)
	_label(content, "Lãi +1 mỗi 10 Vàng, tối đa +5. Cấp 3 và 5 mở thêm ô sân. Hệ đã có 3 sao rời vòng quay đến khi bán hoặc dung hợp. Đủ bốn hệ 3 sao chuyển sang nhận Phúc và Vàng.", 22, MUTED)
	_label(content, "BUFF VĨNH VIỄN", 26, GOLD)
	_label(content, "Chưa có linh thú trên sân." if buffs.is_empty() else "\n".join(buffs), 24, INK)
	show()
	close_button.grab_focus()

func _book_card(grid: GridContainer, kind: String, unlocked: bool) -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 174)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", Palette.box(
		Palette.TILE if unlocked else Palette.INSET,
		Palette.GOLD if unlocked else Palette.EDGE, 6))
	grid.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 2)
	card.add_child(stack)
	var icon := Control.new()
	icon.custom_minimum_size.y = 82
	stack.add_child(icon)
	var mark := Symbol.new()
	icon.add_child(mark)
	mark.set_symbol(kind)
	mark.scale = Vector2.ONE * 0.86
	mark.position = Vector2(icon.size.x * 0.5, 44)
	icon.resized.connect(func() -> void: mark.position.x = icon.size.x * 0.5)
	if not unlocked:
		mark.modulate = Color("190d10")
		mark.letter.hide()
		var unknown := _label(icon, "?", 29, MUTED)
		unknown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unknown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var name := Data.unit_name(kind) if unlocked else ("Dạng ẩn" if kind == Data.ANCIENT else "Chưa mở")
	var title := _label(stack, name, 21, INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tier := "%s → Độ Kiếp 3 sao" % Data.unit_name(kind, 1) if Data.BEASTS.has(kind) else ("Tứ Linh" if kind == Data.ANCIENT else "Dung Hợp")
	_label(stack, tier, 17, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func open_fusion(model: Battle) -> void:
	_clear_content(true)
	battle = model
	selection.clear()
	_label(content, "DUNG HỢP LINH THÚ", 36, GOLD)
	_label(content, "Chọn hai linh thú 3★ khác hệ. Tứ Linh cần bốn loài gốc hoặc hai dạng Dung Hợp đủ bốn hệ.", 25, INK)
	for unit in battle.roster():
		if unit.stars < 3:
			continue
		var row := _button(content, "%s  ·  %s HP  ·  %s ATK" % [Data.unit_name(unit.kind, unit.stars), roundi(unit.max_hp), roundi(unit.atk)], 60)
		row.toggle_mode = true
		row.toggled.connect(_select.bind(unit.id))
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 14)
	content.add_child(preview_row)
	preview_art = Control.new()
	preview_art.custom_minimum_size = Vector2(93, 104)
	preview_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_row.add_child(preview_art)
	preview_icon = Symbol.new()
	preview_art.add_child(preview_icon)
	preview_icon.position = Vector2(46, 52)
	preview_icon.scale = Vector2.ONE * 0.86
	preview = _label(preview_row, "", 24, GOLD)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size.y = 116
	confirm = _button(content, "DUNG HỢP", 88)
	confirm.pressed.connect(func() -> void: fuse_requested.emit(selection.duplicate()))
	_refresh_recipe()
	for form in Data.FORMS:
		var names := PackedStringArray()
		for kind in Data.BEAST_KEYS:
			if Data.element_mask(kind) & int(Data.FORMS[form].mask):
				names.append(Data.unit_name(kind))
		_label(content, "%s → %s" % [" + ".join(names), Data.unit_name(form)], 20, MUTED)
	show()
	close_button.grab_focus()

func _select(pressed: bool, id: int) -> void:
	if pressed:
		selection.append(id)
	else:
		selection.erase(id)
	_refresh_recipe()

func _refresh_recipe() -> void:
	var result := battle.fusion_result(selection)
	confirm.disabled = result.is_empty()
	preview_art.visible = not result.is_empty()
	if preview_art.visible:
		preview_icon.set_symbol(result, true)
	preview.text = "Đã chọn %d. Nguyên liệu sẽ rời đội hình khi xác nhận." % selection.size() if result.is_empty() else "%s\n%s\nDùng %d linh thú đã chọn." % [
		Data.FORMS[result].name, Data.FORMS[result].skill, selection.size()]

func _clear_content(scrollable := false) -> void:
	var host: Container = scroll if scrollable else body
	if content.get_parent() != host:
		content.reparent(host, false)
		if not scrollable:
			body.move_child(content, 0)
	scroll.visible = scrollable
	scroll.scroll_vertical = 0
	close_button.show()
	relic_buttons.clear()
	wild_choices.clear()
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

func _label(parent: Control, text: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label

func _button(parent: Control, text: String, height: int) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(func() -> void: button_clicked.emit())
	button.custom_minimum_size.y = height
	button.add_theme_font_size_override("font_size", 26)
	Palette.apply_button(button, 10)
	parent.add_child(button)
	return button
