extends "res://scripts/world/places/place.gd"
## A slab of rock in the rift: the ground pieces with `n` = slab. After the
## wave it cracks and falls, and everyone on it falls along to the next one.

const CRACK := 1.5

var _parts: Array = []       # ground pieces of the running map
var _bodies: Array = []
var _go := -1.0              # seconds since the wave was won
var _slab: Node2D


func _build() -> void:
	for g: Dictionary in MapGen.current.ground:
		if int(g.get("n", -1)) == int(place.slab) and g.x0 >= x0 - 1.0 and g.x1 <= x1 + 1.0 and absf(float(g.y) - y) < 200.0:
			_parts.append(g)
			var body := StaticBody2D.new()
			body.collision_layer = 1
			body.collision_mask = 0
			var shape := CollisionShape2D.new()
			var r := RectangleShape2D.new()
			r.size = Vector2(g.x1 - g.x0, g.thick)
			shape.shape = r
			shape.position = Vector2((g.x0 + g.x1) * 0.5, g.y + g.thick * 0.5)
			body.add_child(shape)
			add_child(body)
			_bodies.append(shape)
	if MapGen.cleared >= int(place.after):
		_drop(true)
	_slab = _layer(0, _paint)


func _drop(quiet := false) -> void:
	for s: CollisionShape2D in _bodies:
		s.set_deferred("disabled", true)
	for g: Dictionary in _parts:
		g["gone"] = true
	# What stood on it falls as well.
	for id: int in place.groups:
		get_tree().call_group("plats_%d" % id, "show_all", false, quiet)
	get_tree().call_group("small_life", "sweep", Rect2(x0, y - 500.0, x1 - x0, 510.0))
	if quiet:
		_go = 99.0
		return
	Sfx.play("explosion", 0.6)
	GameFeel.shake(14.0)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _go > 3.0:
		return
	if _go < 0.0:
		if MapGen.cleared >= int(place.after):
			_go = 0.0
			Sfx.play("warning", 0.6)
			GameFeel.shake(5.0)
		return
	var before := _go
	_go += delta
	if before < CRACK and _go >= CRACK:
		_drop()
	_slab.queue_redraw()


func _paint(b: MeshBrush) -> void:
	var fall := maxf(0.0, _go - CRACK)
	if fall > 1.4:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(y) + 11
	var c := ground.lightened(0.16)
	for g: Dictionary in _parts:
		# Chunks side by side; when it breaks each one tumbles its own way.
		var x: float = g.x0
		var i := 0
		while x < g.x1 - 1.0:
			var w := minf(rng.randf_range(110.0, 190.0), g.x1 - x)
			if g.x1 - x - w < 60.0:
				w = g.x1 - x
			var v := rng.randf_range(0.6, 1.3)
			var d := Vector2((x + w * 0.5 - (x0 + x1) * 0.5) * 0.25 * fall, 1100.0 * v * fall * fall)
			var jig := 3.0 * sin(_go * 40.0 + i) if _go >= 0.0 and fall == 0.0 else 0.0
			b.draw_set_transform(Vector2(x + w * 0.5, float(g.y) + jig) + d, fall * (1.0 if i % 2 == 0 else -1.0) * v * 0.8)
			var h := rng.randf_range(0.7, 1.35) * 110.0
			b.draw_polygon(PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.42, h * 0.55), Vector2(w * 0.1, h), Vector2(-w * 0.35, h * 0.7)]),
				PackedColorArray([c, c, c.darkened(0.35), c.darkened(0.6), c.darkened(0.45)]))
			b.rock(Vector2(0, h * 0.4), w * 0.25, 14, c.lightened(0.08), rng)
			b.draw_rect(Rect2(-w * 0.5, 0, w, 12), edge.darkened(0.2))
			b.draw_rect(Rect2(-w * 0.5, 0, w, 4), edge.lightened(0.25))
			if _go >= 0.0:
				b.draw_line(Vector2(w * 0.5 - 2, 0), Vector2(w * 0.44, h * 0.6), Color(0.85, 0.6, 1.0, 0.9), 4.0)
			x += w
			i += 1
	b.draw_set_transform(Vector2.ZERO)
