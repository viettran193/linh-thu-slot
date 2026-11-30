extends Control

const Combat = preload("res://combat.gd")
const SKILL_DURATION := 0.62
const SKILL_COLORS := [Color("7fffd3"), Color("91d4ff"), Color("ffae63"), Color("ffc0e4")]
const SKILL_SOUNDS: Array[AudioStream] = [
	preload("res://audio/long-kich.wav"),
	preload("res://audio/huyen-giap.wav"),
	preload("res://audio/phuong-hoa.wav"),
	preload("res://audio/linh-vu.wav"),
]
const SKILL_VOLUME_DB := -13.0  # Leave headroom for all four sounds to overlap.
const GOLD := Color("ffd17d")
const RED := Color("e04647")
const NORMAL := Color("849fc7")
const ROAR_LENGTH := 0.75
const ENRAGE_LENGTH := 1.0

var boss := false
var enraged := false
var roar_left := 0.0
var enrage_left := 0.0
var attack_left := 0.0
var attack_length := 1.0
var skill_left := 0.0
var skill_mask := 0
var skill_players: Array[AudioStreamPlayer] = []
var callout := Label.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 112
	add_child(callout)
	callout.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callout.add_theme_font_size_override("font_size", 16)
	callout.add_theme_color_override("font_color", GOLD)
	callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stream in SKILL_SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = SKILL_VOLUME_DB
		add_child(player)
		skill_players.append(player)
	set_process(false)


func set_enemy(is_boss: bool) -> void:
	boss = is_boss
	enraged = false
	roar_left = 0.0
	enrage_left = 0.0
	attack_left = 0.0
	skill_left = 0.0
	skill_mask = 0
	for player in skill_players:
		player.stop()
	callout.text = ""
	set_process(false)
	queue_redraw()


func roar() -> void:
	roar_left = ROAR_LENGTH
	set_process(true)


func enrage() -> void:
	enraged = true
	enrage_left = ENRAGE_LENGTH
	set_process(true)


func attack(interval: float) -> void:
	attack_length = interval * 0.58
	attack_left = attack_length
	set_process(true)


func play_skills(mask: int) -> void:
	skill_mask = mask
	skill_left = SKILL_DURATION
	for kind in skill_players.size():
		if (mask & (1 << kind)) != 0:
			skill_players[kind].play()
	queue_redraw()
	set_process(true)


func _process(delta: float) -> void:
	roar_left = maxf(0.0, roar_left - delta)
	enrage_left = maxf(0.0, enrage_left - delta)
	attack_left = maxf(0.0, attack_left - delta)
	skill_left = maxf(0.0, skill_left - delta)
	var text := "CUỒNG NỘ!" if enrage_left > 0.0 else ""
	if roar_left > 0.0:
		text += "  ·  GẦM!" if not text.is_empty() else "GẦM!"
	if callout.text != text:
		callout.text = text
	queue_redraw()
	set_process(roar_left > 0.0 or enrage_left > 0.0 or attack_left > 0.0 or skill_left > 0.0)


func _draw() -> void:
	var origin := Vector2(size.x * 0.5, 66)
	var stride := sin(PI * attack_left / attack_length) * 8.0
	if enraged:
		draw_circle(origin, 45, Color(1, 0.08, 0.08, 0.18), true, -1, true)
		draw_arc(origin, 44, 0, TAU, 48, Color("ff5a58"), 2.0, true)
	if roar_left > 0.0:
		var progress := 1.0 - roar_left / ROAR_LENGTH
		for ring in range(3):
			var spread := progress * 125.0 - ring * 15.0
			if spread > 0:
				draw_arc(origin, 33.0 + spread, 0, TAU, 56, Color(1, 0.73, 0.33, (1.0 - progress) * 0.8), 2.0, true)
	var scale_factor := 2.0 if boss else 1.0
	draw_set_transform(origin + Vector2(0, stride), 0.0, Vector2.ONE * (scale_factor + stride * 0.016))
	var skin := RED if boss else NORMAL
	var trim := GOLD if boss else NORMAL.lightened(0.25)
	draw_colored_polygon(PackedVector2Array([Vector2(-19, -4), Vector2(-22, -17), Vector2(-10, -13), Vector2(10, -13), Vector2(22, -17), Vector2(19, -4), Vector2(16, 13), Vector2(0, 19), Vector2(-16, 13)]), skin)
	for side in [-1, 1]:
		draw_colored_polygon(PackedVector2Array([Vector2(side * 8, -9), Vector2(side * 14, -20), Vector2(side * 15, -9)]), trim)
		draw_line(Vector2(side * 4, -1), Vector2(side * 12, -5), Color("241825"), 2.5, true)
		draw_circle(Vector2(side * 9, 0), 2.2, trim, true, -1, true)
		draw_colored_polygon(PackedVector2Array([Vector2(side * 4, 6), Vector2(side * 10, 7), Vector2(side * 7, 13)]), trim)
	draw_line(Vector2(-4, 13), Vector2(4, 13), Color("241825"), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	if skill_left > 0.0:
		_draw_skills()


func _draw_skills() -> void:
	var progress := 1.0 - skill_left / SKILL_DURATION
	var opacity := smoothstep(0.0, 0.1, progress) * (1.0 - smoothstep(0.62, 1.0, progress))
	var font := get_theme_default_font()
	var lane := size.x / Combat.SKILL_NAMES.size()
	for kind in Combat.SKILL_NAMES.size():
		if (skill_mask & (1 << kind)) == 0:
			continue
		var ink: Color = SKILL_COLORS[kind]
		ink.a = opacity
		var scale_factor := minf(1.0, lane / 80.0)
		draw_set_transform(Vector2(lane * (kind + 0.5), 62), 0.0, Vector2.ONE * scale_factor)
		match kind:
			Combat.THANH_LONG:
				# Three slashes sweep diagonally across the lane.
				for claw in range(3):
					var offset := Vector2(claw * 6.0 - 6.0, claw * 9.0 - 9.0)
					var start := Vector2(-24, 21) + offset
					var tip := Vector2(24, -21) + offset
					var head := minf(1.0, progress * 2.7)
					draw_line(start.lerp(tip, maxf(0.0, head - 0.72)), start.lerp(tip, head), ink, 4.0 - claw, true)
			Combat.HUYEN_VU:
				var radius := lerpf(12.0, 25.0, minf(1.0, progress * 4.0))
				draw_circle(Vector2.ZERO, radius, Color(ink, ink.a * 0.23), true, -1, true)
				draw_arc(Vector2.ZERO, radius, PI / 6.0, TAU + PI / 6.0, 7, ink, 3.0, true)
				draw_arc(Vector2.ZERO, radius + 9.0 * progress, PI / 6.0, TAU + PI / 6.0, 7, Color(ink, ink.a * 0.45), 1.5, true)
			Combat.CHU_TUOC:
				for plume in range(3):
					var center := Vector2((plume - 1) * 10.0, 8.0 - 21.0 * progress)
					draw_arc(center, 14.0 + plume * 2.0, -PI * 0.82, PI * 0.26, 16, ink, 5.0 - plume, true)
				for ember in range(6):
					var lift := fposmod(progress + ember * 0.16, 1.0)
					draw_circle(Vector2((ember - 2.5) * 9.0, 16.0 - lift * 48.0), 2.5 - lift, ink, true, -1, true)
			Combat.KY_LAN:
				draw_arc(Vector2(0, 17), 7.0 + progress * 25.0, 0.0, TAU, 32, Color(ink, ink.a * 0.55), 2.0, true)
				for spark in range(3):
					var point := Vector2((spark - 1) * 17.0, 15.0 - progress * 41.0 - (1 - absi(spark - 1)) * 11.0)
					draw_line(point - Vector2(5, 0), point + Vector2(5, 0), ink, 2.5, true)
					draw_line(point - Vector2(0, 5), point + Vector2(0, 5), ink, 2.5, true)
		draw_set_transform(Vector2.ZERO)
		draw_string(font, Vector2(lane * kind, 105), Combat.SKILL_NAMES[kind], HORIZONTAL_ALIGNMENT_CENTER, lane, 14, ink)
