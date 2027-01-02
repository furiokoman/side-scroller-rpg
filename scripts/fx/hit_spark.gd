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
	var g := FotoGlow.of(self, FotoGlow.ORB).begin()
	g.ball(Vector2.ZERO, (30.0 + 34.0 * k) * _size, Color(_color, a * a))
	# Hot splinters: bright at their front, fading behind them.
	for r in _rays:
		var dir := Vector2.from_angle(r.x)
		var end := dir * (14.0 + 62.0 * sqrt(k) * r.y) * _size + Vector2(0, 26.0 * k * k)
		var start := end - dir * 34.0 * r.y * (1.0 - k) * _size
		var o := dir.orthogonal() * (2.6 * (1.0 - k) + 0.6)
		draw_primitive(PackedVector2Array([start, end + o, end + dir * 4.0, end - o]), PackedColorArray([Color(_color, 0), Color(_color.lightened(0.45), a), Color(1, 1, 1, a), Color(_color.lightened(0.45), a)]), Ink.FULL_UV, Ink.picture())
