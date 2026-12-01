extends RefCounted

const BACKGROUND := Color("200a10")
const PANEL := Color("3c121c")
const ARENA := Color("2d0f17")
const TILE := Color("551e25")
const INSET := Color("290e16")
const EDGE := Color("9e6134")
const GOLD := Color("f5d48d")
const INK := Color("fff0d9")
const MUTED := Color("ddb69c")
const SHADE := Color(0.12, 0.022, 0.045, 0.92)

static func box(fill: Color, border: Color, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style

static func apply_button(button: Button, padding: int = 8) -> void:
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("aa8074"))
	button.add_theme_stylebox_override("normal", box(Color("8c2332"), Color("d49a54"), padding))
	button.add_theme_stylebox_override("hover", box(Color("a93240"), GOLD, padding))
	button.add_theme_stylebox_override("pressed", box(Color("603716"), GOLD, padding))
	button.add_theme_stylebox_override("disabled", box(INSET, Color("633a35"), padding))
	button.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD))
