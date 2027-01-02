extends "res://scripts/world/objects/map_object.gd"
## A block of packed sand in a tunnel. One hit and it trickles away; walking
## against it for a moment digs through as well, so nobody gets stuck.

const S := 76.0

var _shape: CollisionShape2D
var _gone := -1.0
var _press := 0.0


func _ready() -> void:
	super()
	z_index = 1
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(S, S)
	_shape.shape = r
	_shape.position = Vector2(0, -S * 0.5)
	body.add_child(_shape)
	add_child(body)
	_glint.visible = false
	_glint.set_process(false)


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-S * 0.5, -S), Vector2(S, S))


func can_use() -> bool:
	return _gone < 0.0


func trigger(dir: float, _heavy: bool) -> void:
	if _gone >= 0.0:
		return
	_gone = 0.0
	_shape.set_deferred("disabled", true)
	Sfx.play("hit", 0.7)
	GameFeel.hit_spark(global_position + Vector2(0, -S * 0.5), dir, Color(0.95, 0.8, 0.5), 1.3)
	queue_redraw()


func _tick(delta: float) -> void:
	if _gone >= 0.0:
		if _gone < 0.7:
			_gone += delta
			queue_redraw()
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and hit_rect().grow(26.0).has_point(p.global_position + Vector2(0, -30)):
		_press += delta
		if _press > 0.9:
			struck(signf(global_position.x - p.global_position.x), false)
	else:
		_press = 0.0


func _process(_delta: float) -> void:
	_glint.visible = false


func _paint(b: MeshBrush) -> void:
	var c := Color(0.82, 0.65, 0.38)
	if _gone >= 0.0:
		var k := clampf(_gone / 0.7, 0.0, 1.0)
		for i in 9:
			var at := Vector2(-30.0 + (i * 29) % 62, -S + (i * 23) % 70 + 90.0 * k * k)
			b.draw_circle(at, 9.0 * (1.0 - k), Color(c, 1.0 - k))
		return
	if FotoThings.put(b, "sandblock"):
		return
	b.grad(Rect2(-S * 0.5, -S, S, S), c, c.darkened(0.28))
	for i in 5:
		var y := -S + 9.0 + i * 15.0
		b.draw_line(Vector2(-S * 0.5 + 5, y + (i * 7) % 5), Vector2(S * 0.5 - 5, y - (i * 5) % 6), c.darkened(0.16), 2.5)
	b.draw_rect(Rect2(-S * 0.5, -S, S, 4), c.lightened(0.25))
	b.draw_rect(Rect2(-S * 0.5, -S, 3, S), c.lightened(0.12))
	b.draw_rect(Rect2(S * 0.5 - 3, -S, 3, S), c.darkened(0.35))
