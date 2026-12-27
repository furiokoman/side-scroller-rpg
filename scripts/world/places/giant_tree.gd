extends "res://scripts/world/places/place.gd"
## Waldtempel: a tree so big that the path leads up through its hollow
## trunk. Glowing mushrooms throw whoever lands on them up to the next branch.

const THROW := -1240.0
const GLOW := Color(0.5, 1.0, 0.75)

var _h := 0.0
var _caps: Array = []        # seconds since each mushroom was used
var _shrooms: Node2D
var _air: Node2D


func _build() -> void:
	_h = place.h
	for v in place.bounce:
		_caps.append(9.0)
	_layer(-3, _paint_crown)
	_layer(-2, _paint_inside)
	_shrooms = _layer(1, _paint_shrooms)
	_layer(2, _paint_bark)
	_air = _layer(3, _paint_air)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	var p := _me()
	for i in _caps.size():
		_caps[i] += delta
		if p == null or _caps[i] < 0.25 or p.velocity.y < 0.0:
			continue
		var at: Vector2 = place.bounce[i]
		var d: Vector2 = p.global_position - at
		if absf(d.x) < 50.0 and d.y > -40.0 and d.y < 8.0:
			_caps[i] = 0.0
			p.throw_up(Vector2(p.velocity.x * 0.6, THROW))
			Sfx.play("jump", 0.7)
			GameFeel.hit_spark(at + Vector2(0, -34), 0.0, GLOW, 1.6)
	_shrooms.queue_redraw()
	_air.queue_redraw()


func _paint_crown(b: MeshBrush) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0)
	var c := (x0 + x1) * 0.5
	var top := y - _h
	# Roots and trunk, wider than the shaft.
	var bark := RegionArt.BARK.darkened(0.25)
	b.draw_polygon(PackedVector2Array([Vector2(x0 - 30, top - 60), Vector2(x1 + 30, top + 60), Vector2(x1 + 46, y - 90), Vector2(x0 - 46, y - 150)]), PackedColorArray([bark, bark, bark, bark]))
	b.draw_colored_polygon(PackedVector2Array([Vector2(x1 - 20, y - 120), Vector2(x1 + 46, y - 120), Vector2(x1 + 58, y - 40), Vector2(x1 + 120, y), Vector2(x1 - 20, y)]), bark)
	for i in 9:
		b.draw_line(Vector2(x1 + 8 + i * 4, top + 120 + i * 60), Vector2(x1 + 12 + i * 5, top + 240 + i * 62), bark.darkened(0.3), 3.0)
	for i in 34:
		var a := TAU * i / 34.0
		var at := Vector2(c + cos(a) * rng.randf_range(280, 560), top - 190.0 + sin(a) * rng.randf_range(90, 210))
		var r := rng.randf_range(80, 150)
		b.draw_circle(at, r, Color(0.07, 0.2, 0.13).lightened(rng.randf() * 0.07))
	for i in 26:
		var at := Vector2(c + rng.randf_range(-520, 520), top - 190.0 + rng.randf_range(-190, 60))
		b.draw_circle(at, rng.randf_range(34, 80), Color(0.12, 0.32, 0.18).lightened(rng.randf() * 0.1))


func _paint_inside(b: MeshBrush) -> void:
	var top := y - _h - 90.0
	b.grad(Rect2(x0, top, x1 - x0, _h + 90.0), Color(0.13, 0.19, 0.12), Color(0.14, 0.09, 0.07))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0) + 5
	for i in 16:
		var x := x0 + 50.0 + i * 36.0
		var p := Vector2(x, y)
		while p.y > top:
			var q := Vector2(clampf(p.x + rng.randf_range(-12, 12), x0 + 30, x1 - 30), p.y - rng.randf_range(60, 120))
			b.draw_line(p, Vector2(q.x, maxf(q.y, top)), Color(0.08, 0.05, 0.04, 0.8), rng.randf_range(3, 8))
			p = q
	# Light falls in from above.
	for s: float in [150.0, 330.0, 480.0]:
		b.draw_polygon(PackedVector2Array([Vector2(x0 + s - 26, top), Vector2(x0 + s + 26, top), Vector2(x0 + s - 20, y - 60), Vector2(x0 + s - 150, y - 60)]),
			PackedColorArray([Color(0.85, 1.0, 0.65, 0.34), Color(0.85, 1.0, 0.65, 0.34), Color(0.85, 1.0, 0.65, 0.0), Color(0.85, 1.0, 0.65, 0.0)]))
	for i in 26:
		var at := Vector2(x0 + (50.0 if i % 2 == 0 else x1 - x0 - 50.0) + rng.randf_range(-10, 10), y - rng.randf_range(60, _h))
		b.glow(at, 30, 26, Color(GLOW, 0.4))
		b.draw_circle(at, rng.randf_range(4, 8), GLOW)


func _paint_bark(b: MeshBrush) -> void:
	var bark := RegionArt.BARK.lightened(0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0) + 9
	for r: Rect2 in [Rect2(x0, y - _h - 90.0, 40, _h - 60.0), Rect2(x1 - 40, y - _h, 40, _h)]:
		b.grad(r, bark.lightened(0.06), bark.darkened(0.25))
		var yy := r.position.y + 6.0
		while yy < r.end.y - 30.0:
			var x := r.position.x + rng.randf_range(4, 34)
			b.draw_line(Vector2(x, yy), Vector2(x + rng.randf_range(-4, 4), yy + rng.randf_range(20, 60)), bark.darkened(0.4), 3.0)
			yy += 22.0
	b.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 26, y - 140), Vector2(x0 + 20, y - 176), Vector2(x0 + 60, y - 146), Vector2(x0 + 40, y - 132)]), bark.lightened(0.1))
	b.draw_colored_polygon(PackedVector2Array([Vector2(x1 - 50, y - _h + 2), Vector2(x1 + 16, y - _h - 2), Vector2(x1 + 6, y - _h + 16), Vector2(x1 - 44, y - _h + 16)]), Color(0.3, 0.52, 0.24))


func _paint_shrooms(b: MeshBrush) -> void:
	for i in _caps.size():
		var at: Vector2 = place.bounce[i]
		var k: float = _caps[i]
		var squash := 1.0 + (sin(k * 26.0) * 0.35 * maxf(0.0, 1.0 - k * 1.8) if k < 0.6 else 0.04 * sin(_t * 2.0 + i))
		b.glow(at + Vector2(0, -26), 92, 66, Color(GLOW, 0.36))
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(-13, 0), at + Vector2(-9, -24 * squash), at + Vector2(9, -24 * squash), at + Vector2(13, 0)]), Color(0.86, 0.94, 0.8))
		var cap := PackedVector2Array()
		for n in 13:
			var a := PI + PI * n / 12.0
			cap.append(at + Vector2(cos(a) * 50.0 / squash, -20.0 * squash + sin(a) * 25.0 * squash))
		b.draw_colored_polygon(cap, Color(0.2, 0.62, 0.52))
		b.draw_rect(Rect2(at.x - 46 / squash, at.y - 22 * squash, 92 / squash, 5), GLOW)
		for d: Vector2 in [Vector2(-24, -30), Vector2(3, -37), Vector2(26, -28)]:
			b.draw_circle(at + Vector2(d.x / squash, d.y * squash), 5.0, Color(0.85, 1.0, 0.9))


func _paint_air(b: MeshBrush) -> void:
	for i in 26:
		var k := fposmod(_t * 0.05 * (1.0 + (i % 4) * 0.4) + i * 0.137, 1.0)
		var at := Vector2(x0 + 60 + fposmod(i * 97.0, x1 - x0 - 120.0) + sin(_t * 1.2 + i) * 18.0, y - k * _h)
		var a := sin(k * PI) * (0.5 + 0.5 * sin(_t * 3.0 + i))
		b.glow(at, 13, 13, Color(0.8, 1.0, 0.5, 0.75 * a))
