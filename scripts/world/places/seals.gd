extends "res://scripts/world/places/place.gd"
## A row of stone seals high on the wall of a hall: one lights up for every
## group beaten, and a last ring closes when all of them burn.

var _shown := -1
var _art: Node2D


func _build() -> void:
	_art = _layer(-2, _paint)


func _process(_delta: float) -> void:
	if _shown != MapGen.cleared:
		_shown = MapGen.cleared
		_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	var n := int(place.count)
	var lit := MapGen.won_of(int(place.after), int(place.after) + n)
	var c := Vector2((x0 + x1) * 0.5, y - float(place.h) + 150.0)
	var gold := Color(1.0, 0.85, 0.45)
	var stone := ground.lightened(0.25)
	for i in n:
		var at := c + Vector2((i - (n - 1) * 0.5) * 96.0, 0)
		b.draw_circle(at, 36, stone.darkened(0.35))
		b.draw_circle(at, 30, stone.darkened(0.1))
		if i < lit:
			b.glow(at, 110, 110, Color(gold, 0.45))
			b.draw_arc(at, 20, 0, TAU, 20, gold, 5.0)
			b.draw_circle(at, 8, gold.lightened(0.4))
		else:
			b.draw_arc(at, 20, 0, TAU, 20, stone.darkened(0.45), 4.0)
