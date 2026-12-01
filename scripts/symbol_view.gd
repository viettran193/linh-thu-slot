extends Node2D

# Presentation identity shared by slot cells and battlefield units.
const COLORS := {"dragon": Color("2ecc71"), "turtle": Color("3498db"), "phoenix": Color("e74c3c"), "qilin": Color("f1c40f"), "orb": Color("9b59b6")}
const LETTERS := {"dragon": "L", "turtle": "V", "phoenix": "T", "qilin": "K", "orb": "*"}
var shape: Polygon2D
var outline: Line2D
var letter: Label
var flash_tween: Tween

func _ready() -> void:
	shape = Polygon2D.new()
	add_child(shape)
	outline = Line2D.new()
	outline.closed = true
	outline.width = 2.0
	add_child(outline)
	letter = Label.new()
	letter.position = Vector2(-28, -20)
	letter.size = Vector2(56, 40)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.add_theme_font_size_override("font_size", 26)
	letter.add_theme_color_override("font_color", Color("101827"))
	add_child(letter)
	set_symbol("dragon")

func set_symbol(kind: String) -> void:
	var points := PackedVector2Array()
	match kind:
		"dragon": points = PackedVector2Array([Vector2(0, -29), Vector2(30, 25), Vector2(-30, 25)])
		"turtle": points = PackedVector2Array([Vector2(-26, -26), Vector2(26, -26), Vector2(26, 26), Vector2(-26, 26)])
		"phoenix": points = PackedVector2Array([Vector2(0, -31), Vector2(29, 0), Vector2(0, 31), Vector2(-29, 0)])
		_:
			var radius := 22.0 if kind == "orb" else 28.0
			for i in 40:
				points.append(Vector2.from_angle(TAU * i / 40.0) * radius)
	shape.polygon = points
	shape.color = COLORS[kind]
	outline.points = points
	outline.default_color = Color("eddcff") if kind == "orb" else COLORS[kind].lightened(0.25)
	outline.width = 4.0 if kind == "orb" else 1.5
	letter.add_theme_color_override("font_color", Color("fff7ff") if kind == "orb" else Color("101827"))
	letter.text = LETTERS[kind]

func hit_flash() -> void:
	if flash_tween != null:
		flash_tween.kill()
	var original := shape.color
	shape.color = Color.WHITE
	flash_tween = create_tween()
	flash_tween.tween_property(shape, "color", original, 0.18)

func _exit_tree() -> void:
	if flash_tween != null:
		flash_tween.kill()
