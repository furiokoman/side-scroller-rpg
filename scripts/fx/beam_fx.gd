extends Node2D
## Visual for beams (Sonnenlanze, fusion core beams).
## Instant beams fade out over `life` seconds. A held beam (`hold = true`,
## the player's sustained Sonnenlanze) stays at full strength and follows
## the player until release() is called, then fades.
## tier: 0 Sonnenlanze, 1 Gleißende Lanze (arrowheads of light run along it),
## 2 Zenitlanze (sun rays along the edges), 3 Urlicht. The hitbox never grows
## with the tier; only the glow does.
## Shape: a lance. A sun with rays at the grip, a straight shaft, a long tip.

var facing := 1.0
var length := 900.0
var height := 60.0
var color := Color(1.0, 0.78, 0.28)
var core := Color.WHITE
var tier := 0
var hold := false
var life := LIFE
var _t := 0.0
var _anim := 0.0
const LIFE := 0.45
## Outer glow size (x thickness) per tier.
const GLOW := [1.5, 2.1, 2.8, 3.3]
## How far the sun at the grip may reach back over the player (px).
const MUZZLE_BACK := 67.0


func _ready() -> void:
	z_index = 35


func release() -> void:
	hold = false
	_t = 0.0
	life = LIFE


func _process(delta: float) -> void:
	_anim += delta
	if not hold:
		_t += delta
		if _t >= life:
			queue_free()
	queue_redraw()


func _draw() -> void:
	var k := 0.0 if hold else _t / life
	var a := 1.0 - k * k
	var h := height * (1.0 - 0.6 * k)
	if hold:
		h *= 1.0 + 0.06 * sin(_anim * 38.0)   # flicker while it's held
	# Thick beams: the sun moves forward so it doesn't swallow the player.
	var ball := h * 0.8 * (1.0 + 0.25 * tier)
	var start := clampf(ball - MUZZLE_BACK, 0.0, length * 0.5)
	var body := length - start
	var x0 := start if facing > 0 else -length
	var glow: float = GLOW[clampi(tier, 0, GLOW.size() - 1)]
	Ink.rect(self, Rect2(x0, -h * glow * 0.5, body, h * glow), Color(color, 0.22 * a))
	if tier >= 1:
		Ink.rect(self, Rect2(x0, -h * glow * 0.35, body, h * glow * 0.7), Color(color, 0.2 * a))
	Ink.rect(self, Rect2(x0, -h * 0.5, body, h), Color(color, 0.8 * a))
	Ink.rect(self, Rect2(x0, -h * 0.18, body, h * 0.36), Color(core, a))
	# Tip: the shaft runs out in a long point
	var tip_len := h * 1.6
	var end := facing * length
	Ink.poly(self, PackedVector2Array([Vector2(end, -h * 0.95), Vector2(end + facing * tip_len, 0), Vector2(end, h * 0.95)]), Color(color, 0.8 * a))
	Ink.poly(self, PackedVector2Array([Vector2(end, -h * 0.4), Vector2(end + facing * tip_len * 0.75, 0), Vector2(end, h * 0.4)]), Color(core, a))
	# Sun at the grip
	var grip := Vector2(facing * start, 0)
	var n := 10 + 2 * tier
	for i in n:
		var d := Vector2.from_angle(_anim * 2.0 + i * TAU / n)
		var ln := ball * (1.35 if i % 2 == 0 else 1.15)
		Ink.poly(self, PackedVector2Array([grip + d * ball * 0.7 + d.orthogonal() * ball * 0.14, grip + d * ln, grip + d * ball * 0.7 - d.orthogonal() * ball * 0.14]), Color(color, 0.75 * a))
	Ink.disc(self, grip, ball * 0.85, Color(color, 0.75 * a))
	Ink.disc(self, grip, ball * 0.45, Color(core, 0.9 * a))
	if tier >= 1:
		_draw_heads(h, a, start)
	if tier >= 2:
		_draw_rays(h, a, start)


## Gleißende Lanze: arrowheads of light travelling along the shaft.
func _draw_heads(h: float, a: float, start: float) -> void:
	var gap := maxf(160.0, h * 1.9)
	var shift := fmod(_anim * 900.0, gap)
	var n := mini(int((length - start) / gap) + 1, 60)
	for i in n:
		var x := start + i * gap + shift
		if x > length:
			break
		var rh := h * 0.8
		draw_polyline(PackedVector2Array([Vector2(facing * (x - rh * 0.8), -rh), Vector2(facing * x, 0), Vector2(facing * (x - rh * 0.8), rh)]), Color(core, 0.6 * a), 4.0)


## Zenitlanze: sun rays standing out along both edges.
func _draw_rays(h: float, a: float, start: float) -> void:
	var seg := maxf(70.0, h * 0.6)
	var n := mini(int((length - start) / seg), 120)
	for side: float in [-1.0, 1.0]:
		for i in n:
			var x := start + (i + 0.5) * seg
			var ln := h * (0.35 + 0.25 * sin(_anim * 9.0 + i * 1.9 + side))
			Ink.poly(self, PackedVector2Array([Vector2(facing * (x - seg * 0.16), side * h * 0.5), Vector2(facing * (x + seg * 0.3), side * (h * 0.5 + ln)), Vector2(facing * (x + seg * 0.16), side * h * 0.5)]), Color(color.lightened(0.3), 0.7 * a))
