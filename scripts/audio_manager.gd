extends Node

const Bank = preload("res://scripts/chiptune_bank.gd")
enum Mode { ALL, EFFECTS, OFF }
const MUSIC_DB := -16.5
const FADE_SECONDS := 0.48
const OVERRIDES := ["res://assets/audio/bgm.ogg", "res://assets/audio/bgm_boss.ogg"]
signal cue_requested(id: String)

var mode := Mode.ALL
var unlocked := false
var boss_mood := false
var silent_driver := false
var effects: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var music: Array[AudioStreamPlayer] = []
var fade: Tween
var next_voice := 0
var pitch_rng := RandomNumberGenerator.new()

func _ready() -> void:
	silent_driver = DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy"
	for i in 8:
		voices.append(_player())
	for i in 2:
		music.append(_player())
	if silent_driver:
		return
	var bank := Bank.new()
	for id in Bank.PHRASES:
		effects[id] = bank.effect(id)
	for i in music.size():
		var path: String = OVERRIDES[i]
		if ResourceLoader.exists(path, "AudioStreamOggVorbis"):
			var override := load(path) as AudioStreamOggVorbis
			override.loop = true
			music[i].stream = override
		else:
			music[i].stream = bank.music(i == 1)
	pitch_rng.randomize()

func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	return player

func unlock() -> void:
	if not unlocked:
		unlocked = true
		_update_music()

func cycle_mode() -> void:
	mode = (int(mode) + 1) % Mode.size() as Mode
	if mode == Mode.OFF:
		for player in voices:
			player.stop()
	_update_music()

func set_boss_mood(value: bool) -> void:
	if value != boss_mood:
		boss_mood = value
		_update_music()

func _update_music() -> void:
	if fade != null:
		fade.kill()
	if silent_driver or not unlocked:
		return
	if mode != Mode.ALL:
		for player in music:
			player.stop()
		return
	var target := music[int(boss_mood)]
	var previous := music[int(not boss_mood)]
	if not target.playing:
		target.volume_linear = 0
		target.play()
	fade = create_tween().set_parallel()
	fade.tween_property(target, "volume_linear", db_to_linear(MUSIC_DB), FADE_SECONDS)
	if previous.playing:
		fade.tween_property(previous, "volume_linear", 0.0, FADE_SECONDS)
		fade.chain().tween_callback(previous.stop)

func play(id: String, pitch: float = 1.0) -> void:
	if not unlocked or mode == Mode.OFF:
		return
	cue_requested.emit(id)
	if silent_driver:
		return
	var player := voices[next_voice]
	for offset in voices.size():
		var index := (next_voice + offset) % voices.size()
		if not voices[index].playing:
			next_voice = index
			player = voices[index]
			break
	next_voice = (next_voice + 1) % voices.size()
	player.stream = effects[id]
	player.pitch_scale = pitch_rng.randf_range(0.92, 1.08) if id == "hit" else pitch
	player.volume_db = -9 if id in ["spin_tick", "hit"] else -4
	player.play()
