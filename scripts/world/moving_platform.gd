extends AnimatableBody2D
## Crane platform (Nebelhafen): a one-way platform that travels back and
## forth over a pit, hanging on chains. Its position comes from MapClock,
## so it is the same for every player in co-op.

var rect := Rect2()
## How far it travels from its start (x and / or y).
var travel := Vector2(200, 0)
var period := 6.0
var phase := 0.0
## "crane" (planks on chains), "shade" (a cloth on kites) or "island" (a drifting rock of the rift).
var look := "crane"
var body_color := Color(0.3, 0.3, 0.35)
var edge_color := Color(0.6, 0.6, 0.7)


func _ready() -> void:
	add_to_group("movers")
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	z_index = -1
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = rect.size
	shape.shape = r
	shape.position = rect.size * 0.5
	shape.one_way_collision = true
	add_child(shape)
	position = _pos()


func _pos() -> Vector2:
	var k := 0.5 - 0.5 * cos((MapClock.now() / period + phase) * TAU)
	return rect.position + travel * k


## Where it is right now.
func box() -> Rect2:
	return Rect2(position, rect.size)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	MapClock.tick(delta)
	position = _pos()


func _draw() -> void:
	var b := MeshBrush.new()
	var size := rect.size
	var kit := FotoRegion.make(b, FotoWorld.sky(), StoryData.is_warped(GameState.stage))
	if kit and look != "shade":
		if look == "island":
			b.glow(Vector2(size.x * 0.5, size.y + 34), size.x * 0.6, 50, Color(0.6, 0.35, 1.0, 0.5))
			kit.platform(Rect2(Vector2.ZERO, size), "plat", true)
		else:
			for cx: float in [10.0, size.x - 10.0]:
				var y := 0.0
				while y > -900.0:
					b.draw_arc(Vector2(cx, y - 6.0), 4.0, 0.0, TAU, 7, Color(0.3, 0.31, 0.33), 2.0)
					b.draw_line(Vector2(cx, y - 10.0), Vector2(cx, y - 18.0), Color(0.42, 0.43, 0.46), 2.5)
					y -= 15.0
			kit.platform(Rect2(Vector2.ZERO, size), "plank", false)
		b.commit(self)
		return
	if look == "island":
		b.draw_colored_polygon(PackedVector2Array([Vector2(4, size.y), Vector2(size.x - 4, size.y),
			Vector2(size.x * 0.6, size.y + 46), Vector2(size.x * 0.35, size.y + 34)]), body_color.darkened(0.35))
		b.draw_rect(Rect2(Vector2.ZERO, size), body_color)
		b.draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 5)), edge_color)
		# A glow below: this one moves.
		b.draw_circle(Vector2(size.x * 0.5, size.y + 30), 7.0, Color(0.7, 0.5, 1.0, 0.8))
		b.draw_circle(Vector2(size.x * 0.5, size.y + 30), 14.0, Color(0.7, 0.5, 1.0, 0.25))
		b.commit(self)
		return
	if look == "shade":
		# A wide cloth held by two kites
		for s: float in [0.16, 0.84]:
			var at := Vector2(size.x * s, -150.0)
			b.draw_line(Vector2(size.x * s, 0), at, Color(0.8, 0.7, 0.5), 2.0)
			b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -52), at + Vector2(34, 0), at + Vector2(0, 40), at + Vector2(-34, 0)]), Color(0.8, 0.36, 0.28))
			b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -52), at + Vector2(34, 0), at + Vector2(0, 40)]), Color(0.93, 0.76, 0.5))
		var n := 8
		for k in n:
			var c := Color(0.72, 0.3, 0.26) if k % 2 == 0 else Color(0.86, 0.7, 0.48)
			b.draw_rect(Rect2(size.x * k / n, 0, size.x / n, 20), c)
			b.draw_colored_polygon(PackedVector2Array([Vector2(size.x * k / n, 20), Vector2(size.x * (k + 1) / n, 20), Vector2(size.x * (k + 0.5) / n, 38)]), c.darkened(0.3))
		b.draw_rect(Rect2(0, 0, size.x, 4), Color(1.0, 0.9, 0.7))
		b.commit(self)
		return
	var wood := Color(0.36, 0.27, 0.18)
	var iron := Color(0.45, 0.47, 0.5)
	# Chains up to the crane arm (far above, out of sight)
	for cx in [10.0, size.x - 10.0]:
		var y := 0.0
		while y > -900.0:
			b.draw_line(Vector2(cx, y), Vector2(cx, y - 10.0), iron, 3.0)
			y -= 16.0
	b.draw_rect(Rect2(Vector2(0, 6), size + Vector2(0, 6)), wood.darkened(0.35))
	b.draw_rect(Rect2(Vector2.ZERO, size), wood)
	b.draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 4)), wood.lightened(0.25))
	b.draw_rect(Rect2(0, 0, 6, size.y), iron)
	b.draw_rect(Rect2(size.x - 6, 0, 6, size.y), iron)
	var x := 30.0
	while x < size.x - 10.0:
		b.draw_line(Vector2(x, 4), Vector2(x, size.y), wood.darkened(0.3), 2.0)
		x += 30.0
	b.commit(self)
