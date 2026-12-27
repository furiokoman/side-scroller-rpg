extends "res://scripts/world/places/place.gd"
## Water in a tower. It stands one floor (`rise`) higher after every wave
## between `after` and `until`; inside it one swims: every jump is a stroke.

const SPEED := 74.0

var _top := 0.0              # surface
var _art: Node2D
var _told := false


func _build() -> void:
	_top = _goal()
	_art = _layer(4, _paint)


func _goal() -> float:
	var k := clampi(MapGen.cleared - int(place.after), 0, int(place.until) - int(place.after))
	return y + 30.0 - float(place.rise) * k - (90.0 if k > 0 else 0.0)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	MapClock.tick(delta)
	var goal := _goal()
	# On the last floor it only wets the feet.
	if MapGen.cleared >= int(place.until):
		goal += 84.0
	if _top > goal:
		_top = maxf(goal, _top - SPEED * delta)
		if not _told:
			_told = true
			var main := get_tree().current_scene
			if main and main.get("hud"):
				main.hud.banner("DAS WASSER STEIGT", "Jeder Sprung ist ein Schwimmzug", 2.8)
	for p in get_tree().get_nodes_in_group("player"):
		var at: Vector2 = p.global_position
		if at.x > x0 and at.x < x1 and at.y - 30.0 > _top and at.y < y + 20.0:
			p.env_water_t = 0.12
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is CharacterBody2D and e.get("slowed") != null and e.global_position.x > x0 and e.global_position.x < x1 and e.global_position.y - 50.0 > _top:
			e.slowed = maxf(e.slowed, 0.2)
	_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	if _top >= y - 2.0:
		return
	var t := MapClock.now()
	b.grad(Rect2(x0, _top, x1 - x0, minf(420.0, y - _top)), Color(0.2, 0.55, 0.65, 0.34), Color(0.06, 0.24, 0.36, 0.55))
	if y - _top > 420.0:
		b.draw_rect(Rect2(x0, _top + 420.0, x1 - x0, y - _top - 420.0), Color(0.06, 0.24, 0.36, 0.55))
	var x := x0
	while x < x1 - 1.0:
		var e := minf(x + 30.0, x1)
		b.draw_line(Vector2(x, _top + sin(t * 2.2 + x * 0.03) * 4.0), Vector2(e, _top + sin(t * 2.2 + e * 0.03) * 4.0), Color(0.8, 0.96, 1.0, 0.85), 4.0)
		x += 30.0
	for i in 26:
		var bx := x0 + fmod(i * 223.0, x1 - x0)
		var k := fmod(t * 0.16 + i * 0.137, 1.0)
		var by := _top + (1.0 - k) * minf(y - _top, 900.0)
		b.draw_arc(Vector2(bx + sin(t * 2.0 + i) * 9.0, by), 3.0 + i % 4, 0, TAU, 9, Color(0.8, 0.95, 1.0, 0.45), 1.6)
