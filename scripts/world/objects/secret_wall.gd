extends "res://scripts/world/objects/map_object.gd"
## A cracked wall at the end of a tunnel (MapGen._fork). Behind it lies a
## room nobody can see from outside, with a treasure in it. The node stands
## in the doorway, on the floor; `look` says on which side the room is.

const Treasure := preload("res://scripts/world/objects/treasure.gd")
const HITS := 3
const THICK := 34.0

var _left := HITS
var _dir := -1.0            # from the wall into the room
var _shape: CollisionShape2D
var _cover: Node2D
var _break_t := -1.0
var _opened := false
var _open_t := 0.0


func _ready() -> void:
	super()
	z_index = -1
	_dir = -1.0 if look == "left" else 1.0
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(THICK, _height())
	_shape.shape = r
	_shape.position = Vector2(_dir * THICK * 0.5, -_height() * 0.5)
	body.add_child(_shape)
	add_child(body)
	_cover = Node2D.new()
	_cover.z_index = 4
	_cover.draw.connect(_paint_cover)
	add_child(_cover)
	_glint.z_index = 6


static func _height() -> float:
	return MapGen.DEEP - MapGen.SLAB


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-20, -_height() + 40.0), Vector2(40, _height() - 50.0))


func can_use() -> bool:
	return _left > 0 and _cool <= 0.0


func is_open() -> bool:
	return _left <= 0


func trigger(_d: float, heavy: bool) -> void:
	if _left <= 0:
		return
	_cool = 0.2
	_left -= HITS if heavy else 1
	Sfx.play("hit", 0.5)
	if _left <= 0:
		_shape.set_deferred("disabled", true)
		_break_t = 0.0
		_glint.visible = false
		Sfx.play("explosion", 0.9)
		GameFeel.shake(6.0)
		GameFeel.hit_spark(global_position + Vector2(0, -80), _dir, edge, 2.4)
	_cover.queue_redraw()


func chest() -> Vector2:
	return Vector2(_dir * (ObjectData.ROOM_W - 90.0), 0)


func _tick(delta: float) -> void:
	if _break_t >= 0.0 and _break_t < 1.0:
		_break_t += delta
		_cover.queue_redraw()
	if _left > 0:
		return
	if _opened:
		if _open_t < 1.0:
			_open_t += delta
			queue_redraw()
		return
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_alive() and player.global_position.distance_to(global_position + chest()) < 50.0:
		_opened = true
		Treasure.give(player, global_position + chest(), id, true)


func _paint(b: MeshBrush) -> void:
	var w := ObjectData.ROOM_W
	var h := _height()
	var x := 0.0 if _dir > 0.0 else -w
	var wall := ground.darkened(0.45).lerp(Color(0.35, 0.22, 0.12), 0.25)
	b.grad(Rect2(x, -h, w, h), wall.darkened(0.35), wall)
	# Niches with candles on both sides of a tapestry, the chest on a step.
	for k in 4:
		var nx := x + w * (0.14 + 0.24 * k)
		b.draw_rect(Rect2(nx - 15, -150, 30, 52), wall.darkened(0.5))
		b.draw_rect(Rect2(nx - 18, -98, 36, 5), wall.lightened(0.25))
		b.draw_rect(Rect2(nx - 3, -114, 6, 16), Color(0.9, 0.85, 0.7))
		b.draw_colored_polygon(PackedVector2Array([Vector2(nx - 4, -114), Vector2(nx + 4, -114), Vector2(nx, -128)]), Color(1.0, 0.8, 0.4))
		b.glow(Vector2(nx, -118), 74, 66, Color(1.0, 0.7, 0.35, 0.4))
	var c := chest()
	for i in 0 if FotoThings.put(b, "coins", c) else 14:
		b.draw_circle(c + Vector2(-62 + i * 9.4 + (i % 3) * 2.0, -4 - (i * 7) % 5), 5.0, GOLD.darkened(0.1 * (i % 3)))
	Treasure.paint(b, c, _opened, _open_t)


## Until the wall falls the room looks like solid earth.
func _paint_cover() -> void:
	var fade := 1.0 - clampf(_break_t * 2.0, 0.0, 1.0)
	if fade <= 0.0 and _break_t >= 1.0:
		return
	var b := MeshBrush.new()
	var w := ObjectData.ROOM_W + 10.0
	var h := _height()
	var top := ground.darkened(0.05)
	var low := ground.darkened(0.72)
	b.grad(Rect2(0.0 if _dir > 0.0 else -w, -h, w, h + 32.0), Color(top.lerp(low, MapGen.SLAB / 260.0), fade), Color(low, fade))
	b.grad(Rect2(0.0 if _dir > 0.0 else -w, 32.0, w, 80.0), Color(low, fade), Color(low, 0.0))
	var rocks := RandomNumberGenerator.new()
	rocks.seed = id * 13 + 1
	for i in 11:
		var at := Vector2(_dir * rocks.randf_range(70, w - 45), -rocks.randf_range(6, h - 20))
		b.rock(at, rocks.randf_range(12, 40), rocks.randf_range(8, 17), Color(ground.lightened(0.13).lerp(low, 1.0 - 0.8 * -at.y / h), fade), rocks)
	var stone := ground.lerp(edge, 0.35)
	if _left > 0:
		# Loose masonry, a shade lighter than the rock around it.
		var rng := RandomNumberGenerator.new()
		rng.seed = id * 71 + 9
		var y := -h
		var row := 0
		while y < -2.0:
			var bh := minf(30.0, -y)
			var split := 12.0 + (row % 2) * 10.0
			b.draw_rect(Rect2(0.0 if _dir > 0.0 else -THICK, y, THICK, bh), stone.darkened(0.6))
			b.draw_rect(Rect2((0.0 if _dir > 0.0 else -THICK) + 1, y + 1, split - 2, bh - 2), stone.darkened(rng.randf_range(0.1, 0.3)))
			b.draw_rect(Rect2((0.0 if _dir > 0.0 else -THICK) + split, y + 1, THICK - split - 1, bh - 2), stone.darkened(rng.randf_range(0.1, 0.3)))
			y += 30.0
			row += 1
		for i in 3 + (HITS - _left) * 3:
			var p := Vector2(_dir * rng.randf_range(4, THICK - 4), -rng.randf_range(40, h - 10))
			for k in 4:
				var q := Vector2(_dir * clampf(absf(p.x) + rng.randf_range(-12, 12), 2.0, THICK - 2.0), p.y + rng.randf_range(10, 22))
				b.draw_line(p, q, Color(0.02, 0.01, 0.03, 0.95), 3.4 - k * 0.6)
				p = q
		# A little light comes through.
		b.glow(Vector2(_dir * 10.0, -78), 30, 60, Color(1.0, 0.75, 0.35, 0.3))
	else:
		var k := _break_t
		for i in 8:
			b.draw_set_transform(Vector2(_dir * (15.0 + (90.0 + (i * 37) % 60) * k), -h + 14.0 + i * h / 8.0 + 300.0 * k * k), (i - 3) * k * 2.0)
			b.draw_colored_polygon(PackedVector2Array([Vector2(-15, -12), Vector2(14, -13), Vector2(16, 11), Vector2(-13, 13)]), Color(stone.darkened(0.1 * (i % 3)), 1.0 - clampf(k, 0.0, 1.0)))
	b.commit(_cover)
