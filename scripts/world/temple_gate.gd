extends Node2D
## Wooden temple gate of the prologue. Closed it is a wall up to the sky; it
## opens when the lesson before it is done, or bursts (Mahlstrom).

const HALF := 34.0
const H := 210.0

var _open := 0.0
var _opening := false
var _burst := false
var _body: StaticBody2D


func _ready() -> void:
	z_index = -1
	_body = StaticBody2D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(26, 3000)
	shape.shape = rect
	shape.position = Vector2(0, -1500)
	_body.add_child(shape)
	add_child(_body)


func open(burst := false, at_once := false) -> void:
	if _opening:
		return
	_opening = true
	_burst = burst
	_body.queue_free()
	if at_once:
		_open = 1.0
	elif burst:
		Sfx.play("explosion", 0.9)
		GameFeel.shake(8.0)
		for i in 4:
			GameFeel.hit_spark(global_position + Vector2(0, -30 - i * 40), 1.0, Color(0.7, 0.5, 0.3), 1.8)
	else:
		Sfx.play("swing", 0.5)


func _process(delta: float) -> void:
	if _opening and _open < 1.0:
		_open = minf(1.0, _open + delta * (4.0 if _burst else 1.4))
	queue_redraw()


func _draw() -> void:
	var b := MeshBrush.new()
	var red := Color(0.62, 0.2, 0.15)
	var wood := Color(0.36, 0.25, 0.17)
	# Door: slides up under the roof, or lies in pieces on the ground.
	if _burst and _open > 0.0:
		for i in 4:
			var at := Vector2(30.0 + i * 34.0, -6.0) * _open + Vector2(0, -60.0 * sin(_open * PI))
			b.draw_set_transform(at, 0.5 * i + _open * 2.0)
			b.draw_rect(Rect2(-22, -5, 44, 9), wood)
		b.draw_set_transform(Vector2.ZERO)
	elif _open < 1.0:
		var top := -H + 26.0
		var h := (H - 26.0) * (1.0 - _open)
		var k := FotoWorld.kit("things")
		if k and k.has("door"):
			b.part(k, "door", Rect2(0, 1.0 - h / (H - 26.0), 1, h / (H - 26.0)), Rect2(-14, top, 28, h), Color.WHITE, Color.WHITE)
		else:
			b.draw_rect(Rect2(-13, top, 26, h), wood)
		for i in 0 if k else int(h / 30.0):
			b.draw_rect(Rect2(-13, top + 22.0 + i * 30.0, 26, 3), wood.darkened(0.35))
	if FotoThings.put(b, "bossgate"):
		b.commit(self)
		return
	for x in [-HALF, HALF]:
		b.draw_rect(Rect2(x - 7, -H, 14, H), red)
		b.draw_rect(Rect2(x - 9, -12, 18, 12), red.darkened(0.45))
	b.draw_rect(Rect2(-HALF - 14, -H + 22, HALF * 2 + 28, 9), red.darkened(0.15))
	b.draw_colored_polygon(PackedVector2Array([Vector2(-HALF - 40, -H - 12), Vector2(HALF + 40, -H - 12), Vector2(HALF + 26, -H + 4), Vector2(-HALF - 26, -H + 4)]), red.darkened(0.3))
	b.commit(self)
