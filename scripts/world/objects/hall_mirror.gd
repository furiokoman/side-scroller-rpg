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
	FotoThings.put(b, "hallfoot")
	FotoThings.turn(b, "hallmirror", Vector2.ZERO, _shown)
