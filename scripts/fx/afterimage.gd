extends Node2D
## Dash afterimage ("Rissschritt shadow"): a fading silhouette of the player.

var lifetime := 0.25
var facing := 1.0
var color := Color(0.45, 0.8, 1.0)
var _t := 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	if _t >= lifetime:
		queue_free()
	if GameFeel.on_screen(global_position):
		queue_redraw()


func _draw() -> void:
	var a := (1.0 - _t / lifetime) * 0.5
	var c := Color(color, a)
	Ink.poly(self, PackedVector2Array([
		Vector2(-13, -64), Vector2(13, -64), Vector2(16, -26), Vector2(-16, -26),
	]), c)
	Ink.line(self, Vector2(-5, -30), Vector2(-8, 0), c, 8.0)
	Ink.line(self, Vector2(5, -30), Vector2(8, 0), c, 8.0)
	Ink.disc(self, Vector2(0, -76), 12.0, c)
