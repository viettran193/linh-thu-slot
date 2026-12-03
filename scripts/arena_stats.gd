extends PanelContainer

const Pixels = preload("res://scripts/hud_pixels.gd")
const Palette = preload("res://scripts/festival_palette.gd")
const WIDTH := 218
var heading: Label
var hp: Label
var attack: Label
var detail: Label
var detail_icon: Pixels
var rating: Pixels

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 12
	custom_minimum_size.x = WIDTH
	var style := Palette.box(Color("1c1417"), Color("e6b84c"), 12)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 3)
	add_child(stack)
	heading = _label(stack, 23, Palette.GOLD)
	var bold := FontVariation.new()
	bold.base_font = heading.get_theme_default_font()
	bold.variation_embolden = 0.5
	heading.add_theme_font_override("font", bold)
	hp = _row(stack, "heart", Color("ed616d"))
	attack = _row(stack, "sword", Color("e0e6ef"))
	detail = _row(stack, "copies", Color("d9bf8b"))
	detail_icon = detail.get_parent().get_child(0)
	rating = Pixels.new()
	rating.custom_minimum_size.y = 20
	stack.add_child(rating)
	hide()

func show_stats(stats: Dictionary, anchor: Rect2, viewport: Rect2, obstacles: Array[Rect2]) -> void:
	heading.text = stats.title
	hp.text = stats.hp
	attack.text = stats.atk
	detail.text = stats.detail
	detail.get_parent().visible = not detail.text.is_empty()
	detail_icon.icon = stats.icon
	detail_icon.tint = Color("f8c65b") if stats.icon == "blessing" or stats.icon == "roar" else Color("d4c9bd")
	detail_icon.queue_redraw()
	rating.set_rating(stats.stars, stats.fusion)
	size = get_combined_minimum_size()
	var inset := viewport.grow(-8.0)
	var left := anchor.position.x - size.x - 12.0
	var right := anchor.end.x + 12.0
	var best := Vector2.ZERO
	var least_overlap := INF
	for top in [anchor.position.y - 10.0, anchor.end.y + 4.0, anchor.position.y - size.y - 4.0]:
		for side in [right, left]:
			var at := Vector2(clampf(side, inset.position.x, inset.end.x - size.x),
				clampf(top, inset.position.y, inset.end.y - size.y)).round()
			var card := Rect2(at, size)
			var overlap := card.intersection(anchor).get_area() * 10.0
			for other in obstacles:
				overlap += card.intersection(other).get_area()
			if overlap < least_overlap:
				best = at
				least_overlap = overlap
	position = best
	show()

func _row(parent: Control, mask: String, ink: Color) -> Label:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var icon := Pixels.new()
	icon.icon = mask
	icon.tint = ink
	icon.custom_minimum_size = Vector2(20, 20)
	row.add_child(icon)
	return _label(row, 21, Palette.INK)

func _label(parent: Control, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", font_size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label
