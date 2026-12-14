extends Node2D

const Data = preload("res://scripts/game_data.gd")
const Symbol = preload("res://scripts/symbol_view.gd")
const Art = preload("res://scripts/sprite_assets.gd")
const Palette = preload("res://scripts/festival_palette.gd")
const Pixels = preload("res://scripts/hud_pixels.gd")
const UNIT_BOUNDS := Rect2(-58, -50, 116, 118)
const UNIT_SCALE := 0.72
const ENEMY_FLOOR := 30.0 # Constant baseline relative to the spawn point.
const ENEMY_HEIGHT := 58.0
const MAX_ENEMY_SCALE := 1.8
const TIER_SCALE := [0.85, 1.0, 1.15]
var body: Node2D
var symbol: Symbol
var bar: ProgressBar
var caption: Label
var star_marks: Pixels
var aura: Node2D
var orbits: Node2D
var action_motion: Tween
var fall: Tween
var pulse: Tween
var burst: Tween
var is_enemy := false
var defeated := false
var stars := 0
var kind := ""
var inspected := false
var enemy_radius := 0.0

func _ready() -> void:
	body = Node2D.new()
	add_child(body)
	aura = Node2D.new()
	body.add_child(aura)
	orbits = Node2D.new()
	body.add_child(orbits)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", Palette.box(Color("42222a"), Color("724536")))
	bar.add_theme_stylebox_override("fill", Palette.box(Palette.GOLD, Palette.GOLD))
	add_child(bar)
	star_marks = Pixels.new()
	star_marks.position = Vector2(-45, 52)
	star_marks.size = Vector2(90, 15)
	add_child(star_marks)

func _label(at: Vector2, extent: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Palette.INK)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
	return label

func setup_beast(beast: String) -> void:
	kind = beast
	symbol = Symbol.new()
	body.add_child(symbol)
	bar.position = Vector2(-46, 42)
	bar.size = Vector2(92, 6)
	set_tier(1)

func setup_enemy(enemy_kind: String, size_factor: float, tint: Color) -> void:
	is_enemy = true
	star_marks.hide()
	symbol = Symbol.new()
	body.add_child(symbol)
	symbol.set_symbol(enemy_kind, true)
	# Use visible height, not texture size × boss multiplier. Keep the pivot
	# at the feet through the existing idle tween and centre effects on the actor.
	enemy_radius = roundf(ENEMY_HEIGHT * minf(size_factor, MAX_ENEMY_SCALE) / 2.0)
	position.y += ENEMY_FLOOR - enemy_radius
	if symbol.art.visible and Art.ENEMY_HEIGHT.has(enemy_kind):
		symbol.art.scale = Vector2.ONE * (2.0 * enemy_radius / Art.ENEMY_HEIGHT[enemy_kind])
		symbol.art.offset.y = Art.FOOT_PADDING - symbol.art.texture.get_height() / 2.0
		symbol.position.y = enemy_radius
	else:
		symbol.scale = Vector2.ONE * (enemy_radius / 40.0)
	symbol.modulate = tint
	bar.position = Vector2(-60, enemy_radius + 10)
	bar.size = Vector2(120, 7)
	caption = _label(Vector2(-56, enemy_radius + 20), Vector2(112, 28), 20)
	queue_redraw()

func update_unit(unit) -> void:
	set_tier(unit.stars)
	update_health(unit.hp, unit.max_hp)
	if unit.shield > 0.0:
		bar.modulate = Color("79ceff")
	else:
		bar.modulate = Color.WHITE

func inspection_area() -> Rect2:
	var bounds := UNIT_BOUNDS
	if is_enemy:
		var width := maxf(enemy_radius * 1.5 + 8.0, 64.0)
		bounds = Rect2(-width, -enemy_radius - 10.0, width * 2.0, enemy_radius * 2.0 + 58.0)
	return Rect2(position + bounds.position * scale, bounds.size * scale)

func set_inspected(value: bool) -> void:
	if inspected != value:
		inspected = value
		queue_redraw()

func _draw() -> void:
	var radius := enemy_radius if is_enemy else (37.0 if stars >= 2 else 30.0)
	draw_set_transform(Vector2(0, radius * 0.76), 0.0, Vector2(1.0, 0.29))
	draw_circle(Vector2.ZERO, radius * 1.21, Color(1.0, 0.46, 0.18, 0.085))
	draw_circle(Vector2.ZERO, radius * 1.02, Color(1.0, 0.57, 0.27, 0.12))
	draw_circle(Vector2.ZERO, radius * 0.82, Color(1.0, 0.73, 0.39, 0.15))
	draw_set_transform(Vector2.ZERO)
	if not is_enemy and stars == 3 and not Data.FORMS.has(kind):
		draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 48, Color(1.0, 0.72, 0.27, 0.29), 2.0)
	if inspected:
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 64, Color.WHITE, 2.0)

func _ring(radius: float, width: float, color: Color) -> Polygon2D:
	var ring := Polygon2D.new()
	var points := PackedVector2Array()
	# A tiny seam makes a simple annulus polygon (no HDR or texture required).
	for i in 49:
		points.append(Vector2.from_angle(TAU * i / 48.0 * 0.999) * radius)
	for i in range(48, -1, -1):
		points.append(Vector2.from_angle(TAU * i / 48.0 * 0.999) * (radius - width))
	ring.polygon = points
	ring.color = color
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ring.material = additive
	aura.add_child(ring)
	return ring

func set_tier(tier: int) -> void:
	if tier == stars or is_enemy:
		return
	var evolved := stars > 0 and tier > stars
	stars = tier
	symbol.set_symbol(kind, true)
	if pulse != null:
		pulse.kill()
	if burst != null:
		burst.kill()
	for parent in [aura, orbits]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	star_marks.set_rating(stars, Data.FORMS.has(kind))
	queue_redraw()
	aura.scale = Vector2.ONE
	aura.modulate = Color.WHITE
	orbits.modulate = Color.WHITE
	aura.visible = evolved
	orbits.visible = evolved
	var view_scale: float = TIER_SCALE[stars - 1]
	symbol.scale = Vector2.ONE * UNIT_SCALE * view_scale
	symbol.outline.width = 1.5 if stars == 1 else 3.5
	symbol.outline.default_color = Symbol.COLORS[kind].lightened(0.25) if stars == 1 else Color("fff1b6")
	if evolved:
		_ring(34, 4, Color(Symbol.COLORS[kind], 0.5))
		if stars == 3:
			_ring(38, 2, Color(1.0, 0.8, 0.2, 0.7))
			_ring(29, 2, Color(1.0, 0.95, 0.65, 0.6))
			for i in 3:
				var dot := Polygon2D.new()
				var points := PackedVector2Array()
				for vertex in 12:
					points.append(Vector2.from_angle(TAU * vertex / 12.0) * 3.5)
				dot.polygon = points
				dot.color = Color("fff0a0")
				dot.position = Vector2.from_angle(TAU * i / 3.0) * 40
				orbits.add_child(dot)
		pulse = create_tween().set_parallel(true)
		pulse.tween_property(aura, "scale", Vector2.ONE * 1.10, 0.65)
		pulse.tween_property(aura, "modulate:a", 0.0, 0.65)
		pulse.tween_property(orbits, "modulate:a", 0.0, 0.65)
		pulse.chain().tween_callback(aura.hide)
		pulse.tween_callback(orbits.hide)
		# Burst stays within the reserved visual footprint; labels never scale.
		symbol.scale *= 0.65
		burst = create_tween()
		burst.tween_property(symbol, "scale", Vector2.ONE * UNIT_SCALE * view_scale, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if orbits.visible:
		orbits.rotation += delta * 1.4

func update_health(hp: float, maximum: float) -> void:
	bar.max_value = maximum
	bar.value = clampf(hp, 0.0, maximum)
	if caption != null:
		caption.text = number(bar.value)
	_set_defeated(hp <= 0.0)

static func number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value

func attack() -> void:
	if defeated:
		return
	_reset_motion()
	var direction := -1.0 if is_enemy else 1.0
	action_motion = create_tween()
	action_motion.tween_property(body, "position:x", direction * 18.0, 0.09)
	action_motion.tween_property(body, "position:x", 0.0, 0.12)

func hit() -> void:
	if defeated:
		return
	_reset_motion()
	body.position.x = -5.0
	action_motion = create_tween()
	action_motion.tween_property(body, "position:x", 5.0, 0.05)
	action_motion.tween_property(body, "position:x", -3.0, 0.05)
	action_motion.tween_property(body, "position:x", 0.0, 0.08)
	symbol.hit_flash()

func charge_roar() -> void:
	_reset_motion()
	symbol.hit_flash()
	action_motion = create_tween()
	for index in 4:
		action_motion.tween_property(body, "position:x", -7.0 if index % 2 == 0 else 7.0, Data.BOSS_ROAR_CHARGE / 5.0)
	action_motion.tween_property(body, "position:x", 0.0, Data.BOSS_ROAR_CHARGE / 5.0)

func _reset_motion() -> void:
	if action_motion != null:
		action_motion.kill()
	body.position = Vector2.ZERO
	body.rotation = 0.0

func _set_defeated(value: bool) -> void:
	if defeated == value:
		return
	defeated = value
	if fall != null:
		fall.kill()
	_reset_motion()
	if defeated:
		fall = create_tween()
		fall.tween_property(body, "position:y", 6.0, 0.28)
		fall.parallel().tween_property(body, "modulate:a", 0.28, 0.28)
	else:
		body.modulate.a = 1.0

func _exit_tree() -> void:
	for tween in [action_motion, fall, pulse, burst]:
		if tween != null:
			tween.kill()
