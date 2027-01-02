extends "res://scripts/world/objects/map_object.gd"
## Bursts when it is hit and sets off the others around it. Grows back.
## Looks: "fruit" (forest), "barrel" (powder, harbor), "pot" (embers, village
## and fortress), "shard" (a bubble of the rift).

const FUSE := 0.16
const BACK := 15.0
const COLORS := {"fruit": Color(1.0, 0.5, 0.2), "barrel": Color(1.0, 0.6, 0.25), "pot": Color(1.0, 0.45, 0.15), "shard": Color(0.72, 0.4, 1.0)}

var _fuse := -1.0
var _heavy := false


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-24, -58), Vector2(48, 58))


func can_use() -> bool:
	return _cool <= 0.0 and _fuse < 0.0


func trigger(_dir: float, _strong: bool) -> void:
	if can_use():
		_fuse = FUSE
		queue_redraw()


func _tick(delta: float) -> void:
	if _fuse >= 0.0:
		_fuse -= delta
		if _fuse < 0.0:
			_burst()
	elif _cool > 0.0 and _cool < 0.6:
		queue_redraw()   # growing back
	elif scale != Vector2.ONE and _cool <= 0.0:
		scale = Vector2.ONE


func _burst() -> void:
	_cool = BACK
	queue_redraw()
	var at := global_position + Vector2(0, -34)
	var c: Color = COLORS.get(look, COLORS.fruit)
	Sfx.play("explosion", 1.15)
	GameFeel.shake(5.0)
	GameFeel.hit_spark(at, 0.0, c, 2.2)
	var ring := preload("res://scripts/fx/ring_fx.gd").new()
	ring.position = at
	ring.radius = ObjectData.FRUIT_RADIUS
	ring.color = c
	GameFeel.fx_root.add_child(ring)
	for e in foes():
		var to: Vector2 = e.hurtbox_rect().get_center() - at
		if to.length() < ObjectData.FRUIT_RADIUS + 20.0:
			hurt(e, ObjectData.SHARE.fruit, Vector2(signf(to.x) * 480.0, -320.0))
	# Whatever stands close goes off too. Every client works this out itself.
	for o in get_tree().get_nodes_in_group(GROUP):
		if o != self and o.can_use() and o.hit_rect().get_center().distance_to(at) < ObjectData.FRUIT_RADIUS + 10.0:
			o.trigger(signf(o.global_position.x - global_position.x), true)
	for life in get_tree().get_nodes_in_group("small_life"):
		life.blast(at, ObjectData.FRUIT_RADIUS)


func _paint(b: MeshBrush) -> void:
	var c: Color = COLORS.get(look, COLORS.fruit)
	if _cool > 0.0:
		# What is left: a stalk, some splinters.
		if look == "fruit":
			_stalk(b)
		else:
			for i in 4:
				b.draw_colored_polygon(PackedVector2Array([Vector2(-22 + i * 11, 0), Vector2(-14 + i * 11, 0), Vector2(-19 + i * 11 + (i % 2) * 5, -7 - (i % 3) * 3)]), ground.darkened(0.35))
		if _cool > 0.6:
			return
		b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (1.0 - _cool / 0.6))
	var hot := c.lightened(0.5) if _fuse >= 0.0 else c
	var pic: String = {"fruit": "fruit", "barrel": "bomb", "pot": "pot"}.get(look, "")
	if pic != "" and FotoThings.has(pic):
		var beat := 1.0 if _fuse >= 0.0 else 0.35
		b.glow(Vector2(0, -36), 46, 46, Color(hot, 0.4 * beat))
		FotoThings.put(b, pic, Vector2.ZERO, Color.WHITE if _fuse < 0.0 else Color(1.5, 1.1, 0.9))
		if look == "barrel":
			b.glow(Vector2(6, -63), 18, 18, Color(1, 0.7, 0.3, 0.9))
		elif look == "pot":
			b.glow(Vector2(0, -48), 34, 26, Color(1, 0.45, 0.12, 0.5))
		b.draw_set_transform(Vector2.ZERO)
		return
	match look:
		"fruit":
			_stalk(b)
			b.glow(Vector2(0, -36), 46, 46, Color(hot, 0.35))
			b.draw_circle(Vector2(0, -34), 21, hot.darkened(0.42))
			b.draw_circle(Vector2(-2, -37), 17, hot.darkened(0.12))
			b.draw_circle(Vector2(-6, -42), 7, hot.lightened(0.35))
			for a: float in [-0.7, 0.0, 0.7]:
				b.draw_line(Vector2(sin(a) * 6, -54), Vector2(sin(a) * 19, -34 - cos(a) * 5), Color(0.45, 0.12, 0.05, 0.7), 2.0)
			b.draw_colored_polygon(PackedVector2Array([Vector2(-12, -54), Vector2(0, -62), Vector2(12, -54), Vector2(0, -49)]), Color(0.3, 0.5, 0.2))
		"barrel":
			var wood := Color(0.45, 0.29, 0.17)
			b.draw_colored_polygon(PackedVector2Array([Vector2(-17, 0), Vector2(-23, -26), Vector2(23, -26), Vector2(17, 0)]), wood.darkened(0.15))
			b.draw_colored_polygon(PackedVector2Array([Vector2(-23, -26), Vector2(-17, -52), Vector2(17, -52), Vector2(23, -26)]), wood.lightened(0.05))
			for y: float in [-9, -43]:
				b.draw_rect(Rect2(-21, y - 3, 42, 6), Color(0.2, 0.2, 0.24))
			b.draw_colored_polygon(PackedVector2Array([Vector2(-11, -26), Vector2(0, -38), Vector2(11, -26), Vector2(0, -14)]), hot)
			b.draw_line(Vector2(0, -52), Vector2(7, -62), Color(0.8, 0.75, 0.6), 2.5)
			b.glow(Vector2(7, -63), 18, 18, Color(1, 0.7, 0.3, 0.8))
		"pot":
			var clay := Color(0.5, 0.27, 0.18)
			b.glow(Vector2(0, -44), 48, 40, Color(hot, 0.4))
			b.draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(-24, -20), Vector2(-20, -38), Vector2(20, -38), Vector2(24, -20), Vector2(12, 0)]), clay)
			b.draw_colored_polygon(PackedVector2Array([Vector2(-12, 0), Vector2(-24, -20), Vector2(-20, -38), Vector2(-10, -38), Vector2(-13, -20), Vector2(-5, 0)]), clay.lightened(0.14))
			b.draw_rect(Rect2(-22, -43, 44, 7), clay.darkened(0.3))
			for i in 3:
				b.draw_line(Vector2(-13 + i * 11, -32), Vector2(-8 + i * 11, -14), hot, 3.0)
			for i in 3:
				var x := -11.0 + i * 11.0
				b.draw_colored_polygon(PackedVector2Array([Vector2(x - 7, -42), Vector2(x + 7, -42), Vector2(x + 1, -58 - (i % 2) * 8)]), hot.lightened(0.15 * i))
		_:
			b.glow(Vector2(0, -34), 52, 52, Color(hot, 0.4))
			b.draw_circle(Vector2(0, -34), 23, Color(0.12, 0.04, 0.22, 0.95))
			b.draw_arc(Vector2(0, -34), 23, 0.0, TAU, 26, hot, 3.0)
			b.draw_arc(Vector2(0, -34), 14, 0.4, 3.6, 12, Color(hot, 0.7), 2.5)
			b.draw_circle(Vector2(-7, -42), 4, Color(1, 0.9, 1.0, 0.9))
	b.draw_set_transform(Vector2.ZERO)


func _stalk(b: MeshBrush) -> void:
	var leaf := Color(0.2, 0.38, 0.18)
	for s: float in [-1.0, 1.0]:
		b.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s * 16, -15), Vector2(s * 36, -9), Vector2(s * 18, -4)]), leaf if s < 0 else leaf.lightened(0.1))
	b.draw_line(Vector2.ZERO, Vector2(0, -16), leaf.darkened(0.2), 6.0)
