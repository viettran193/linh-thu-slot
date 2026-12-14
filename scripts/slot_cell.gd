extends Node2D

const Symbol = preload("res://scripts/symbol_view.gd")
const Palette = preload("res://scripts/festival_palette.gd")
var icon: Symbol
var pulse: Tween

func _ready() -> void:
	var border := Line2D.new()
	border.points = PackedVector2Array([Vector2(-60, -41), Vector2(60, -41), Vector2(60, 41), Vector2(-60, 41)])
	border.closed = true
	border.width = 2.0
	border.default_color = Palette.EDGE
	add_child(border)
	var background := Polygon2D.new()
	background.polygon = border.points
	background.color = Palette.INSET
	add_child(background)
	move_child(background, 0)
	icon = Symbol.new()
	add_child(icon)
	icon.scale = Vector2.ONE * 0.8 # 64 px in an 82 px reel, including space for the pulse.

func set_symbol(kind: String) -> void:
	icon.set_symbol(kind, kind == "orb")

func celebrate() -> void:
	if pulse != null:
		pulse.kill()
	scale = Vector2.ONE
	pulse = create_tween()
	pulse.tween_property(self, "scale", Vector2.ONE * 1.12, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pulse.tween_property(self, "scale", Vector2.ONE, 0.3)

func _exit_tree() -> void:
	if pulse != null:
		pulse.kill()
