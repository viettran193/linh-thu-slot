extends Node2D

const Data = preload("res://scripts/game_data.gd")
const Symbol = preload("res://scripts/symbol_view.gd")
var body: Node2D
var symbol: Symbol
var square: Polygon2D
var bar: ProgressBar
var caption: Label
var title: Label
var indicator: Label
var star_marks: Node2D
var aura: Node2D
var orbits: Node2D
var shake: Tween
var flash: Tween
var pulse: Tween
var burst: Tween
var lunge: Tween
var is_enemy := false
var stars := 0
var kind := ""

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
	add_child(bar)
	caption = _label(Vector2(-88, 50), Vector2(176, 26), 18)
	title = _label(Vector2(-90, -86), Vector2(180, 24), 22)
	star_marks = Node2D.new()
	add_child(star_marks)
	indicator = _label(Vector2(-40, -64), Vector2(80, 22), 20)
	indicator.add_theme_color_override("font_color", Color("ffe29b"))

func _label(at: Vector2, extent: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	add_child(label)
	return label

func setup_beast(beast: String) -> void:
	kind = beast
	symbol = Symbol.new()
	body.add_child(symbol)
	symbol.set_symbol(kind)
	bar.position = Vector2(-55, 42)
	bar.size = Vector2(110, 8)
	title.text = Data.BEASTS[kind].name
	set_tier(1)

func setup_enemy(boss: bool) -> void:
	is_enemy = true
	square = Polygon2D.new()
	var radius := 48.0 if boss else 34.0
	square.polygon = PackedVector2Array([Vector2(-radius, -radius), Vector2(radius, -radius), Vector2(radius, radius), Vector2(-radius, radius)])
	square.color = Color("7e2335") if boss else Color("89919e")
	body.add_child(square)
	var mark := _label(Vector2(-24, -27), Vector2(48, 54), 36)
	mark.text = "N" if boss else "!"
	remove_child(mark)
	body.add_child(mark)
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.position = Vector2(-76, radius + 15)
	bar.size = Vector2(152, 14)
	caption.position = Vector2(-100, radius + 33)
	caption.size = Vector2(200, 32)
	caption.add_theme_font_size_override("font_size", 26)

func update_unit(unit) -> void:
	set_tier(unit.stars)
	update_health(unit.hp, unit.max_hp)
	caption.text = "%s HP · %s ATK" % [number(unit.hp), number(unit.atk)]
	var progress := "%d/3" % unit.copies if unit.stars == 1 else ("%d/6" % unit.copies if unit.stars == 2 else "+%d phúc" % unit.blessings)
	indicator.text = progress
	modulate.a = 1.0 if unit.hp > 0.0 else 0.3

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
	if pulse != null:
		pulse.kill()
	if burst != null:
		burst.kill()
	for parent in [aura, orbits, star_marks]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	# Geometric star indicators also work when the Web font lacks U+2605.
	var start_x := -(stars * 17.0 + 80.0) * 0.5
	indicator.position.x = start_x + stars * 17.0
	for i in stars:
		var star := Polygon2D.new()
		var points := PackedVector2Array()
		for vertex in 10:
			points.append(Vector2.from_angle(-PI / 2.0 + PI * vertex / 5.0) * (8.0 if vertex % 2 == 0 else 3.5))
		star.polygon = points
		star.color = Color("ffe29b")
		star.position = Vector2(start_x + 8.0 + i * 17.0, -52)
		star_marks.add_child(star)
	aura.scale = Vector2.ONE
	aura.modulate = Color.WHITE
	var view_scale: float = [1.0, 1.2, 1.35][stars - 1]
	symbol.scale = Vector2.ONE * 0.72 * view_scale
	symbol.outline.width = 1.5 if stars == 1 else 3.5
	symbol.outline.default_color = Symbol.COLORS[kind].lightened(0.25) if stars == 1 else Color("fff1b6")
	if stars >= 2:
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
		pulse = create_tween().set_loops()
		pulse.tween_property(aura, "scale", Vector2.ONE * 1.04, 0.7)
		pulse.parallel().tween_property(aura, "modulate:a", 0.55, 0.7)
		pulse.tween_property(aura, "scale", Vector2.ONE, 0.7)
		pulse.parallel().tween_property(aura, "modulate:a", 1.0, 0.7)
	if evolved:
		# Burst stays within the reserved visual footprint; labels never scale.
		symbol.scale *= 0.65
		burst = create_tween()
		burst.tween_property(symbol, "scale", Vector2.ONE * 0.72 * view_scale, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _process(delta: float) -> void:
	if stars == 3:
		orbits.rotation += delta * 1.4

func update_health(hp: float, maximum: float) -> void:
	bar.max_value = maximum
	bar.value = clampf(hp, 0.0, maximum)
	caption.text = "%s / %s" % [number(hp), number(maximum)]

static func number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value

func attack() -> void:
	if lunge != null:
		lunge.kill()
	body.position = Vector2.ZERO
	lunge = create_tween()
	lunge.tween_property(body, "position:x", 18.0, 0.09)
	lunge.tween_property(body, "position:x", 0.0, 0.12)

func hit() -> void:
	if shake != null:
		shake.kill()
	if lunge != null:
		lunge.kill()
	body.position = Vector2(-5, 0)
	shake = create_tween()
	shake.tween_property(body, "position", Vector2(5, 0), 0.05)
	shake.tween_property(body, "position", Vector2(-3, 0), 0.05)
	shake.tween_property(body, "position", Vector2.ZERO, 0.08)
	if symbol != null:
		symbol.hit_flash()
	else:
		if flash != null:
			flash.kill()
		square.color = Color.WHITE
		flash = create_tween()
		flash.tween_property(square, "color", Color("7e2335") if bar.max_value >= Data.WAVES[3].hp else Color("89919e"), 0.18)

func _exit_tree() -> void:
	for tween in [shake, flash, pulse, burst, lunge]:
		if tween != null:
			tween.kill()
