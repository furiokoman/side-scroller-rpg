extends "res://scripts/world/places/place.gd"
## Sunlight, a glass one can turn (objects/prism.gd) and an eye over a barred
## gate: with the wave won and the light in the eye the gate "sun_<lock>"
## opens. The first notch never fits, the last one always does.

const LIGHT := Color(1.0, 0.88, 0.5)

var _done := false
var _seen := -1
var _art: Node2D


func _build() -> void:
	_art = _layer(3, _paint)


func _aim() -> int:
	var p := get_tree().get_first_node_in_group("prism_%s" % place.lock)
	return p.side if p else 0


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	var s := _aim()
	if s != _seen:
		_seen = s
		_art.queue_redraw()
	if not _done and s != 2 and MapGen.cleared == int(place.after) and _me() != null:
		_t += delta
		if _t > 3.5:
			_tell("DAS TOR DES LICHTS", "Dreh das Glas mit einem Schlag")
	if not _done and s == 2 and MapGen.cleared >= int(place.after):
		_done = true
		get_tree().call_group("gate_sun_%s" % place.lock, "open")
		_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	var from: Vector2 = place.from
	var glass: Vector2 = place.glass
	var eye: Vector2 = place.eye
	b.draw_circle(from, 26, ground.lightened(0.2))
	b.draw_circle(from, 17, LIGHT)
	b.glow(from, 110, 110, Color(LIGHT, 0.5))
	var to: Vector2 = [glass + Vector2(-240, 88), glass + Vector2(-60, -300), eye][clampi(_seen, 0, 2)]
	for seg: Array in [[from, glass], [glass, to]]:
		b.draw_line(seg[0], seg[1], Color(LIGHT, 0.22), 26.0)
		b.draw_line(seg[0], seg[1], Color(LIGHT, 0.65), 9.0)
		b.draw_line(seg[0], seg[1], Color(1, 1, 0.92, 0.95), 3.0)
	b.glow(to, 90, 90, Color(LIGHT, 0.5))
	var lit := _seen == 2
	b.draw_colored_polygon(PackedVector2Array([eye + Vector2(-34, 0), eye + Vector2(0, -20), eye + Vector2(34, 0), eye + Vector2(0, 20)]), LIGHT if lit else ground.darkened(0.4))
	b.draw_circle(eye, 10, Color(1, 1, 0.9) if lit else Color(0.4, 0.3, 0.2))
