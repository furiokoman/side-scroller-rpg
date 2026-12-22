extends Node2D
## Visual for beams (Kamehameha, fusion core beams).
## Instant beams fade out over `life` seconds. A held beam (`hold = true`,
## the player's sustained Kamehameha) stays at full strength and follows
## the player until release() is called, then fades.
## tier: 0 Kamehameha, 1 Super-Kamehameha (light rings, bigger glow),
## 2 10×-Kamehameha (lightning, even bigger glow), 3 divine Kamehameha. The hitbox never grows
## with the tier; only the glow does.

var facing := 1.0
var length := 900.0
var height := 60.0
var color := Color(0.4, 0.8, 1.0)
var core := Color.WHITE
var tier := 0
var hold := false
var life := LIFE
var _t := 0.0
var _anim := 0.0
const LIFE := 0.45
## Outer glow size (x thickness) per tier.
const GLOW := [1.5, 2.1, 2.8, 3.3]
## How far the muzzle ball may reach back over the player (px).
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
	# Thick beams: the muzzle ball moves forward so it doesn't swallow the player.
	var ball := h * 0.8 * (1.0 + 0.25 * tier)
	var start := clampf(ball - MUZZLE_BACK, 0.0, length * 0.5)
	var body := length - start
	var x0 := start if facing > 0 else -length
	var glow: float = GLOW[clampi(tier, 0, GLOW.size() - 1)]
	draw_rect(Rect2(x0, -h * glow * 0.5, body, h * glow), Color(color, 0.22 * a))
	if tier >= 1:
		draw_rect(Rect2(x0, -h * glow * 0.35, body, h * glow * 0.7), Color(color, 0.2 * a))
	draw_rect(Rect2(x0, -h * 0.5, body, h), Color(color, 0.8 * a))
	draw_rect(Rect2(x0, -h * 0.18, body, h * 0.36), Color(core, a))
	draw_circle(Vector2(facing * start, 0), ball, Color(color, 0.7 * a))
	draw_circle(Vector2(facing * length, 0), h * 0.6 * (1.0 + 0.25 * tier), Color(color, 0.5 * a))
	if tier >= 1:
		_draw_rings(h, a, start)
	if tier >= 2:
		_draw_lightning(h, a, start)


## Super-Kamehameha: bright rings travelling along the beam.
func _draw_rings(h: float, a: float, start: float) -> void:
	var gap := maxf(160.0, h * 1.9)
	var shift := fmod(_anim * 900.0, gap)
	var n := mini(int((length - start) / gap) + 1, 60)
	for i in n:
		var x := start + i * gap + shift
		if x > length:
			break
		var p := Vector2(facing * x, 0)
		var rh := h * 0.85
		draw_arc(p, rh, 0.0, TAU, clampi(int(h / 6.0), 14, 64), Color(core, 0.55 * a), 3.0)
		draw_line(p + Vector2(0, -rh), p + Vector2(0, rh), Color(core, 0.35 * a), 2.0)


## 10×-Kamehameha: jagged lightning along the edges.
func _draw_lightning(h: float, a: float, start: float) -> void:
	var seg := maxf(70.0, h * 0.6)
	var n := mini(int((length - start) / seg), 120)
	var frame := int(_anim * (3.0 if Settings.reduce_flashes else 20.0))
	for side in [-1.0, 1.0]:
		var prev := Vector2(facing * start, side * h * 0.7)
		for i in range(1, n + 1):
			var r := float(absi((frame + i * 7919 + int(side) * 31) * 2654435761) % 1000) / 1000.0
			var p := Vector2(facing * (start + i * seg), side * h * (0.55 + 0.6 * r))
			draw_line(prev, p, Color(0.85, 0.8, 1.0, 0.8 * a), 2.0)
			prev = p
