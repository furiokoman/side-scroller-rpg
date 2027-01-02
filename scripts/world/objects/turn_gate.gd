extends "res://scripts/world/objects/map_object.gd"
## The gate that turns the world over (places/upside.gd does the turning).


func hit_rect() -> Rect2:
	return Rect2(global_position, Vector2.ZERO)


func trigger(_dir: float, _heavy: bool) -> void:
	pass


func _tick(_delta: float) -> void:
	if _awake():
		queue_redraw()


func _paint(b: MeshBrush) -> void:
	var c := Color(0.72, 0.2, 0.2)
	# Two gates grown together, one of them on its head.
	if not FotoThings.put(b, "turngate"):
		for s: float in [-1.0, 1.0]:
			b.grad(Rect2(s * 74.0 - 9.0, -250, 18, 250), c.lightened(0.1), c.darkened(0.45))
		b.draw_colored_polygon(PackedVector2Array([Vector2(-116, -262), Vector2(116, -262), Vector2(98, -240), Vector2(-98, -240)]), c.lightened(0.15))
		b.draw_rect(Rect2(-92, -212, 184, 11), c)
		b.draw_colored_polygon(PackedVector2Array([Vector2(-100, -8), Vector2(100, -8), Vector2(116, 6), Vector2(-116, 6)]), c.darkened(0.1))
		b.draw_rect(Rect2(-92, -46, 184, 9), c.darkened(0.25))
	b.glow(Vector2(0, -126), 120, 130, Color(0.75, 0.5, 1.0, 0.3))
	for i in 2:
		var a := _t * 1.6 + PI * i
		b.draw_arc(Vector2(0, -126), 42, a, a + 2.2, 16, Color(1.0, 0.86, 0.6, 0.9), 6.0)
		var tip := Vector2(0, -126) + Vector2.from_angle(a + 2.2) * 42.0
		b.draw_circle(tip, 9, Color(1.0, 0.92, 0.7))
