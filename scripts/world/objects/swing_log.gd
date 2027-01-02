extends "res://scripts/world/objects/map_object.gd"
## A heavy trunk on two ropes. A hit sets it swinging, and it sweeps away
## every enemy in its path. More hits keep it going.

const SIZE := Vector2(156, 34)
const REST := 62.0          # height of its middle above the ground
const PULL := 9.5           # gravity / rope length
const PUSH := 3.5
const AGAIN := 0.45         # seconds until it hits the same enemy again

var _angle := 0.0
var _speed := 0.0
var _hit := {}              # enemy -> time of the last hit
var _clock := 0.0


func _at() -> Vector2:
	var l := ObjectData.LOG_ROPE
	return Vector2(sin(_angle) * l, -REST - l + cos(_angle) * l)


func hit_rect() -> Rect2:
	return Rect2(global_position + _at() - SIZE * 0.5, SIZE).grow(6.0)


func trigger(dir: float, heavy: bool) -> void:
	_cool = 0.3
	_speed = clampf(_speed + dir * PUSH * (1.25 if heavy else 1.0), -4.6, 4.6)
	Sfx.play("hit", 0.55)
	GameFeel.shake(3.0)


func _tick(delta: float) -> void:
	if absf(_speed) < 0.02 and absf(_angle) < 0.01:
		return
	_clock += delta
	_speed += -PULL * sin(_angle) * delta
	_speed *= 1.0 - 0.45 * delta
	_angle += _speed * delta
	if absf(_speed) > 0.8:
		var r := hit_rect()
		for e in foes():
			if _clock - float(_hit.get(e, -9.0)) > AGAIN and r.intersects(e.hurtbox_rect()):
				_hit[e] = _clock
				hurt(e, ObjectData.SHARE.log * clampf(absf(_speed) / 3.0, 0.4, 1.1), Vector2(signf(_speed) * 720.0, -260.0))
				GameFeel.hitstop(0.05)
				GameFeel.shake(5.0)
				Sfx.play("hit", 0.6)
	_glint.position = _at() + Vector2(0, REST)
	queue_redraw()


func _paint(b: MeshBrush) -> void:
	var l := ObjectData.LOG_ROPE
	var wood := Color(0.36, 0.25, 0.16).lerp(ground, 0.25)
	var dark := wood.darkened(0.45)
	var top := -REST - l
	# The frame it hangs from.
	for s: float in [-1.0, 1.0]:
		b.draw_line(Vector2(s * 128, 0), Vector2(s * 92, top - 6), dark, 13.0)
		b.draw_line(Vector2(s * 128 - 4, 0), Vector2(s * 92 - 4, top - 6), wood.darkened(0.2), 3.0)
		b.draw_line(Vector2(s * 98, top + 70), Vector2(s * 48, top + 2), dark, 8.0)
	b.grad(Rect2(-122, top - 16, 244, 16), wood, dark)
	var at := _at()
	for s: float in [-1.0, 1.0]:
		b.draw_line(Vector2(s * 54, top), at + Vector2(s * 54, -SIZE.y * 0.5), Color(0.62, 0.5, 0.32), 4.0)
	if FotoThings.put(b, "log", at, FotoThings.shade(ground)):
		return
	var r := Rect2(at - SIZE * 0.5, SIZE)
	b.grad(r, wood.lightened(0.22), dark)
	for k in 4:
		b.draw_line(r.position + Vector2(10, 7 + k * 7), r.position + Vector2(SIZE.x - 12, 8 + k * 7), Color(dark, 0.55), 1.5)
	for s: float in [-1.0, 1.0]:
		b.draw_rect(Rect2(at.x + s * 54 - 6, r.position.y - 2, 12, SIZE.y + 4), Color(0.62, 0.5, 0.32))
		b.draw_circle(at + Vector2(s * SIZE.x * 0.5, 0), SIZE.y * 0.5, wood.lightened(0.3))
		b.draw_circle(at + Vector2(s * SIZE.x * 0.5, 0), SIZE.y * 0.3, wood.lightened(0.05))
		b.draw_circle(at + Vector2(s * SIZE.x * 0.5, 0), SIZE.y * 0.12, wood.lightened(0.3))
