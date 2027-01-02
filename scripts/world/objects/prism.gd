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
	b.glow(Vector2(0, -90), 80, 80, Color(0.7, 0.9, 1.0, 0.4))
	FotoThings.put(b, "prism")
	FotoThings.turn(b, "gem", Vector2(0, -90), _shown * 0.7)
