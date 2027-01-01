extends Node2D
## A fallen Maskenkrieger: lies there for a moment, then turns to ash.

var fig: RefCounted
var flip := false
var tone := 1.0
var slide := 0.0
var _t := 0.0
const REST := 2.6


func _process(delta: float) -> void:
	_t += delta
	position.x += slide * delta
	slide = move_toward(slide, 0.0, 900.0 * delta)
	position.y = move_toward(position.y, MapGen.floor_at(position.x, position.y - 30.0), 500.0 * delta)
	if _t > REST and _t - delta <= REST:
		get_tree().call_group("foto_fx", "ash", position)
	if _t > REST + 1.4:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := clampf((_t - REST) / 1.3, 0.0, 1.0)
	fig.draw(self, "die", _t / 0.62, flip, Color(tone * (1.0 - 0.6 * k), tone * (1.0 - 0.7 * k), tone * (1.0 - 0.75 * k), 1.0 - k))
