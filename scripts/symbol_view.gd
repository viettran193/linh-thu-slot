extends Node2D

const Art = preload("res://scripts/sprite_assets.gd")
# Presentation identity shared by slot cells and battlefield units.
const COLORS := {
	"dragon": Color("2ecc71"), "turtle": Color("3498db"), "phoenix": Color("e74c3c"), "qilin": Color("f1c40f"), "orb": Color("9b59b6"),
	"giao_long_vuong": Color("45d7cc"), "hoa_long_phung": Color("ff874d"), "thanh_long": Color("d5eb7c"),
	"huyen_hoa_quy": Color("d891eb"), "bat_tu_quy": Color("8cc2ff"), "niet_ban_phung": Color("ff9eaa"),
	"thai_co_than_thu": Color("ffdb86"),
	"tieu_yeu": Color("89919e"), "ho_ly": Color("b7d1e6"), "thach_tinh": Color("91a285"), "nien_thu": Color("a84151"),
	"cam_lo": Color("6ce6b9"), "ngoc_cong": Color("df945b"), "tran_do": Color("dc9372"), "an_hoa": Color("f27a64"), "linh_dan": Color("b7dc74"),
	"ty_ran": Color("65d38d"), "suu_trau": Color("5e7491"), "dau_ga": Color("ed795a"), "mui_de": Color("f6d47e"),
}
const LETTERS := {
	"dragon": "L", "turtle": "V", "phoenix": "T", "qilin": "K", "orb": "*",
	"giao_long_vuong": "GV", "hoa_long_phung": "HP", "thanh_long": "TL",
	"huyen_hoa_quy": "HQ", "bat_tu_quy": "BQ", "niet_ban_phung": "NP", "thai_co_than_thu": "TC",
	"tieu_yeu": "!", "ho_ly": "!", "thach_tinh": "!", "nien_thu": "N",
	"cam_lo": "CL", "ngoc_cong": "NC", "tran_do": "T", "an_hoa": "Ấ", "linh_dan": "Đ",
	"ty_ran": "Tỵ", "suu_trau": "Sửu", "dau_ga": "Dậu", "mui_de": "Mùi",
}
var shape: Polygon2D
var outline: Line2D
var letter: Label
var flash_tween: Tween
var idle_tween: Tween
var motion: Node2D
var art: Sprite2D
var current_kind := ""
var animated := false
var hit_material: ShaderMaterial

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	motion = Node2D.new()
	add_child(motion)
	shape = Polygon2D.new()
	motion.add_child(shape)
	outline = Line2D.new()
	outline.closed = true
	outline.width = 2.0
	motion.add_child(outline)
	letter = Label.new()
	letter.position = Vector2(-28, -20)
	letter.size = Vector2(56, 40)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letter.add_theme_font_size_override("font_size", 26)
	letter.add_theme_color_override("font_color", Color("101827"))
	motion.add_child(letter)
	art = Sprite2D.new()
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	motion.add_child(art)
	set_symbol("dragon")

func set_symbol(kind: String, idle: bool = false) -> void:
	if current_kind == kind and animated == idle:
		return
	current_kind = kind
	animated = idle
	var id := Art.asset_id(kind)
	art.texture = Art.texture(id)
	art.flip_h = id in Art.FLIPPED
	art.visible = art.texture != null
	# Fit the existing envelope without stretching. Enemy views anchor the feet separately.
	if art.visible:
		art.scale = Vector2.ONE * (80.0 * float(Art.VISUAL_SCALE.get(id, 1.0)) / maxf(art.texture.get_width(), art.texture.get_height()))
	shape.visible = not art.visible
	outline.visible = not art.visible
	letter.visible = not art.visible
	var points := PackedVector2Array()
	match kind:
		"dragon": points = PackedVector2Array([Vector2(0, -29), Vector2(30, 25), Vector2(-30, 25)])
		"turtle": points = PackedVector2Array([Vector2(-26, -26), Vector2(26, -26), Vector2(26, 26), Vector2(-26, 26)])
		"phoenix": points = PackedVector2Array([Vector2(0, -31), Vector2(29, 0), Vector2(0, 31), Vector2(-29, 0)])
		"tieu_yeu", "ho_ly", "thach_tinh", "nien_thu":
			points = PackedVector2Array([Vector2(-27, -27), Vector2(27, -27), Vector2(27, 27), Vector2(-27, 27)])
		_:
			var sides := 10 if kind == "thai_co_than_thu" else (6 if LETTERS[kind].length() == 2 else 40)
			for i in sides:
				var radius := 22.0 if kind == "orb" else 28.0
				if kind == "thai_co_than_thu":
					radius = 35.0 if i % 2 == 0 else 25.0
				points.append(Vector2.from_angle(TAU * i / sides - PI / 2.0) * radius)
	shape.polygon = points
	shape.color = COLORS[kind]
	outline.points = points
	outline.default_color = Color("eddcff") if kind == "orb" else COLORS[kind].lightened(0.25)
	outline.width = 4.0 if kind == "orb" else 1.5
	letter.add_theme_color_override("font_color", Color("fff7ff") if kind == "orb" else Color("101827"))
	# On Web without an emoji font, keep the MVP shape + letter fallback.
	var glyph := "" if art.visible else Art.fallback_icon(id, letter.get_theme_font("font"))
	letter.text = LETTERS[kind] if glyph.is_empty() else glyph
	_update_idle()

func _update_idle() -> void:
	if idle_tween != null:
		idle_tween.kill()
	motion.position = Vector2.ZERO
	motion.scale = Vector2.ONE
	if not animated:
		return
	idle_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if Art.asset_id(current_kind) in Art.FLYING:
		idle_tween.tween_property(motion, "position:y", -4.0, 0.78)
		idle_tween.tween_property(motion, "position:y", 0.0, 0.78)
	else:
		idle_tween.tween_property(motion, "scale", Vector2(1.045, 0.96), 0.8)
		idle_tween.tween_property(motion, "scale", Vector2.ONE, 0.8)

func hit_flash() -> void:
	if flash_tween != null:
		flash_tween.kill()
	flash_tween = create_tween()
	if art.visible:
		if hit_material == null:
			var shader := Shader.new()
			shader.code = """shader_type canvas_item;
			uniform float flash_amount = 0.0;
			void fragment() { COLOR.rgb = mix(COLOR.rgb, vec3(1.0), flash_amount); }
			"""
			hit_material = ShaderMaterial.new()
			hit_material.shader = shader
			art.material = hit_material
		hit_material.set_shader_parameter("flash_amount", 1.0)
		art.modulate = Color(1.2, 1.2, 1.2)
		flash_tween.tween_property(hit_material, "shader_parameter/flash_amount", 0.0, 0.15)
		flash_tween.parallel().tween_property(art, "modulate", Color.WHITE, 0.15)
	else:
		shape.color = Color.WHITE
		flash_tween.tween_property(shape, "color", COLORS[current_kind], 0.18)

func _exit_tree() -> void:
	if flash_tween != null:
		flash_tween.kill()
	if idle_tween != null:
		idle_tween.kill()
