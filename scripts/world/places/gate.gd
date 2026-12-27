extends "res://scripts/world/places/place.gd"
## A barrier across the way. It opens for good once `after` waves of the map
## are won ("wood" burns down, "iron" and "stone" rise, "light" goes out), or
## when its place calls open() (a lamp is lit, a mirror is turned: `lock`).

var _shape: CollisionShape2D
var _open := -1.0          # seconds since it opened, < 0 = shut
var _bars: Node2D
var _h := 200.0
var _look := "wood"


func _build() -> void:
	_h = float(place.h)
	_look = String(place.get("look", "wood"))
	if place.has("lock"):
		add_to_group("gate_%s" % place.lock)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(x1 - x0, _h)
	_shape.shape = r
	_shape.position = Vector2((x0 + x1) * 0.5, y - _h * 0.5)
	body.add_child(_shape)
	add_child(body)
	_layer(-1, _paint_frame)
	_bars = _layer(1, _paint_bars)


func is_open() -> bool:
	return _open >= 0.0


func open(quiet := false) -> void:
	if is_open():
		return
	_open = 5.0 if quiet else 0.0
	_shape.set_deferred("disabled", true)
	if not quiet and _awake():
		Sfx.play("explosion" if _look == "wood" else "warning", 0.8)
		GameFeel.hit_spark(Vector2((x0 + x1) * 0.5, y - _h * 0.4), 0.0, edge, 2.2)
	_bars.queue_redraw()


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	if _open < 0.0:
		if not place.has("lock") and MapGen.cleared >= int(place.after):
			open()
		elif place.get("lock", "") == "lamps_0" and MapGen.cleared > 0 and _me(700.0) != null:
			_tell("DIE SCHWARZE NACHT", "Entzünde jede Lampe mit einem Schlag")
	elif _open < 1.5:
		_open += delta
		_bars.queue_redraw()


func _paint_frame(b: MeshBrush) -> void:
	if _look == "light":
		return
	var c := ground.lightened(0.16)
	for x: float in [x0 - 16.0, x1]:
		b.grad(Rect2(x, y - _h, 16, _h), c, c.darkened(0.45))
	b.grad(Rect2(x0 - 24, y - _h - 26, x1 - x0 + 48, 30), c.lightened(0.1), c.darkened(0.2))
	b.draw_rect(Rect2(x0 - 24, y - _h - 26, x1 - x0 + 48, 4), edge)


func _paint_bars(b: MeshBrush) -> void:
	var k := clampf(_open / 1.2, 0.0, 1.0) if _open >= 0.0 else 0.0
	if k >= 1.0:
		return
	var w := x1 - x0
	match _look:
		"wood":
			var a := 1.0 - k
			for i in int(_h / 26.0):
				var py := y - 26.0 * (i + 1)
				var fall := k * k * (180.0 + (i * 53) % 90)
				var tilt := sin(i * 2.4) * (6.0 + 60.0 * k)
				var c := Color(0.36, 0.25, 0.17).darkened(0.12 * (i % 3))
				b.draw_line(Vector2(x0 - 12, py + 12 + tilt * 0.3 + fall), Vector2(x1 + 12, py + 12 - tilt * 0.3 + fall), Color(c, a), 18.0)
				b.draw_circle(Vector2(x0 + 4, py + 12 + fall), 3.0, Color(0.7, 0.6, 0.5, a))
			if k > 0.0:
				b.glow(Vector2((x0 + x1) * 0.5, y - _h * 0.5), 110, _h * 0.7, Color(1.0, 0.5, 0.2, 0.6 * (1.0 - k)))
		"light":
			var c := Color(0.75, 0.45, 1.0, 0.75 * (1.0 - k))
			b.glow(Vector2((x0 + x1) * 0.5, y - _h * 0.5), 90, _h * 0.62, Color(c, 0.4 * (1.0 - k)))
			for i in 4:
				b.grad(Rect2(x0 + i * w / 4.0 + 2.0, y - _h, w / 4.0 - 4.0, _h), Color(c.lightened(0.3), 0.15 * (1.0 - k)), c)
		_:
			var up := k * _h
			var c := Color(0.36, 0.36, 0.42) if _look == "iron" else ground.lightened(0.3)
			var n := 4
			for i in n:
				b.grad(Rect2(x0 + (i + 0.2) * w / n, y - _h, w / n * 0.62, _h - up), c.lightened(0.2), c.darkened(0.3))
			var by := y - _h + 26.0
			while by < y - up:
				b.draw_rect(Rect2(x0, by, w, 7), c.darkened(0.15))
				by += 52.0
