extends Node2D

const Palette = preload("res://scripts/festival_palette.gd")
const SELL := Rect2(28, 533, 140, 83)
var centers: Array = []
var actions: Array[String] = []
var price := 0
var pointer := Vector2.ZERO
var clock := 0.0

func _ready() -> void:
	var coin := preload("res://scripts/hud_pixels.gd").new()
	coin.icon = "gold"
	coin.tint = Palette.GOLD
	coin.size = Vector2(20, 20)
	coin.position = SELL.position + Vector2(105, 30)
	add_child(coin)

func _process(delta: float) -> void:
	if visible:
		clock += delta
		queue_redraw()

func _draw() -> void:
	draw_circle(pointer + Vector2(0, 26), 30, Color(0, 0, 0, 0.32))
	for i in actions.size():
		var color := Color("aa8b6860")
		match actions[i]:
			"merge": color = Color("70ed8d")
			"fuse": color = Color("ff556d")
			"move": pass
			_: continue
		draw_arc(centers[i], 39, 0, TAU, 40, color, 3)
		if actions[i] != "move":
			draw_arc(centers[i], 43 + 3*sin(clock*6), 0, TAU, 40, Palette.GOLD, 2)
	draw_rect(SELL, Palette.PANEL)
	draw_rect(SELL, Palette.GOLD, false, 2)
	draw_string(ThemeDB.fallback_font, SELL.position + Vector2(13, 50), "Bán   %d" % price, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.GOLD)
