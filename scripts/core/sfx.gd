extends Node
## Autoload "Sfx": all sound effects are synthesized at startup (no audio
## files). Each sound is a short list of "voices" (tone sweeps / noise)
## rendered into an AudioStreamWAV.
##
##   Sfx.play("hit")            # random slight pitch variation
##   Sfx.play("levelup", 1.0)   # fixed pitch
##   Sfx.muted = true

const MIX_RATE := 22050
const POOL_SIZE := 12

## name -> list of voices
##   wave: "sine" | "square" | "saw" | "noise" | "voice"
##   f0 -> f1: frequency sweep (Hz), t: start offset, d: duration, v: volume
##   voice: buzzy saw with vibrato through vowel formants (fm: [Hz, ...]),
##          held at full volume (a shout) instead of decaying
const SOUNDS := {
	"swing":     [{"wave": "noise", "f0": 1800, "f1": 600, "d": 0.09, "v": 0.35}],
	"hit":       [{"wave": "noise", "f0": 900, "f1": 200, "d": 0.08, "v": 0.6},
				  {"wave": "square", "f0": 220, "f1": 90, "d": 0.07, "v": 0.3}],
	"crit":      [{"wave": "noise", "f0": 2000, "f1": 300, "d": 0.12, "v": 0.6},
				  {"wave": "square", "f0": 660, "f1": 330, "d": 0.12, "v": 0.3}],
	"hurt":      [{"wave": "square", "f0": 300, "f1": 80, "d": 0.2, "v": 0.45},
				  {"wave": "noise", "f0": 600, "f1": 100, "d": 0.15, "v": 0.3}],
	"jump":      [{"wave": "square", "f0": 260, "f1": 520, "d": 0.1, "v": 0.18}],
	"dash":      [{"wave": "noise", "f0": 400, "f1": 3000, "d": 0.14, "v": 0.35}],
	"shot":      [{"wave": "square", "f0": 900, "f1": 300, "d": 0.12, "v": 0.22}],
	"wave":      [{"wave": "saw", "f0": 200, "f1": 900, "d": 0.25, "v": 0.3},
				  {"wave": "noise", "f0": 2500, "f1": 800, "d": 0.25, "v": 0.25}],
	"beam":      [{"wave": "saw", "f0": 120, "f1": 160, "d": 0.6, "v": 0.35},
				  {"wave": "noise", "f0": 1500, "f1": 400, "d": 0.6, "v": 0.3},
				  {"wave": "sine", "f0": 60, "f1": 40, "d": 0.6, "v": 0.4}],
	# Charging hum (played repeatedly, pitch rises with the charge).
	"charge":    [{"wave": "sine", "f0": 220, "f1": 330, "d": 0.22, "v": 0.22},
				  {"wave": "saw", "f0": 110, "f1": 165, "d": 0.22, "v": 0.1},
				  {"wave": "noise", "f0": 2500, "f1": 3500, "d": 0.18, "v": 0.08}],
	"explosion": [{"wave": "noise", "f0": 800, "f1": 60, "d": 0.4, "v": 0.6},
				  {"wave": "sine", "f0": 90, "f1": 30, "d": 0.4, "v": 0.5}],
	"aura":      [{"wave": "saw", "f0": 80, "f1": 300, "d": 0.5, "v": 0.3},
				  {"wave": "noise", "f0": 300, "f1": 3000, "d": 0.5, "v": 0.3},
				  {"wave": "square", "f0": 440, "f1": 880, "t": 0.2, "d": 0.3, "v": 0.15}],
	"enemy_die": [{"wave": "square", "f0": 400, "f1": 60, "d": 0.25, "v": 0.3},
				  {"wave": "noise", "f0": 1200, "f1": 200, "d": 0.2, "v": 0.3}],
	"orb":       [{"wave": "sine", "f0": 1200, "f1": 1800, "d": 0.06, "v": 0.18}],
	"levelup":   [{"wave": "square", "f0": 523, "f1": 523, "d": 0.1, "v": 0.2},
				  {"wave": "square", "f0": 659, "f1": 659, "t": 0.1, "d": 0.1, "v": 0.2},
				  {"wave": "square", "f0": 784, "f1": 784, "t": 0.2, "d": 0.1, "v": 0.2},
				  {"wave": "square", "f0": 1047, "f1": 1047, "t": 0.3, "d": 0.25, "v": 0.22}],
	"pick":      [{"wave": "square", "f0": 784, "f1": 1568, "d": 0.12, "v": 0.2}],
	"warning":   [{"wave": "square", "f0": 440, "f1": 440, "d": 0.18, "v": 0.25},
				  {"wave": "square", "f0": 330, "f1": 330, "t": 0.22, "d": 0.18, "v": 0.25},
				  {"wave": "square", "f0": 440, "f1": 440, "t": 0.44, "d": 0.18, "v": 0.25},
				  {"wave": "square", "f0": 330, "f1": 330, "t": 0.66, "d": 0.18, "v": 0.25}],
	"victory":   [{"wave": "square", "f0": 392, "f1": 392, "d": 0.12, "v": 0.2},
				  {"wave": "square", "f0": 523, "f1": 523, "t": 0.12, "d": 0.12, "v": 0.2},
				  {"wave": "square", "f0": 659, "f1": 659, "t": 0.24, "d": 0.12, "v": 0.2},
				  {"wave": "square", "f0": 784, "f1": 784, "t": 0.36, "d": 0.4, "v": 0.22},
				  {"wave": "sine", "f0": 392, "f1": 392, "t": 0.36, "d": 0.4, "v": 0.2}],
	"gameover":  [{"wave": "square", "f0": 392, "f1": 370, "d": 0.25, "v": 0.2},
				  {"wave": "square", "f0": 330, "f1": 311, "t": 0.25, "d": 0.25, "v": 0.2},
				  {"wave": "square", "f0": 262, "f1": 196, "t": 0.5, "d": 0.6, "v": 0.22}],
	"no":        [{"wave": "square", "f0": 160, "f1": 140, "d": 0.12, "v": 0.2}],
	# Transformation scream ("AAAH!"), replayed while powering up.
	"scream":    [{"wave": "voice", "f0": 190, "f1": 230, "d": 0.5, "v": 0.5, "fm": [750, 1200, 2600]},
				  {"wave": "voice", "f0": 95, "f1": 115, "d": 0.5, "v": 0.25, "fm": [700, 1100]},
				  {"wave": "noise", "f0": 3000, "f1": 3500, "d": 0.5, "v": 0.06}],
}

var muted := false
var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_play := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	for sound: String in SOUNDS:
		_streams[sound] = _render(SOUNDS[sound])


## Plays a sound. pitch < 0 = small random variation.
func play(sound: String, pitch := -1.0) -> void:
	if muted or not _streams.has(sound):
		return
	# Don't stack the same sound more than once per 30 ms.
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sound, -1000)) < 30:
		return
	_last_play[sound] = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch if pitch > 0.0 else randf_range(0.92, 1.08)
	p.play()


func toggle_mute() -> void:
	muted = not muted
	if muted:
		for p in _players:
			p.stop()


func _render(voices: Array) -> AudioStreamWAV:
	var length := 0.0
	for v: Dictionary in voices:
		length = maxf(length, float(v.get("t", 0.0)) + float(v.d))
	var n := int(length * MIX_RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(n)
	for v: Dictionary in voices:
		var start := int(float(v.get("t", 0.0)) * MIX_RATE)
		var count := int(float(v.d) * MIX_RATE)
		var phase := 0.0
		var noise_val := 0.0
		var noise_t := 0.0
		# Formant resonators for "voice": [b0, a1, a2, y1, y2] per formant.
		var res := []
		for fm in v.get("fm", []):
			var r := 0.94
			var w := TAU * float(fm) / MIX_RATE
			res.append([1.0 - r, 2.0 * r * cos(w), -r * r, 0.0, 0.0])
		for i in count:
			var k := float(i) / count
			var freq := lerpf(float(v.f0), float(v.f1), k)
			if v.wave == "voice":
				freq *= 1.0 + 0.03 * sin(TAU * 6.0 * i / MIX_RATE) + randf_range(-0.01, 0.01)
			phase += freq / MIX_RATE
			var s := 0.0
			match v.wave:
				"sine":
					s = sin(phase * TAU)
				"square":
					s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
				"saw":
					s = fmod(phase, 1.0) * 2.0 - 1.0
				"voice":
					var src := fmod(phase, 1.0) * 2.0 - 1.0 + randf_range(-0.15, 0.15)
					var out := 0.0
					for f: Array in res:
						var y: float = f[0] * src + f[1] * f[3] + f[2] * f[4]
						f[4] = f[3]
						f[3] = y
						out += y
					s = clampf(out * 0.4, -1.0, 1.0)
				"noise":
					# Sample-and-hold noise: freq controls the "color"
					noise_t += freq / MIX_RATE
					if noise_t >= 1.0:
						noise_t -= 1.0
						noise_val = randf_range(-1.0, 1.0)
					s = noise_val
			# Envelope: 5 ms attack, exponential-ish decay
			var env := minf(1.0, i / (0.005 * MIX_RATE)) * pow(1.0 - k, 1.6)
			if v.wave == "voice":
				# Held shout: soft attack, full body, short release.
				env = minf(1.0, i / (0.04 * MIX_RATE)) * minf(1.0, (count - i) / (0.08 * MIX_RATE))
			var idx := start + i
			if idx < n:
				buf[idx] += s * env * float(v.v)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
