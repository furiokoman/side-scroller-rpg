extends "res://scripts/world/places/place.gd"
## Nebelhafen: a wave fought on a ship in a storm. The picture rolls with the
## sea, and breakers sweep the deck from one side to the other. Whoever is up
## on the decks or the masts stays dry; enemies are swept along as well.

const CYCLE := 11.0
const WARN := 1.6
const SWEEP := 1.7
const HEIGHT := 104.0
const DAMAGE := 0.04
const ROLL := 0.022          # radians

var _front := INF            # x of the breaker, INF = none
var _dir := 1.0
var _warned := false
var _hit := {}
var _round := -1
var _roll := 0.0
var _flash := 0.0
var _next_flash := 3.0
var _sea: Node2D
var _rain: Node2D
var _on_board := false


func _build() -> void:
	_layer(-2, _paint_rig)
	_layer(-1, _paint_hull)
	_sea = _layer(5, _paint_sea)
	_rain = _layer(31, _paint_rain)


func _exit_tree() -> void:
	_set_roll(0.0)


func _set_roll(a: float) -> void:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	if cam:
		cam.ignore_rotation = false
		cam.rotation = a


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		_sea.visible = false
		_rain.visible = false
		return
	_sea.visible = true
	_t += delta
	MapClock.tick(delta)
	var p := _me(60.0)
	_on_board = p != null
	_rain.visible = _on_board
	# The options' "Bildschirmwackeln" also calms the sea.
	var want := sin(MapClock.now() * 0.9) * ROLL * clampf(Settings.shake, 0.0, 1.0) if _on_board else 0.0
	_roll = lerpf(_roll, want, 1.0 - exp(-3.0 * delta))
	_set_roll(_roll)
	_breaker(p)
	_flash = maxf(0.0, _flash - delta * 2.4)
	_next_flash -= delta
	if _next_flash <= 0.0:
		_next_flash = randf_range(4.0, 9.0)
		if _on_board:
			_flash = 1.0
			Sfx.play("explosion", 0.45)
	_sea.queue_redraw()
	_rain.queue_redraw()


## Timing from MapClock, so every player sees the same breaker.
func _breaker(p: Node2D) -> void:
	var now := MapClock.now()
	var n := int(now / CYCLE)
	var k := fmod(now, CYCLE) - (CYCLE - SWEEP)
	_dir = 1.0 if n % 2 == 0 else -1.0
	if k < -WARN:
		_front = INF
		_warned = false
		return
	if k < 0.0:
		_front = INF
		if not _warned and _on_board:
			_warned = true
			Sfx.play("warning", 1.2)
		return
	if n != _round:
		_round = n
		_hit.clear()
		if _on_board:
			Sfx.play("wave", 0.5)
			GameFeel.shake(4.0)
	var way := k / SWEEP
	_front = lerpf(x0 - 80.0, x1 + 80.0, way) if _dir > 0.0 else lerpf(x1 + 80.0, x0 - 80.0, way)
	var low := y - HEIGHT * 0.75
	if p and not _hit.has(p) and absf(p.global_position.x - _front) < 55.0 and p.global_position.y > low:
		_hit[p] = true
		if not p.invulnerable:
			_sting(p, DAMAGE)
			p.throw_up(Vector2(_dir * 420.0, -330.0))
			p.env_push = _dir * 300.0
			p.env_push_t = 0.45
			Sfx.play("hurt")
	for e in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(e) or not e.has_method("shove") or e.ai == e.AI.DEAD:
			continue
		if absf(e.global_position.x - _front) < 55.0 and e.global_position.y > low:
			_hit[e] = true
			MapObject.hurt(e, 0.1, Vector2(_dir * 520.0, -300.0))


func _paint_rig(b: MeshBrush) -> void:
	var wood := Color(0.27, 0.18, 0.13)
	var sail := Color(0.62, 0.68, 0.7)
	# Bowsprit and stern lantern
	b.draw_line(Vector2(x1 - 60, y - 128), Vector2(x1 + 190, y - 270), wood, 14.0)
	b.draw_line(Vector2(x0 + 40, y - 128), Vector2(x0 - 30, y - 230), wood, 8.0)
	b.glow(Vector2(x0 - 30, y - 250), 120, 120, Color(1.0, 0.75, 0.35, 0.45))
	b.draw_rect(Rect2(x0 - 42, y - 268, 24, 34), Color(1.0, 0.82, 0.45))
	var i := 0
	for x: float in [x0 + 485.0, x0 + 700.0, x0 + 925.0]:
		var top := y - (690.0 if i != 1 else 830.0)
		b.grad(Rect2(x - 11, top, 22, y - top), wood.lightened(0.1), wood.darkened(0.2))
		for lvl in 2:
			var sy := top + 60.0 + lvl * 150.0
			var w := 92.0 + lvl * 22.0
			b.draw_rect(Rect2(x - w - 12, sy - 6, w * 2.0 + 24, 9), wood.darkened(0.2))
			# Full of wind, one of them torn.
			var pts := PackedVector2Array([Vector2(x - w, sy), Vector2(x + w, sy)])
			for n in range(8, -1, -1):
				var k := n / 8.0
				pts.append(Vector2(x - w + w * 2.0 * k + 14.0, sy + 108.0 + sin(k * PI) * 20.0 - (26.0 if (i + lvl + n) % 5 == 0 else 0.0)))
			b.draw_colored_polygon(pts, sail.darkened(0.12 * lvl + 0.08 * (i % 2)))
			for n in 3:
				b.draw_line(Vector2(x - w * 0.5 + n * w * 0.5, sy + 4), Vector2(x - w * 0.5 + n * w * 0.5 + 9, sy + 100), sail.darkened(0.3), 2.0)
		b.draw_colored_polygon(PackedVector2Array([Vector2(x, top - 4), Vector2(x + 58, top + 8), Vector2(x, top + 22)]), Color(0.65, 0.16, 0.16))
		for s: float in [-1.0, 1.0]:
			b.draw_line(Vector2(x, top + 30), Vector2(x + s * 190.0, y - 30), Color(0.12, 0.1, 0.1), 2.0)
		i += 1
	# Cabins under the raised decks.
	for a: float in [x0 + 20.0, x0 + 1050.0]:
		b.grad(Rect2(a + 8, y - 110, 314, 110), Color(0.34, 0.22, 0.15), Color(0.2, 0.13, 0.1))
		for n in 9:
			b.draw_rect(Rect2(a + 20 + n * 35, y - 110, 3, 110), Color(0.13, 0.08, 0.07))
		for n in 3:
			var at := Vector2(a + 62 + n * 96, y - 62)
			b.glow(at, 52, 46, Color(1.0, 0.7, 0.3, 0.35))
			b.draw_circle(at, 15, Color(0.6, 0.42, 0.22))
			b.draw_circle(at, 11, Color(1.0, 0.8, 0.45))


func _paint_hull(b: MeshBrush) -> void:
	var wood := Color(0.36, 0.23, 0.15)
	b.draw_polygon(PackedVector2Array([Vector2(x0 - 40, y - 6), Vector2(x1 + 70, y - 6), Vector2(x1 - 30, y + 330), Vector2(x0 + 50, y + 330)]),
		PackedColorArray([wood, wood, wood.darkened(0.6), wood.darkened(0.6)]))
	for n in 5:
		b.draw_line(Vector2(x0 - 30 + n * 6, y + 34 + n * 24), Vector2(x1 + 58 - n * 8, y + 34 + n * 24), wood.darkened(0.4), 3.0)
	b.draw_line(Vector2(x0 - 34, y + 30), Vector2(x1 + 60, y + 30), Color(0.72, 0.55, 0.26), 6.0)
	var x := x0
	while x < x1:
		b.grad(Rect2(x, y, 62, 15), wood.lightened(0.24), wood.lightened(0.05))
		x += 64.0
	b.draw_rect(Rect2(x0 - 44, y - 4, x1 - x0 + 116, 5), wood.lightened(0.42))
	for n in 11:
		var at := Vector2(x0 + 90 + n * 122, y + 66)
		b.draw_rect(Rect2(at - Vector2(14, 12), Vector2(28, 24)), Color(0.1, 0.07, 0.06))
		b.draw_circle(at, 8, Color(0.3, 0.3, 0.33))


func _paint_sea(b: MeshBrush) -> void:
	var c := Color(0.08, 0.24, 0.32)
	var a := x0 - 190.0
	var e := x1 + 190.0
	for row in 2:
		var pts := []
		var n := 44
		for i in n + 1:
			var x := lerpf(a, e, i / float(n))
			pts.append(Vector2(x, y + 98.0 + row * 34.0 + sin(x * 0.012 + _t * (1.9 - row * 0.5) + row * 2.0) * 17.0 + sin(x * 0.031 - _t * 2.3) * 7.0))
		var top := Color(c.lightened(0.12 - row * 0.06), 0.88)
		for i in n:
			b.draw_polygon(PackedVector2Array([pts[i], pts[i + 1], Vector2(pts[i + 1].x, y + 900.0), Vector2(pts[i].x, y + 900.0)]), PackedColorArray([top, top, c.darkened(0.6), c.darkened(0.6)]))
			b.draw_line(pts[i], pts[i + 1], Color(0.75, 0.92, 0.97, 0.75 - row * 0.3), 4.0)
	var k := fmod(MapClock.now(), CYCLE) - (CYCLE - SWEEP)
	if k > -WARN and k < 0.0:
		# Spray where it will come from.
		var side := x0 if _dir > 0.0 else x1
		var g := 1.0 + k / WARN
		for i in 12:
			b.draw_circle(Vector2(side + sin(i * 2.4) * 60.0, y + 20.0 - g * (40.0 + (i % 5) * 34.0)), 5.0 + (i % 3) * 4.0, Color(0.85, 0.96, 1.0, 0.75 * g))
	if is_finite(_front):
		var f := Vector2(_front, y)
		var pts := PackedVector2Array([f + Vector2(-_dir * 330, 0), f + Vector2(-_dir * 210, -46), f + Vector2(-_dir * 90, -88), f + Vector2(-_dir * 10, -HEIGHT - 14),
			f + Vector2(_dir * 42, -HEIGHT + 2), f + Vector2(_dir * 58, -HEIGHT + 30), f + Vector2(_dir * 26, -HEIGHT + 34), f + Vector2(_dir * 14, -40), f + Vector2(_dir * 34, 0)])
		b.draw_colored_polygon(pts, Color(0.2, 0.5, 0.6, 0.86))
		b.draw_polyline(pts.slice(0, 7), Color(0.92, 0.99, 1.0, 0.95), 7.0)
		for i in 14:
			b.draw_circle(f + Vector2(_dir * (30.0 + 18.0 * sin(i * 3.1 + _t * 20.0)) - _dir * i * 9.0, -HEIGHT + 24.0 - absf(sin(i * 1.7 + _t * 15.0)) * 44.0), 4.0 + (i % 3) * 3.0, Color(0.93, 0.99, 1.0, 0.8))


func _paint_rain(b: MeshBrush) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var view := get_viewport_rect().size / cam.zoom * 1.1
	var o := cam.get_screen_center_position() - view * 0.5
	for i in 70:
		var sp := 1300.0 + (i % 5) * 160.0
		var at := o + Vector2(fposmod(i * 191.0 - _t * 420.0, view.x), fposmod(i * 137.0 + _t * sp, view.y))
		b.draw_line(at, at + Vector2(-11, 36), Color(0.78, 0.88, 0.96, 0.32), 2.0)
	if _flash > 0.0 and not Settings.reduce_flashes:
		b.draw_rect(Rect2(o, view), Color(0.8, 0.9, 1.0, 0.24 * _flash * _flash))
