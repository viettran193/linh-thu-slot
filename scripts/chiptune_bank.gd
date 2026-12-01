extends RefCounted

# All times are in seconds. Render each distinct note once, then mix the score
# into PCM. No oscillator or music sequencer runs during a battle.
const RATE := 22050
enum Voice { PLUCK, BASS, BELL, SQUARE, DRUM, NOISE, FALL }
# MIDI notes, spacing, duration and instrument.
const PHRASES := {
	"ui_click": [[76], 0.0, 0.085, Voice.PLUCK],
	"coin_clink": [[88, 95], 0.075, 0.18, Voice.BELL],
	"level_up": [[67, 72, 74, 79], 0.085, 0.24, Voice.BELL],
	"drag_pick": [[69], 0.0, 0.055, Voice.SQUARE],
	"drag_drop": [[46], 0.0, 0.10, Voice.DRUM],
	"linh_chau_tick": [[74, 81], 0.05, 0.16, Voice.BELL],
	"spin_tick": [[87], 0.0, 0.035, Voice.NOISE],
	"reel_stop": [[55], 0.0, 0.13, Voice.DRUM],
	"match_chime": [[72, 76, 79, 81], 0.075, 0.23, Voice.PLUCK],
	"jackpot_roll": [[72, 76, 79, 81, 84, 88, 91, 96], 0.065, 0.27, Voice.BELL],
	"hit": [[51], 0.0, 0.125, Voice.DRUM],
	"boss_roar": [[37, 31], 0.12, 0.41, Voice.DRUM],
	"unit_ko": [[62, 55, 48], 0.065, 0.13, Voice.FALL],
	"fusion_fanfare": [[60, 67, 72, 76, 79, 84], 0.10, 0.32, Voice.SQUARE],
	"victory": [[72, 76, 79, 84, 81, 84], 0.115, 0.28, Voice.BELL],
	"defeat": [[67, 63, 60], 0.17, 0.27, Voice.PLUCK],
}
# Each row is one two-beat figure in C major pentatonic. Zero is a rest.
const AIR := [
	72,0,76,0, 79,0,0,0, 81,79,76,0, 74,0,0,0,
	67,0,72,74, 76,0,0,0, 79,0,74,0, 72,0,0,0,
	76,0,79,81, 84,0,0,0, 81,0,79,0, 76,0,0,0,
	74,0,67,0, 69,0,72,0, 74,76,74,0, 72,0,0,0,
]
const BATTLE := [
	72,0,79,72, 76,79,81,0, 79,74,0,67, 74,76,79,0,
	72,76,79,0, 84,81,79,76, 74,0,69,74, 79,0,76,0,
	81,0,84,81, 79,76,79,0, 74,79,81,0, 84,0,86,84,
	81,79,76,72, 74,0,67,74, 76,79,74,0, 72,0,0,0,
]
const ROOTS := [48, 43, 45, 48, 45, 43, 38, 48]
var notes := {}
var noise := RandomNumberGenerator.new()

func _note(voice: Voice, midi: int, seconds: float) -> PackedFloat32Array:
	var count := maxi(2, roundi(seconds * RATE))
	var key := Vector3i(voice, midi, count)
	if notes.has(key):
		return notes[key]
	var data := PackedFloat32Array()
	data.resize(count)
	noise.seed = midi * 65537 + count
	var step := 440.0 * pow(2.0, (midi - 69) / 12.0) / RATE
	var phase := 0.0
	var attack := minf(0.007, seconds * 0.11)
	var decay := seconds * 0.39
	var sustain := 0.22 if voice != Voice.BASS else 0.48
	var release := seconds * 0.48
	var filtered_noise := 0.0
	for i in count:
		var t := i / float(RATE)
		var progress := i / float(count - 1)
		var envelope := lerpf(1.0, sustain, clampf((t - attack) / decay, 0.0, 1.0))
		envelope *= minf(1.0, t / attack) * minf(1.0, (count - 1 - i) / (RATE * release))
		var wave := 0.0
		match voice:
			Voice.PLUCK:
				wave = (1.0 - 4.0 * absf(phase - 0.5)) * 0.83 + 0.17 * sin(TAU * 2.0 * phase)
			Voice.BASS, Voice.FALL:
				wave = sin(TAU * phase)
			Voice.BELL:
				wave = 0.75 * sin(TAU * phase) + 0.25 * sin(TAU * phase * 2)
			Voice.SQUARE:
				# Band-limited square from its first three odd harmonics.
				wave = (sin(TAU * phase) + sin(3 * TAU * phase) / 3 + sin(5 * TAU * phase) / 5) * 0.79
			Voice.DRUM, Voice.NOISE:
				filtered_noise = lerpf(filtered_noise, noise.randf_range(-1, 1), 0.53)
				wave = filtered_noise if voice == Voice.NOISE else sin(TAU * phase) * 0.76 + filtered_noise * 0.52
		data[i] = wave * envelope
		var speed := 2.4 - 2.05 * progress if voice == Voice.DRUM else 1.0
		if voice == Voice.FALL:
			speed = 1.0 - 0.38 * progress
		phase = fmod(phase + step * speed, 1.0)
	notes[key] = data
	return data

func _mix(track: PackedFloat32Array, start: float, note: PackedFloat32Array, gain: float) -> void:
	var offset := roundi(start * RATE)
	for i in mini(note.size(), track.size() - offset):
		track[offset + i] += note[i] * gain

func _encode(track: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(track.size() * 2)
	for i in track.size():
		pcm.encode_s16(i * 2, roundi(clampf(track[i] * 0.78, -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = pcm
	if loop:
		wav.loop_end = track.size()
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return wav

func effect(id: String) -> AudioStreamWAV:
	var phrase: Array = PHRASES[id]
	var melody: Array = phrase[0]
	var spacing: float = phrase[1]
	var duration: float = phrase[2]
	var track := PackedFloat32Array()
	track.resize(roundi((melody.size() - 1) * spacing * RATE) + roundi(duration * RATE))
	for i in melody.size():
		_mix(track, i * spacing, _note(phrase[3], melody[i], duration), 0.52)
	return _encode(track)

func music(boss: bool) -> AudioStreamWAV:
	var beat := 0.42 if boss else 0.55
	var melody := BATTLE if boss else AIR
	var track := PackedFloat32Array()
	track.resize(roundi(32 * beat * RATE))
	for i in melody.size():
		var start := i * beat * 0.5
		if melody[i] > 0:
			_mix(track, start, _note(Voice.PLUCK, melody[i], beat * 0.88), 0.55)
		if i % 8 == 0 or (boss and i % 8 == 4):
			_mix(track, start, _note(Voice.BASS, ROOTS[i >> 3], beat * 1.8), 0.30)
		if boss and i % 2 == 0:
			var downbeat := i % 4 == 0
			_mix(track, start, _note(Voice.DRUM if downbeat else Voice.NOISE, 42, 0.14), 0.38 if downbeat else 0.22)
	return _encode(track, true)
