extends "res://scripts/world/objects/map_object.gd"
## A bell in its frame. Its sound stuns every enemy nearby for a moment
## (bosses only get slower).

const REST := 13.0
const HANG := -172.0        # where it hangs from

var _angle := 0.0
var _speed := 0.0
var _ring := 9.0            # seconds since the last ring


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-38, -156), Vector2(76, 122))


func trigger(dir: float, _heavy: bool) -> void:
	_cool = REST
	_speed = dir * 5.0
	_ring = 0.0
	Sfx.play("bell", 1.0)
	GameFeel.shake(4.0)
	var at := global_position + Vector2(0, -110)
	for e in foes():
		if e.hurtbox_rect().get_center().distance_to(at) < ObjectData.BELL_RADIUS:
			stun(e, ObjectData.BELL_STUN)
			GameFeel.hit_spark(e.global_position + Vector2(0, -float(e.data.size.y) - 14.0), 0.0, GOLD, 0.9)
	queue_redraw()


func _tick(delta: float) -> void:
	_ring += delta
	if absf(_speed) < 0.03 and absf(_angle) < 0.01 and _ring > 1.2:
		return
	_speed += -46.0 * sin(_angle) * delta
	_speed *= 1.0 - 1.1 * delta
	_angle += _speed * delta
	queue_redraw()


func _paint(b: MeshBrush) -> void:
	var wood := Color(0.34, 0.17, 0.14).lerp(ground, 0.3)
	var dark := wood.darkened(0.4)
	var pic := FotoThings.put(b, "bellframe", Vector2.ZERO, FotoThings.shade(ground))
	for s: float in [] if pic else [-1.0, 1.0]:
		b.draw_line(Vector2(s * 58, 0), Vector2(s * 48, -186), dark, 12.0)
		b.draw_line(Vector2(s * 58 - 3, 0), Vector2(s * 48 - 3, -186), wood, 4.0)
		b.draw_rect(Rect2(s * 58 - 12, -10, 24, 10), Color(0.4, 0.38, 0.38).lerp(ground, 0.3))
	if not pic:
		b.grad(Rect2(-62, -180, 124, 11), wood, dark)
		b.eave(-80, 80, -184, 26, wood.darkened(0.25))
	# The bell, swinging around its hook.
	b.draw_set_transform(Vector2(0, HANG), -_angle)
	var g := Color(0.8, 0.58, 0.26)
	var shape := [[8, 13], [16, 21], [34, 26], [62, 29], [78, 35], [88, 39]]
	b.draw_line(Vector2.ZERO, Vector2(0, 12), dark, 5.0)
	if FotoThings.turn(b, "bell", Vector2(0, HANG), -_angle):
		shape = []
	for i in shape.size() - 1:
		var p: Array = shape[i]
		var q: Array = shape[i + 1]
		b.draw_polygon(PackedVector2Array([Vector2(-p[1], p[0]), Vector2(p[1], p[0]), Vector2(q[1], q[0]), Vector2(-q[1], q[0])]),
			PackedColorArray([g.lightened(0.16), g.darkened(0.42), g.darkened(0.45), g.lightened(0.1)]))
	if shape:
		b.draw_line(Vector2(-28, 58), Vector2(28, 58), g.darkened(0.5), 2.5)
		b.draw_line(Vector2(-26, 32), Vector2(26, 32), g.darkened(0.5), 2.0)
		b.draw_circle(Vector2(sin(_angle * 2.0) * 9.0, 93), 7.0, g.darkened(0.5))
	b.draw_set_transform(Vector2.ZERO)
	if _ring < 1.2:
		var calm := 0.4 if Settings.reduce_flashes else 1.0
		for k in 3:
			var t := _ring - k * 0.16
			if t > 0.0 and t < 0.8:
				b.draw_arc(Vector2(0, -110), lerpf(50.0, ObjectData.BELL_RADIUS, 1.0 - pow(1.0 - t / 0.8, 2.0)), 0.0, TAU, 56, Color(GOLD, (1.0 - t / 0.8) * 0.75 * calm), 7.0 * (1.0 - t / 0.8) + 1.0)
