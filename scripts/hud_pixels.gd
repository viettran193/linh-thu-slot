extends Control

# Monochrome pixel masks use the same geometry for the arena and tooltip.
const MASKS := {
	"sound_all": ["00001000100","00011010010","01111001001","01111001001","01111001001","00011010010","00001000100"],
	"sound_effects": ["00001000000","00011000000","01111000000","01111000110","01111000110","00011000000","00001000000"],
	"sound_off": ["00001000002","00011000020","01111000200","01111002000","01111020000","00011200000","00002000000"],
	"lock": ["0011100","0100010","0100010","1111111","1110111","1110111","1111111"],
	"shield": ["1111111","1100011","1100011","1100011","0110110","0011100","0001000"],
	"gold": ["0011100", "0111110", "1101011", "1101011", "1101011", "0111110", "0011100"],
	"heart": ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"],
	"sword": ["0000001", "0000011", "0000110", "0101100", "0011000", "0110100", "1100000"],
	"copies": ["0011111", "0010001", "1111111", "1000111", "1000100", "1000100", "1111100"],
	"blessing": ["0001000", "0011100", "1011101", "1111111", "0111110", "0011100", "0001000"],
	"roar": ["0001000", "0011000", "0011100", "1011110", "1111111", "1111111", "0111110"],
	"star": ["0001000", "0001000", "1111111", "0111110", "0011100", "0110110", "0100010"],
}

var icon := ""
var tint := Color.WHITE
var rating := 0
var fusion := false
var pixel := 2.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_rating(value: int, luminous: bool) -> void:
	if rating != value or fusion != luminous:
		rating = value
		fusion = luminous
		queue_redraw()

func _draw() -> void:
	if not icon.is_empty():
		var rows: Array = MASKS[icon]
		_paint(icon, (size - Vector2(rows[0].length(), rows.size()) * pixel) * 0.5, tint)
		return
	var origin := (size - Vector2(27, 7) * pixel) * 0.5
	for index in 3:
		var at := origin + Vector2(index * 10 * pixel, 0)
		if fusion:
			_paint("star", at + Vector2(0, pixel), Color("a36627"))
		_paint("star", at, (Color("fff1a0") if fusion else Color("efbd4d")) if index < rating else Color("626065"))

func _paint(key: String, at: Vector2, color: Color) -> void:
	var rows: Array = MASKS[key]
	at = at.round()
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != "0":
				draw_rect(Rect2(at + Vector2(x, y) * pixel, Vector2.ONE * pixel), Color("ff746a") if rows[y][x] == "2" else color)
