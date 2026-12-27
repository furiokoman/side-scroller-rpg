extends "res://scripts/world/places/place.gd"
## One of the five watchfires on the last climb: a tall bowl that burns again
## once its terrace is won (`after`). `mark`: the path it belongs to.

const MARKS := [Color(0.9, 0.3, 0.4), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5), Color(0.68, 0.5, 0.98)]

var _glow := 0.0
var _fire: Node2D


func _build() -> void:
	_glow = 1.0 if MapGen.cleared >= int(place.after) else 0.0
	_layer(-2, _paint)
	_fire = _layer(2, _paint_fire)


func _process(delta: float) -> void:
	if MapGen.cleared < int(place.after):
		return
	if _glow == 0.0 and _awake():
		Sfx.play("levelup", 0.6)
		GameFeel.shake(4.0)
	_glow = minf(1.0, _glow + delta)
	_t += delta
	if _awake():
		_fire.queue_redraw()


func _paint(b: MeshBrush) -> void:
	var m := (x0 + x1) * 0.5
	var c := Color(0.36, 0.33, 0.4)
	b.draw_colored_polygon(PackedVector2Array([Vector2(m - 74, y), Vector2(m + 74, y), Vector2(m + 50, y - 34), Vector2(m - 50, y - 34)]), c.darkened(0.45))
	b.grad(Rect2(m - 30, y - 250, 60, 220), c, c.darkened(0.4))
	b.draw_rect(Rect2(m - 30, y - 250, 9, 220), c.lightened(0.2))
	b.draw_colored_polygon(PackedVector2Array([Vector2(m - 92, y - 306), Vector2(m + 92, y - 306), Vector2(m + 46, y - 246), Vector2(m - 46, y - 246)]), c.darkened(0.3))
	b.draw_rect(Rect2(m - 96, y - 316, 192, 13), c.lightened(0.25))
	var s: Color = MARKS[int(place.mark)]
	b.glow(Vector2(m, y - 140), 60, 60, Color(s, 0.5))
	b.draw_colored_polygon(PackedVector2Array([Vector2(m, y - 170), Vector2(m + 18, y - 140), Vector2(m, y - 110), Vector2(m - 18, y - 140)]), s)


func _paint_fire(b: MeshBrush) -> void:
	if _glow <= 0.0:
		return
	var m := Vector2((x0 + x1) * 0.5, y - 314)
	var s: Color = MARKS[int(place.mark)]
	b.glow(m + Vector2(0, -70), 420 * _glow, 340 * _glow, Color(1.0, 0.66, 0.3, 0.34 * _glow))
	for i in 9:
		var h := (150.0 + 60.0 * sin(_t * 6.0 + i * 1.9)) * _glow * (1.0 - absf(i - 4) * 0.13)
		_flame(b, m + Vector2((i - 4) * 17.0, 0), 20.0, h, Color(1.0, 0.5, 0.15, 0.85), sin(_t * 4.0 + i) * 14.0)
	for i in 5:
		_flame(b, m + Vector2((i - 2) * 18.0, 0), 13.0, (80.0 + 26.0 * sin(_t * 8.0 + i * 2.3)) * _glow, Color(1.0, 0.92, 0.62, 0.95), 0.0)
	for i in 8:
		var k := fmod(_t * 0.45 + i * 0.125, 1.0)
		b.draw_circle(m + Vector2(sin(_t * 1.5 + i * 2.1) * 60.0, -90.0 - k * 300.0), 4.0, Color(s.lightened(0.3), (1.0 - k) * _glow))
