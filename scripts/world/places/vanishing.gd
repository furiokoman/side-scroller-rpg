extends "res://scripts/world/places/place.gd"
## Ground that only exists near a fighter: `steps` grow in front of whoever
## comes close and are forgotten behind them. `trail`: where fireflies wait.

const NEAR := 330.0
const FAR := 430.0

var _boxes: Array[CollisionShape2D] = []
var _a: Array = []           # how much of each step is there, 0 to 1
var _on: Array = []
var _art: Node2D
var _flies: Node2D


func _build() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	for r: Rect2 in place.steps:
		var s := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = r.size
		s.shape = box
		s.position = r.get_center()
		s.one_way_collision = true
		s.disabled = true
		body.add_child(s)
		_boxes.append(s)
		_a.append(0.0)
		_on.append(false)
	add_child(body)
	_art = _layer(-1, _paint)
	if not place.trail.is_empty():
		_flies = _layer(4, _paint_flies)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	if _flies and _me() != null:
		_tell("DER WALD VERGISST", "Folge den Glühwürmchen")
	var who := get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("remote_player") + get_tree().get_nodes_in_group("enemies")
	var moved := false
	for i in _boxes.size():
		var r: Rect2 = place.steps[i]
		var d := INF
		for p: Node2D in who:
			var gap := absf(p.global_position.x - r.get_center().x) - r.size.x * 0.5
			d = minf(d, maxf(gap, absf(p.global_position.y - r.position.y) - 420.0))
		var now: bool = d < (FAR if _on[i] else NEAR)
		if now != _on[i]:
			_on[i] = now
			_boxes[i].set_deferred("disabled", not now)
		var goal := 1.0 if now else 0.0
		if _a[i] != goal:
			_a[i] = move_toward(_a[i], goal, delta * 3.0)
			moved = true
	if moved:
		_art.queue_redraw()
	if _flies:
		_flies.queue_redraw()


func _paint(b: MeshBrush) -> void:
	for i in _boxes.size():
		var k: float = _a[i]
		if k <= 0.0:
			continue
		var r: Rect2 = place.steps[i]
		var c := Color(ground.lightened(0.2), k)
		var d := Color(ground.darkened(0.3), k)
		var o := Vector2(0, (1.0 - k) * 50.0)
		var w := r.size.x
		b.glow(r.get_center(), w * 0.75, 60, Color(0.6, 1.0, 0.75, 0.3 * k))
		b.draw_polygon(PackedVector2Array([r.position + o, Vector2(r.end.x, r.position.y) + o, Vector2(r.end.x - w * 0.16, r.position.y + 30) + o, Vector2(r.position.x + w * 0.55, r.position.y + 52) + o, Vector2(r.position.x + w * 0.14, r.position.y + 32) + o]), PackedColorArray([c, c, d, d, d]))
		# Roots that hold it together, moss on top
		for j in 3:
			var rx := r.position.x + w * (0.25 + 0.25 * j)
			b.draw_line(Vector2(rx, r.position.y + 26) + o, Vector2(rx + 9 * (j - 1), r.position.y + 62 + 12 * (j % 2)) + o, d, 4.0)
		b.draw_rect(Rect2(r.position + o, Vector2(w, 6)), Color(edge.lightened(0.15), k))


func _paint_flies(b: MeshBrush) -> void:
	for i in place.trail.size():
		var v: Vector2 = place.trail[i]
		for j in 3:
			var at := v + Vector2(sin(_t * 1.3 + i + j * 2.1) * 26.0, cos(_t * 1.7 + i * 2.0 + j) * 20.0)
			b.glow(at, 26, 26, Color(0.8, 1.0, 0.5, 0.45))
			b.draw_circle(at, 3.5, Color(1.0, 1.0, 0.75))
