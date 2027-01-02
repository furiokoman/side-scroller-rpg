extends "res://scripts/world/objects/map_object.gd"
## One mirror of the mirror hall (places/mirror_hall.gd traces the beam). Its
## position is the middle of the disc. Every blow turns it to its next side.

var sides: Array = [0.0]     # angles it can point at, filled in by the hall
var side := 0
var _shown := 0.0


func aim() -> float:
	return sides[side % sides.size()]


func hit_rect() -> Rect2:
	return Rect2(global_position - Vector2(36, 40), Vector2(72, 100))


func trigger(_dir: float, _heavy: bool) -> void:
	_cool = 0.4
	side = (side + 1) % sides.size()
	Sfx.play("pick", 0.7)
	queue_redraw()


func _tick(delta: float) -> void:
	var goal := aim()
	if absf(angle_difference(_shown, goal)) > 0.01:
		_shown = rotate_toward(_shown, goal, delta * 14.0)
		queue_redraw()


func _paint(b: MeshBrush) -> void:
	var gold := Color(0.86, 0.64, 0.28)
	if FotoThings.put(b, "hallfoot"):
		FotoThings.turn(b, "hallmirror", Vector2.ZERO, _shown)
		return
	# A bracket: stands on what is below it, or hangs in its ring.
	b.draw_line(Vector2(0, 24), Vector2(0, 60), gold.darkened(0.5), 7.0)
	b.draw_line(Vector2(-22, 60), Vector2(22, 60), gold.darkened(0.45), 7.0)
	b.draw_arc(Vector2.ZERO, 40, 0.0, TAU, 28, gold.darkened(0.35), 5.0)
	b.draw_set_transform(Vector2.ZERO, _shown)
	b.draw_colored_polygon(PackedVector2Array([Vector2(-12, -34), Vector2(4, -34), Vector2(4, 34), Vector2(-12, 34)]), gold.darkened(0.2))
	b.draw_colored_polygon(PackedVector2Array([Vector2(4, -32), Vector2(12, -24), Vector2(12, 24), Vector2(4, 32)]), Color(1.0, 0.95, 0.78))
	b.draw_colored_polygon(PackedVector2Array([Vector2(24, -9), Vector2(39, 0), Vector2(24, 9)]), gold.lightened(0.3))
	b.draw_set_transform(Vector2.ZERO)
