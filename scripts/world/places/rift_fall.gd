extends "res://scripts/world/places/place.gd"
## Himmelsriss: the ground is gone. One falls for seconds through the rift,
## steers around the debris along a trail of light, and is thrown out on the
## other side. The rocks only cost a little life, the fall itself nothing.

const FALL_SPEED := 660.0
const BUMP := 0.03
const LIGHT := Color(0.75, 0.9, 1.0)

var _depth := 0.0
var _taken := {}
var _bump_t := 0.0
var _inside := false
var _things: Node2D


func _build() -> void:
	_depth = place.depth
	_layer(0, _paint_shaft)
	_things = _layer(3, _paint_things)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	_bump_t = maxf(0.0, _bump_t - delta)
	_things.queue_redraw()
	var p := _me()
	if p == null or p.global_position.y < y + 30.0:
		_inside = false
		return
	if not _inside:
		_inside = true
		_taken.clear()
		Sfx.play("dash", 0.5)
	p.velocity.y = minf(p.velocity.y, FALL_SPEED)
	var c: Vector2 = p.global_position + Vector2(0, -42)
	for r: Vector3 in place.rocks:
		var d := c - Vector2(r.x, r.y)
		if _bump_t <= 0.0 and d.length() < r.z + 24.0:
			_bump_t = 0.45
			p.velocity = Vector2(signf(d.x if d.x != 0.0 else 1.0) * 460.0, -120.0)
			_sting(p, BUMP)
			Sfx.play("hurt", 1.1)
			GameFeel.shake(5.0)
			GameFeel.hit_spark(c, 0.0, Color(0.75, 0.5, 1.0), 1.4)
	var motes: Array = place.motes
	for i in motes.size():
		if not _taken.has(i) and c.distance_to(motes[i]) < 62.0:
			_taken[i] = true
			p.add_energy(4.0)
			p.heal(p.stats.max_hp * 0.01)
			Sfx.play("orb", 1.0 + 0.03 * _taken.size())
	if p.global_position.y > y + _depth:
		_out(p)


func _out(p: Node2D) -> void:
	_inside = false
	p.global_position = Vector2(x1 + 80.0, y - 40.0)
	p.throw_up(Vector2(240.0, -640.0))
	Sfx.play("aura", 1.3)
	GameFeel.shake(6.0)
	GameFeel.hit_spark(p.global_position, 1.0, Color(0.8, 0.5, 1.0), 2.4)
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("snap"):
		cam.snap()
	if _taken.size() == (place.motes as Array).size():
		GameFeel.text_popup(p.global_position + Vector2(0, -90), "Perfekter Fall!", LIGHT)
		var main := get_tree().current_scene
		if main and main.has_method("_on_xp_collected"):
			main._on_xp_collected(int(round(8.0 * GameState.enemy_mult())))


func _paint_shaft(b: MeshBrush) -> void:
	var low := y + _depth + 900.0
	var dark := Color(0.06, 0.02, 0.13)
	b.grad(Rect2(x0, y + 60, x1 - x0, 500), Color(dark, 0.0), dark)
	b.grad(Rect2(x0, y + 560, x1 - x0, low - y - 560), dark, Color(0.26, 0.1, 0.42))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0)
	for i in 90:
		var at := Vector2(rng.randf_range(x0, x1), y + rng.randf_range(400, _depth + 500))
		b.draw_rect(Rect2(at, Vector2(3, 3)), Color(0.8, 0.7, 1.0, rng.randf_range(0.2, 0.7)))
	# The rift itself, zigzagging down.
	var p := Vector2((x0 + x1) * 0.5, y + 300)
	var w := 2.0
	while p.y < low - 200.0:
		var q := p + Vector2(clampf(rng.randf_range(-120, 120), x0 + 160 - p.x, x1 - 160 - p.x), rng.randf_range(90, 190))
		var w2 := minf(w + 4.0, 34.0) * rng.randf_range(0.8, 1.15)
		for band: Array in [[3.4, Color(0.5, 0.2, 0.85, 0.16)], [1.9, Color(0.6, 0.28, 0.95, 0.22)], [0.6, Color(0.85, 0.65, 1.0, 0.34)]]:
			var k: float = band[0]
			b.draw_colored_polygon(PackedVector2Array([p - Vector2(w * k, 0), p + Vector2(w * k, 0), q + Vector2(w2 * k, 0), q - Vector2(w2 * k, 0)]), band[1])
		w = w2
		p = q
	# Rock on both sides, down to the end.
	var stone := ground.darkened(0.45)
	for s: float in [-1.0, 1.0]:
		var wall := x0 if s < 0.0 else x1
		b.draw_rect(Rect2(wall - (900.0 if s < 0.0 else 0.0), y + 330, 900, low - y - 330), stone.darkened(0.4))
		var yy := y + 30.0
		while yy < low:
			var h := rng.randf_range(50, 130)
			var out := rng.randf_range(4, 38)
			b.draw_colored_polygon(PackedVector2Array([Vector2(wall + s * 70, yy), Vector2(wall - s * out * 0.4, yy + 8), Vector2(wall - s * out, yy + h * 0.5), Vector2(wall + s * 70, yy + h)]), stone.lightened(rng.randf() * 0.1))
			if rng.randf() < 0.3:
				b.draw_line(Vector2(wall + s * 60, yy + 10), Vector2(wall - s * out * 0.7, yy + h * 0.5), Color(0.72, 0.4, 1.0, 0.7), 3.0)
			yy += h * 0.8
	# The way out.
	var g := Vector2((x0 + x1) * 0.5, y + _depth + 60.0)
	b.glow(g, 620, 420, Color(0.85, 0.6, 1.0, 0.9))
	b.glow(g, 380, 200, Color(1, 0.95, 1.0, 0.9))


func _paint_things(b: MeshBrush) -> void:
	var cam := get_viewport().get_camera_2d()
	var mid := cam.get_screen_center_position().y if cam else y
	for i in 7:
		# At the edge: arrows of light that lead down.
		var k := fposmod(_t * 0.8 + i / 7.0, 1.0)
		var at := Vector2((x0 + x1) * 0.5, y + 20 + k * 260)
		b.draw_polyline(PackedVector2Array([at + Vector2(-26, -14), at, at + Vector2(26, -14)]), Color(0.8, 0.65, 1.0, 0.6 * sin(k * PI)), 5.0)
	for r: Vector3 in place.rocks:
		if absf(r.y - mid) > 620.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(r.x * 3.0 + r.y)
		b.draw_set_transform(Vector2(r.x, r.y + sin(_t + r.x) * 6.0), _t * (0.25 if int(r.y) % 2 == 0 else -0.25))
		b.glow(Vector2.ZERO, r.z * 1.6, r.z * 1.6, Color(0.6, 0.3, 0.95, 0.35))
		b.rock(Vector2.ZERO, r.z, r.z * 0.9, ground.lightened(0.12), rng)
		b.draw_line(Vector2(-r.z * 0.5, -r.z * 0.2), Vector2(r.z * 0.3, r.z * 0.4), Color(0.75, 0.45, 1.0, 0.8), 3.0)
		b.draw_set_transform(Vector2.ZERO)
	var motes: Array = place.motes
	for i in motes.size():
		var m: Vector2 = motes[i]
		if _taken.has(i) or absf(m.y - mid) > 620.0:
			continue
		var s := 1.0 + 0.2 * sin(_t * 5.0 + i)
		b.glow(m, 34 * s, 34 * s, Color(LIGHT, 0.6))
		b.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -13), m + Vector2(8, 0), m + Vector2(0, 13), m + Vector2(-8, 0)]), Color(0.95, 0.99, 1.0))
	if _inside:
		for i in 26:
			var at := Vector2(x0 + fposmod(i * 131.0, x1 - x0), mid - 480.0 + fposmod(i * 71.0 - _t * 1500.0, 960.0))
			b.draw_line(at, at + Vector2(0, 70), Color(0.8, 0.75, 1.0, 0.22), 2.0)
