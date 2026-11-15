class_name Sfx
extends Node
## Cartoon sound effects made from code (no audio files needed).
## Each sound is a list of segments: [start_hz, end_hz, seconds, wave, noise_amount].

const RATE := 22050

const SOUNDS := {
	"shoot": [[240.0, 90.0, 0.14, "sine", 0.35]],
	"stick": [[1100.0, 320.0, 0.07, "sine", 0.0]],
	"jump": [[300.0, 650.0, 0.12, "sine", 0.0]],
	"cluck": [[720.0, 480.0, 0.06, "square", 0.25], [0.0, 0.0, 0.03, "sine", 0.0], [560.0, 400.0, 0.1, "square", 0.25]],
	"corn": [[988.0, 988.0, 0.05, "square", 0.0], [1480.0, 1480.0, 0.11, "square", 0.0]],
	"checkpoint": [[523.0, 523.0, 0.08, "square", 0.0], [659.0, 659.0, 0.08, "square", 0.0], [784.0, 784.0, 0.16, "square", 0.0]],
	"oops": [[620.0, 110.0, 0.5, "sine", 0.0]],
	"win": [[523.0, 523.0, 0.12, "square", 0.0], [659.0, 659.0, 0.12, "square", 0.0], [784.0, 784.0, 0.12, "square", 0.0], [1046.0, 1046.0, 0.4, "square", 0.0]],
}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for sound_name in SOUNDS:
		_streams[sound_name] = _make(SOUNDS[sound_name])
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)


func play(sound_name: String) -> void:
	if not _streams.has(sound_name):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound_name]
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


static func _make(segments: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	for seg in segments:
		var f0: float = seg[0]
		var f1: float = seg[1]
		var n := int(RATE * float(seg[2]))
		var wave: String = seg[3]
		var noise: float = seg[4]
		var start := data.size()
		data.resize(start + n * 2)
		for i in n:
			var k := float(i) / n
			phase += TAU * lerpf(f0, f1, k) / RATE
			var s := sin(phase)
			if wave == "square":
				s = 0.6 * signf(s)
			if f0 == 0.0:
				s = 0.0  # silent gap
			s = lerpf(s, randf_range(-1.0, 1.0), noise)
			var env := minf(1.0, i / (RATE * 0.004)) * (1.0 - k * 0.8)
			data.encode_s16(start + i * 2, int(clampf(s * env * 0.5, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
