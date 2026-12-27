extends "res://scripts/world/places/place.gd"
## Keeps the two worlds of a stretch apart: `groups` = [light, dark]. A blow
## against any crystal (objects/shift.gd) calls turn(). The other world shines
## through, and a veil over the picture tells which one it is.

var _dark := false
var _veil: Node2D
var _flash := 0.0
var _a := 0.0


func _build() -> void:
	add_to_group("two_worlds")
	_veil = _layer(9, _paint)
	_start.call_deferred()


func _start() -> void:
	for id: int in place.groups:
		for g in get_tree().get_nodes_in_group("plats_%d" % id):
			g.ghost = 0.15
	_show(true)


func turn() -> void:
	_dark = not _dark
	_flash = 1.0
	_show(false)


func _show(quiet: bool) -> void:
	for i in 2:
		get_tree().call_group("plats_%d" % place.groups[i], "show_all", _dark == (i == 1), quiet)


func _process(delta: float) -> void:
	if not _told and _me() != null:
		_t += delta
		if _t >= 4.0:
			_tell("ZWEI WELTEN", "Schlag einen Kristall, um zu wechseln")
	var want := 1.0 if _dark else 0.0
	if _a == want and _flash <= 0.0:
		return
	_a = move_toward(_a, want, delta * 3.0)
	_flash = maxf(0.0, _flash - delta * 2.5)
	_veil.queue_redraw()


func _paint(b: MeshBrush) -> void:
	if _a <= 0.0 and _flash <= 0.0:
		return
	var box := Rect2(x0, y - 2400, x1 - x0, 3600)
	b.draw_rect(box, Color(0.12, 0.02, 0.3, 0.3 * _a))
	if _flash > 0.0 and not Settings.reduce_flashes:
		b.draw_rect(box, Color(0.85, 0.7, 1.0, 0.28 * _flash))
