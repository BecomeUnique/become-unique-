class_name Sfx
extends Node
## All sound is synthesised at start-up; there are no audio files.

const RATE := 22050

var _players := {}


func _ready() -> void:
	_add("drone", _drone(), -15.0, true)
	_add("block", _noise(1.8, 0.018, 0.9), -5.0)
	_add("plate", _tone(196.0, 1.1), -11.0)
	_add("split", _tone(98.0, 2.2), -7.0)
	_add("exit", _tone(392.0, 2.4), -12.0)
	_add("lost", _noise(0.9, 0.12, 0.5), -10.0)
	_add("step", _noise(0.09, 0.22, 0.03), -24.0)


func play(sound: String) -> void:
	_players[sound].play()


func _add(sound: String, samples: PackedFloat32Array, volume: float, loop := false) -> void:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	var node := AudioStreamPlayer.new()
	node.stream = stream
	node.volume_db = volume
	add_child(node)
	_players[sound] = node


## Low-pass filtered noise: stone on stone.
func _noise(length: float, cutoff: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var a := 0.0
	var b := 0.0
	for i: int in out.size():
		var t := float(i) / RATE
		a += (rng.randf_range(-1, 1) - a) * cutoff
		b += (a - b) * cutoff * 2.0
		out[i] = b * 0.9 / sqrt(cutoff) * minf(t * 20.0, 1.0) * exp(-t / decay) * (1.0 - t / length)
	return out


func _tone(pitch: float, length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	for i: int in out.size():
		var t := float(i) / RATE
		var wave := sin(TAU * pitch * t) + 0.5 * sin(TAU * pitch * 1.498 * t) + 0.25 * sin(TAU * pitch * 2.003 * t)
		out[i] = wave * 0.5 * minf(t * 60.0, 1.0) * exp(-t * 4.0 / length) * (1.0 - t / length)
	return out


## Whole numbers of cycles in 8 seconds, so it loops without a click.
func _drone() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(RATE * 8)
	for i: int in out.size():
		var t := float(i) / RATE
		var swell := 0.7 + 0.3 * sin(TAU * t / 8.0)
		out[i] = 0.3 * swell * (sin(TAU * 55.0 * t) + 0.6 * sin(TAU * 55.25 * t) + 0.4 * sin(TAU * 82.5 * t) * swell)
	return out
