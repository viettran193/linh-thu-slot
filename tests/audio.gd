extends SceneTree

const Bank = preload("res://scripts/chiptune_bank.gd")
const Audio = preload("res://scripts/audio_manager.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func verify_pcm(wav: AudioStreamWAV, id: String) -> void:
	check(wav.format == AudioStreamWAV.FORMAT_16_BITS and not wav.stereo and wav.mix_rate == 22050, id + " uses mono PCM16 at 22050 Hz")
	var data := wav.data
	var peak := 0
	for i in range(0, data.size(), 2):
		peak = maxi(peak, absi(data.decode_s16(i)))
	check(peak > 500 and peak < 32767, id + " is audible and has headroom")
	check(data.decode_s16(0) == 0 and data.decode_s16(data.size()-2) == 0, id + " has silent endpoints")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var bank := Bank.new()
	for id in Bank.PHRASES:
		var effect := bank.effect(id)
		verify_pcm(effect, id)
		check(effect.loop_mode == AudioStreamWAV.LOOP_DISABLED, id + " plays once")
	for boss in [false, true]:
		var track := bank.music(boss)
		verify_pcm(track, "boss" if boss else "normal")
		check(track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.loop_begin == 0 and track.loop_end * 2 == track.data.size(), "The loop covers every frame")
		check(absf(track.get_length() - (13.44 if boss else 17.6)) < 0.001, "Tempo and duration match the score")
	var audio := Audio.new()
	root.add_child(audio)
	check(audio.silent_driver and audio.effects.is_empty(), "Headless bypasses audio startup")
	check(audio.voices.size() == 8 and audio.music.size() == 2, "Audio pools have fixed size")
	var heard: Array[String] = []
	audio.cue_requested.connect(func(id): heard.append(id))
	audio.play("hit")
	check(heard.is_empty(), "Pre-gesture input stays silent")
	audio.unlock()
	audio.play("ui_click")
	audio.cycle_mode()
	audio.set_boss_mood(true)
	audio.play("hit")
	audio.cycle_mode()
	audio.play("coin_clink")
	audio.cycle_mode()
	check(audio.mode == Audio.Mode.ALL and audio.boss_mood and heard == ["ui_click","hit"], "Effects and music gating are independent")
	for player in audio.music + audio.voices:
		check(not player.playing, "Dummy driver never receives playback")
	audio.free()
	print("Audio: 16 effects, 2 seamless loops, modes and headless guard; %d failures" % failures)
	quit(int(failures > 0))
