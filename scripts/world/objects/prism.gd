extends "res://scripts/world/objects/map_object.gd"
## A glass on a stand. Every blow turns it on by one notch; the lock with the
## same `look` (places/sun_lock.gd) watches where its light goes.

const NOTCHES := 3

var side := 0
var _shown := 0.0


func _ready() -> void:
	super()
	add_to_group("prism_%s" % look)


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-36, -128), Vector2(72, 128))


func trigger(_dir: float, _heavy: bool) -> void:
	_cool = 0.35
	side = (side + 1) % NOTCHES
	Sfx.play("pick", 0.8)


func _tick(delta: float) -> void:
	if absf(_shown - side) > 0.01:
		_shown = move_toward(_shown, side, delta * 8.0)
		queue_redraw()


func _paint(b: MeshBrush) -> void:
	var gold := Color(0.86, 0.64, 0.28)
	b.glow(Vector2(0, -90), 80, 80, Color(0.7, 0.9, 1.0, 0.4))
	if FotoThings.put(b, "prism"):
		FotoThings.turn(b, "gem", Vector2(0, -90), _shown * 0.7)
		return
	b.grad(Rect2(-7, -60, 14, 60), gold.darkened(0.2), gold.darkened(0.55))
	b.draw_rect(Rect2(-24, -9, 48, 9), gold.darkened(0.4))
	b.draw_set_transform(Vector2(0, -90), _shown * 0.7)
	b.draw_colored_polygon(PackedVector2Array([Vector2(0, -36), Vector2(26, 0), Vector2(0, 36), Vector2(-26, 0)]), Color(0.75, 0.9, 1.0, 0.95))
	b.draw_colored_polygon(PackedVector2Array([Vector2(0, -36), Vector2(26, 0), Vector2(0, 8)]), Color(1, 1, 1, 0.9))
	b.draw_set_transform(Vector2.ZERO)
