extends RefCounted

const Slot = preload("res://slot_machine.gd")
const FULL_REWARD := 200

enum { AN_HOA, TRAN_DO, LINH_DAN }

const ITEMS := [
	["🔥", "Ấn Hỏa", "Chu Tước thiêu đốt gấp đôi.", '<path fill="#ff7957" d="M17 2c2 7-2 8-1 12 3-1 5-4 5-6 5 5 8 10 8 14a13 13 0 0 1-26 0c0-6 5-10 8-14 0 4 1 5 2 6 1-4 4-7 4-12z"/><path fill="#ffdb89" d="M17 16c2 4 6 7 6 10a7 7 0 0 1-14 0c0-3 3-5 4-7 1 2 2 3 2 3z"/>'],
	["🌀", "Trận Đồ", "Thắng đường chéo: +1 quân.", '<path fill="none" stroke="#83c9ff" stroke-width="3.5" stroke-linecap="round" d="M15 16c1-4 7-3 7 1 0 4-4 8-9 7-6-1-10-6-9-12C6 5 11 2 17 3c7 1 12 6 12 13 0 8-5 13-10 14"/>'],
	["💊", "Linh Đan", "Miễn phí lượt 10, 20, 30…", '<g transform="rotate(40 16 16)"><rect fill="#ffe2a3" x="9" y="2" width="14" height="28" rx="7"/><path fill="#fb7885" d="M9 16h14v7a7 7 0 1 1-14 0z"/></g>'],
]

var owned: Array[int] = []
var choices: Array[int] = []
var _icons: Dictionary[int, Texture2D] = {}


static func ids(relic_names: Array) -> Array[int]:
	var result: Array[int] = []
	for relic_name in relic_names:
		if not relic_name is String:
			continue
		for id in ITEMS.size():
			if relic_name == ITEMS[id][1] and id not in result:
				result.append(id)
				break
	return result


static func names(relic_ids: Array[int]) -> Array[String]:
	var result: Array[String] = []
	for id in relic_ids:
		result.append(ITEMS[id][1])
	return result


func boss_reward(rng: RandomNumberGenerator) -> int:
	var remaining: Array[int] = []
	for id in ITEMS.size():
		if id not in owned:
			remaining.append(id)
	choices.clear()
	while not remaining.is_empty() and choices.size() < 2:
		var index := rng.randi_range(0, remaining.size() - 1)
		choices.append(remaining[index])
		remaining.remove_at(index)
	return FULL_REWARD if choices.is_empty() else 0


func choose(id: int) -> bool:
	if id not in choices:
		return false
	owned.append(id)
	choices.clear()
	return true


func spin_price(completed_spins: int, price: int) -> int:
	return 0 if LINH_DAN in owned and (completed_spins + 1) % 10 == 0 else price


func copies(path_id: int) -> int:
	var path: Array = Slot.PATHS[path_id]
	var span: int = absi(path[2] - path[0])
	return 2 if TRAN_DO in owned and (span == 4 or span == 8) else 1


func burn_damage(base: int) -> int:
	return base * (2 if AN_HOA in owned else 1)


func _emoji(id: int, font: Font) -> String:
	var glyph: String = ITEMS[id][0]
	return glyph if font.has_char(glyph.unicode_at(0)) else ""


func _icon(id: int) -> Texture2D:
	if id not in _icons:
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">%s</svg>' % ITEMS[id][3])
		_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]


func show_owned(label: RichTextLabel) -> void:
	label.clear()
	label.visible = not owned.is_empty()
	if owned.is_empty():
		return
	label.push_paragraph(HORIZONTAL_ALIGNMENT_RIGHT)
	for index in owned.size():
		var id := owned[index]
		if index != 0:
			label.add_text("    ")
		var glyph := _emoji(id, label.get_theme_font("normal_font"))
		if glyph.is_empty():
			label.add_image(_icon(id), 16, 16)
		else:
			label.add_text(glyph)
		label.add_text(" " + ITEMS[id][1])
	label.pop()


func show_choices(parent: VBoxContainer, select: Callable) -> void:
	for id in choices:
		var card := Button.new()
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size = Vector2(0, 72)
		card.pressed.connect(select.bind(id))
		parent.add_child(card)
		var glyph := _emoji(id, card.get_theme_font("font"))
		if glyph.is_empty():
			card.icon = _icon(id)
			card.add_theme_constant_override("icon_max_width", 24)
		card.text = "%s%s\n%s" % [(glyph + "  ") if not glyph.is_empty() else "", ITEMS[id][1], ITEMS[id][2]]
