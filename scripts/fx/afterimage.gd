extends Node2D
## Dash afterimage ("Rissschritt shadow"): a fading silhouette of the player.

const LIFETIME := 0.25

var facing := 1.0
var color := Color(0.45, 0.8, 1.0)
var _t := 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFETIME:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var a := (1.0 - _t / LIFETIME) * 0.5
	var c := Color(color, a)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13, -64), Vector2(13, -64), Vector2(16, -26), Vector2(-16, -26),
	]), c)
	draw_line(Vector2(-5, -30), Vector2(-8, 0), c, 8.0)
	draw_line(Vector2(5, -30), Vector2(8, 0), c, 8.0)
	draw_circle(Vector2(0, -76), 12.0, c)
