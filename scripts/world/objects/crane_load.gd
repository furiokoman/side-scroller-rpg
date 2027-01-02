extends "res://scripts/world/objects/map_object.gd"
## A crate hanging from a harbor crane. A hit on the winch lets it drop on
## whoever stands below; after a while it is pulled up again.

const REST := 12.0
const SIZE := Vector2(104, 78)
const FALL := 2600.0
const WINCH := -112.0       # x of the winch

var _drop := 0.0            # how far the crate is down
var _speed := 0.0
var _falling := false
var _dust := 9.0


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(WINCH - 26, -74), Vector2(52, 74))


## Bottom of the crate above the ground.
func _low() -> float:
	return ObjectData.CRANE_HEIGHT - 110.0


func trigger(_dir: float, _heavy: bool) -> void:
	_cool = REST
	_falling = true
	_speed = 0.0
	Sfx.play("dash", 0.6)


func _tick(delta: float) -> void:
	_dust += delta
	if _falling:
		_speed += FALL * delta
		_drop += _speed * delta
		if _drop >= _low():
			_drop = _low()
			_falling = false
			_land()
	elif _drop > 0.0 and _cool < REST - 3.0:
		_drop = maxf(0.0, _drop - 42.0 * delta)
	elif _dust > 0.6:
		return
	queue_redraw()


func _land() -> void:
	_dust = 0.0
	Sfx.play("explosion", 0.8)
	GameFeel.shake(9.0)
	GameFeel.hit_spark(global_position, 0.0, Color(0.85, 0.8, 0.7), 2.4)
	var r := Rect2(global_position + Vector2(-SIZE.x * 0.5 - 40.0, -110), Vector2(SIZE.x + 80.0, 116))
	for e in foes():
		var box: Rect2 = e.hurtbox_rect()
		if r.intersects(box):
			hurt(e, ObjectData.SHARE.crane, Vector2(signf(box.get_center().x - global_position.x) * 420.0, -300.0))
	for life in get_tree().get_nodes_in_group("small_life"):
		life.blast(global_position, 110.0)


func _paint(b: MeshBrush) -> void:
	var wood := Color(0.36, 0.27, 0.2).lerp(ground, 0.3)
	var dark := wood.darkened(0.42)
	var top := -ObjectData.CRANE_HEIGHT
	# Mast, arm, stay.
	b.draw_line(Vector2(WINCH - 34, 0), Vector2(WINCH - 34, top - 6), dark, 14.0)
	b.draw_line(Vector2(WINCH - 38, 0), Vector2(WINCH - 38, top - 6), wood, 4.0)
	b.grad(Rect2(WINCH - 48, top - 12, 176, 13), wood, dark)
	b.draw_line(Vector2(WINCH - 34, top + 66), Vector2(WINCH + 34, top), dark, 8.0)
	b.draw_circle(Vector2(0, top + 4), 9, Color(0.25, 0.25, 0.28))
	# The winch.
	if not FotoThings.put(b, "winch", Vector2(WINCH, 0), FotoThings.shade(ground)):
		b.draw_line(Vector2(WINCH - 18, 0), Vector2(WINCH - 4, -40), dark, 8.0)
		b.draw_line(Vector2(WINCH + 18, 0), Vector2(WINCH + 4, -40), dark, 8.0)
		b.draw_circle(Vector2(WINCH, -40), 18, wood.lightened(0.12))
		b.draw_circle(Vector2(WINCH, -40), 11, Color(0.62, 0.52, 0.36))
		b.draw_circle(Vector2(WINCH, -40), 4, Color(0.2, 0.2, 0.24))
	var a := _drop * 0.05 - 0.8
	b.draw_line(Vector2(WINCH, -40), Vector2(WINCH, -40) + Vector2(cos(a), sin(a)) * 32.0, Color(0.75, 0.3, 0.2), 6.0)
	b.draw_line(Vector2(WINCH + 8, -50), Vector2(0, top + 4), Color(0.6, 0.55, 0.42), 2.5)
	# Chain and crate.
	var y := -_low() - SIZE.y + _drop
	var chain := Color(0.42, 0.42, 0.46)
	var cy := top + 8.0
	while cy < y - 22.0:
		b.draw_line(Vector2(0, cy), Vector2(0, cy + 7), chain, 4.0)
		cy += 11.0
	b.draw_line(Vector2(0, y - 24), Vector2(-SIZE.x * 0.4, y), chain, 3.0)
	b.draw_line(Vector2(0, y - 24), Vector2(SIZE.x * 0.4, y), chain, 3.0)
	var box := Color(0.55, 0.37, 0.21)
	if not FotoThings.put(b, "cargo", Vector2(0, y + SIZE.y), FotoThings.shade(ground)):
		b.grad(Rect2(-SIZE.x * 0.5, y, SIZE.x, SIZE.y), box, box.darkened(0.35))
		for i in 3:
			b.draw_line(Vector2(-SIZE.x * 0.5, y + 20 + i * 19), Vector2(SIZE.x * 0.5, y + 20 + i * 19), box.darkened(0.45), 2.0)
		b.draw_line(Vector2(-SIZE.x * 0.5 + 6, y + SIZE.y - 6), Vector2(SIZE.x * 0.5 - 6, y + 6), box.lightened(0.1), 9.0)
		for e: Rect2 in [Rect2(-SIZE.x * 0.5, y, SIZE.x, 9), Rect2(-SIZE.x * 0.5, y + SIZE.y - 9, SIZE.x, 9), Rect2(-SIZE.x * 0.5, y, 9, SIZE.y), Rect2(SIZE.x * 0.5 - 9, y, 9, SIZE.y)]:
			b.draw_rect(e, box.lightened(0.16))
	# Where it will land.
	if _drop <= 0.0:
		b.draw_rect(Rect2(-SIZE.x * 0.5, -3, SIZE.x, 3), Color(0, 0, 0, 0.3))
	if _dust < 0.6:
		var k := _dust / 0.6
		for s: float in [-1.0, 1.0]:
			for i in 3:
				b.draw_circle(Vector2(s * (50 + k * (70 + i * 26)), -8 - i * 9 * k), 14 + 10 * k, Color(0.75, 0.7, 0.62, 0.5 * (1.0 - k)))
