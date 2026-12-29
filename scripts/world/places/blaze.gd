extends "res://scripts/world/places/place.gd"
## A room that catches fire once the group before number `after` is beaten. The flames eat their
## way from one end to the other (`dir`) and drive everyone out. They sting,
## but never kill.

const SPEED := 90.0
const BURN := 0.012

var _front := 0.0            # how far the fire has come
var _tick := 0.0
var _fire: Node2D
var _dir := 1.0


func _build() -> void:
	_dir = float(place.get("dir", 1))
	_fire = _layer(3, _paint_fire)
	_layer(-2, _paint_char)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not MapGen.reached(place):
		return
	if _front == 0.0 and _awake():
		Sfx.play("explosion", 0.7)
	_front = minf(_front + SPEED * delta, x1 - x0 - 330.0)
	if not _awake():
		return
	_t += delta
	_fire.queue_redraw()
	_tick += delta
	if _tick < 0.5:
		return
	_tick = 0.0
	var p := _me()
	if p and p.global_position.y > y - 100.0 and p.global_position.y < y + 10.0:
		var way: float = p.global_position.x - x0 if _dir > 0.0 else x1 - p.global_position.x
		if way < _front - 40.0:
			_sting(p, BURN)
			GameFeel.hit_spark(p.global_position + Vector2(0, -40), 0.0, Color(1.0, 0.5, 0.15), 0.9)


func _paint_char(_b: MeshBrush) -> void:
	pass


func _paint_fire(b: MeshBrush) -> void:
	if _front <= 0.0:
		return
	var h := float(place.h)
	var n := int(_front / 34.0)
	for i in n:
		var px: float = x0 + i * 34.0 + 14.0 if _dir > 0.0 else x1 - i * 34.0 - 14.0
		var near := clampf((_front - i * 34.0) / 160.0, 0.2, 1.0)
		var fl := (0.7 + 0.3 * sin(_t * 9.0 + i * 1.9)) * near
		var tall := (52.0 + 60.0 * absf(sin(i * 2.3))) * fl
		var lean := sin(_t * 6.0 + i) * 9.0
		_flame(b, Vector2(px, y + 2), 21.0, tall, Color(1.0, 0.38, 0.1, 0.75), lean)
		_flame(b, Vector2(px, y + 2), 11.0, tall * 0.6, Color(1.0, 0.82, 0.35, 0.9), lean * 0.6)
		if i % 4 == 0:
			# Up the beams of the wall
			_flame(b, Vector2(px, y - h * 0.45), 15.0, 70.0 * fl, Color(1.0, 0.42, 0.12, 0.5), lean)
			b.glow(Vector2(px, y - 60), 170, 170, Color(1.0, 0.45, 0.12, 0.22 * near))
	b.grad(Rect2(x0 if _dir > 0.0 else x1 - _front, y - h, _front, 90), Color(0.05, 0.03, 0.03, 0.55), Color(0.05, 0.03, 0.03, 0.0))
