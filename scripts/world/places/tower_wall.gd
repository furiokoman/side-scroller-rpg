extends "res://scripts/world/places/place.gd"
## The round wall of the mirror tower behind the winding stair, with windows
## of glass that glint as one walks past.


func _build() -> void:
	_layer(-3, _paint)


func _paint(b: MeshBrush) -> void:
	var top: float = place.top
	var c := Color(0.52, 0.38, 0.26)
	var w := x1 - x0
	# Darker toward both sides: the wall curves away.
	for i in 12:
		var k := (i + 0.5) / 12.0
		var shade := absf(k - 0.45) * 1.25
		b.grad(Rect2(x0 + w * i / 12.0, top, w / 12.0 + 1.0, y - top + 60.0), c.darkened(shade), c.darkened(minf(0.9, shade + 0.18)))
	var row := 0
	var yy := top
	while yy < y:
		b.draw_rect(Rect2(x0, yy, w, 3), Color(0.16, 0.1, 0.08, 0.5))
		if row % 4 == 2:
			for i in 7:
				var k := (i + 0.5) / 7.0
				var ww := 64.0 * sin(k * PI)
				var wx := x0 + w * k
				b.draw_circle(Vector2(wx, yy), ww * 0.5 + 7, c.darkened(0.6))
				b.draw_rect(Rect2(wx - ww * 0.5 - 7, yy, ww + 14, 118), c.darkened(0.6))
				b.draw_circle(Vector2(wx, yy), ww * 0.5, Color(0.72, 0.84, 0.95))
				b.grad(Rect2(wx - ww * 0.5, yy, ww, 110), Color(0.72, 0.84, 0.95), Color(1.0, 0.8, 0.5))
				b.draw_line(Vector2(wx - ww * 0.3, yy + 70), Vector2(wx + ww * 0.25, yy + 10), Color(1, 1, 1, 0.7), 5.0)
		yy += 56.0
		row += 1
