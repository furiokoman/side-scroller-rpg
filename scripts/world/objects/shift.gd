extends "res://scripts/world/objects/map_object.gd"
## The crystal between two worlds. A blow turns one into the other and stuns
## every enemy near it for a moment.

const RADIUS := 420.0

var _ring := 9.0


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-32, -112), Vector2(64, 112))


func trigger(_dir: float, _heavy: bool) -> void:
	_cool = 0.6
	_ring = 0.0
	Sfx.play("levelup", 0.5)
	get_tree().call_group("two_worlds", "turn")
	for e in foes():
		if e.global_position.distance_to(global_position) < RADIUS:
			stun(e, 1.3)


func _tick(delta: float) -> void:
	_ring += delta
	if _awake():
		queue_redraw()


func _paint(b: MeshBrush) -> void:
	var bob := sin(_t * 2.0 + id) * 5.0
	b.draw_colored_polygon(PackedVector2Array([Vector2(-30, 0), Vector2(30, 0), Vector2(18, -16), Vector2(-18, -16)]), ground.lightened(0.25))
	b.glow(Vector2(0, -66 + bob), 110, 120, Color(0.7, 0.45, 1.0, 0.4))
	b.draw_colored_polygon(PackedVector2Array([Vector2(0, -112 + bob), Vector2(0, -22 + bob), Vector2(-23, -64 + bob)]), Color(1.0, 0.85, 0.5))
	b.draw_colored_polygon(PackedVector2Array([Vector2(0, -112 + bob), Vector2(23, -64 + bob), Vector2(0, -22 + bob)]), Color(0.45, 0.2, 0.85))
	b.draw_line(Vector2(0, -112 + bob), Vector2(0, -22 + bob), Color(1, 1, 1, 0.9), 2.5)
	if _ring < 0.7:
		b.draw_arc(Vector2(0, -60), 60.0 + _ring * 520.0, 0, TAU, 40, Color(0.85, 0.65, 1.0, 0.8 * (1.0 - _ring / 0.7)), 6.0)
