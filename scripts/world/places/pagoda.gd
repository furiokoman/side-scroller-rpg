extends "res://scripts/world/places/place.gd"
## The tower of the masters from outside, behind the door that leads in.


func _build() -> void:
	_layer(-3, _paint)


func _paint(b: MeshBrush) -> void:
	var m := x0 + 420.0
	var n := mini(int(place.floors), 7)
	var wood := Color(0.24, 0.15, 0.13)
	var roof := Color(0.17, 0.2, 0.27)
	var w := 620.0
	var top := y
	for i in n:
		var h := 190.0
		b.grad(Rect2(m - w * 0.5, top - h, w, h), wood.lightened(0.1), wood.darkened(0.15))
		var k := 0
		var wx := m - w * 0.5 + 24.0
		while wx < m + w * 0.5 - 50.0:
			if i > 0 or absf(wx + 24.0 - m) > 90.0:
				b.glow(Vector2(wx + 24, top - 90), 66, 74, Color(1.0, 0.75, 0.4, 0.2))
				b.grad(Rect2(wx, top - 130, 48, 80), Color(1.0, 0.88, 0.62), Color(0.95, 0.66, 0.36))
				b.draw_rect(Rect2(wx + 22, top - 130, 4, 80), wood.darkened(0.4))
				b.draw_rect(Rect2(wx, top - 92, 48, 4), wood.darkened(0.4))
			wx += 74.0
			k += 1
		top -= h
		var r := w * 0.5 + 70.0
		b.draw_colored_polygon(PackedVector2Array([Vector2(m - r - 26, top - 14), Vector2(m - r, top + 12), Vector2(m + r, top + 12), Vector2(m + r + 26, top - 14), Vector2(m + w * 0.4, top - 52), Vector2(m - w * 0.4, top - 52)]), roof)
		b.draw_rect(Rect2(m - r, top + 6, r * 2.0, 6), Color(0.85, 0.65, 0.35))
		for s: float in [-1.0, 1.0]:
			b.draw_circle(Vector2(m + s * (r + 6), top + 26), 9, Color(1.0, 0.65, 0.3))
			b.glow(Vector2(m + s * (r + 6), top + 26), 60, 60, Color(1.0, 0.6, 0.25, 0.4))
		top -= 40.0
		w *= 0.86
	b.draw_line(Vector2(m, top), Vector2(m, top - 120), Color(0.85, 0.65, 0.35), 8.0)
	for i in 4:
		b.draw_circle(Vector2(m, top - 40 - i * 22), 13 - i * 2, Color(0.95, 0.78, 0.42))
