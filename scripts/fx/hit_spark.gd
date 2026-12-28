extends Node2D
## Procedural hit spark: a short burst of lines + a flash ring.

const LIFETIME := 0.22

var _t := 0.0
var _color := Color.WHITE
var _size := 1.0
var _rays: Array[Vector2] = []  # x = angle, y = length factor


func setup(direction: float, color: Color, size: float) -> void:
	_color = color
	_size = size
	z_index = 90
	# Rays fan out mostly in the hit direction (direction = +1 right, -1 left).
	var base := 0.0 if direction >= 0.0 else PI
	for i in 7:
		_rays.append(Vector2(base + randf_range(-1.1, 1.1), randf_range(0.6, 1.2)))


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFETIME
	var a := (1.0 - k) * (0.4 if Settings.reduce_flashes else 1.0)
	# Flash ring
	draw_arc(Vector2.ZERO, (14.0 + 30.0 * k) * _size, 0, TAU, 20, Color(_color, a * 0.8), 3.0 * a + 1.0)
	# Rays
	for r in _rays:
		var dir := Vector2.from_angle(r.x)
		var start := dir * (8.0 + 40.0 * k) * _size
		var end := start + dir * 28.0 * r.y * (1.0 - k) * _size
		Ink.line(self, start, end, Color(_color, a), 3.0 * (1.0 - k) + 1.0)
