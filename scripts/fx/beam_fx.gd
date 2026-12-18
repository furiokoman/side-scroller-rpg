extends Node2D
## Visual for instant beams (Kamehameha, Getsuga-Kamehameha).

var facing := 1.0
var length := 900.0
var height := 60.0
var color := Color(0.4, 0.8, 1.0)
var core := Color.WHITE
var _t := 0.0
const LIFE := 0.45


func _ready() -> void:
	z_index = 35


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var a := 1.0 - k * k
	var h := height * (1.0 - 0.6 * k)
	var x0 := 0.0 if facing > 0 else -length
	draw_rect(Rect2(x0, -h * 0.75, length, h * 1.5), Color(color, 0.25 * a))
	draw_rect(Rect2(x0, -h * 0.5, length, h), Color(color, 0.8 * a))
	draw_rect(Rect2(x0, -h * 0.18, length, h * 0.36), Color(core, a))
	draw_circle(Vector2.ZERO, h * 0.8, Color(color, 0.7 * a))
	draw_circle(Vector2(facing * length, 0), h * 0.6, Color(color, 0.5 * a))
