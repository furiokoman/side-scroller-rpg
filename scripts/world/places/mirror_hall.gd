extends "res://scripts/world/places/place.gd"
## Sonnenfeste: a hall with a hole in its roof. The sunbeam falls on the
## mirror in the middle and from there to wherever the mirrors point. A blow
## turns a mirror to its next side (objects/hall_mirror.gd, so co-op players
## see the same beam); enemies in the beam burn, players only shine.

const EVERY := 0.22
const SHARE := 0.045
const REACH := 36.0          # a mirror catches a beam this close
const LIGHT := Color(1.0, 0.86, 0.45)

var _mirrors: Array = []
var _path := PackedVector2Array()
var _state := ""
var _tick := 0.0
var _beam: Node2D


func _build() -> void:
	_layer(-2, _paint_hall)
	_beam = _layer(4, _paint_beam)
	_find.call_deferred()


func _find() -> void:
	_mirrors = get_tree().get_nodes_in_group(MapObject.GROUP).filter(func(o: Node) -> bool: return o.has_method("aim"))
	_mirrors.sort_custom(func(a: Node, b: Node) -> bool: return a.id < b.id)
	var at: Array = place.mirrors
	var to := func(i: int, k: int) -> float: return (Vector2(at[k]) - Vector2(at[i])).angle()
	# What each one can point at: the others, and along the floor.
	var sides := [
		[to.call(0, 3), to.call(0, 1), to.call(0, 2), to.call(0, 4)],
		[to.call(1, 3), 0.0, deg_to_rad(68.0)],
		[to.call(2, 4), PI, deg_to_rad(112.0)],
		[PI, 0.0, to.call(3, 1)],
		[0.0, PI, to.call(4, 2)],
	]
	for i in mini(_mirrors.size(), 5):
		_mirrors[i].sides = sides[i]
		_mirrors[i].queue_redraw()


func _trace() -> void:
	_path = PackedVector2Array([Vector2(place.mirrors[0]) + Vector2(-60, -640)])
	if _mirrors.is_empty():
		return
	var seen := []
	var i := 0
	while i >= 0 and not seen.has(i):
		seen.append(i)
		var from: Vector2 = _mirrors[i].global_position
		_path.append(from)
		var d := Vector2.from_angle(_mirrors[i].aim())
		# As far as the walls or the floor allow ...
		var reach := 2000.0
		if absf(d.x) > 0.001:
			reach = minf(reach, ((x1 if d.x > 0.0 else x0) - from.x) / d.x)
		if d.y > 0.001:
			reach = minf(reach, (y - from.y) / d.y)
		# ... or to the nearest mirror in the way.
		var next := -1
		for k in _mirrors.size():
			var rel: Vector2 = _mirrors[k].global_position - from
			if k != i and rel.dot(d) > 40.0 and rel.dot(d) < reach + 1.0 and absf(rel.cross(d)) < REACH:
				reach = rel.dot(d)
				next = k
		if next < 0 or seen.has(next):
			_path.append(from + d * reach)
		i = next


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	var state := ",".join(_mirrors.map(func(m: Node) -> String: return str(m.side)))
	if state != _state or _path.is_empty():
		_state = state
		_trace()
	_tick += delta
	if _tick >= EVERY:
		_tick = 0.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_method("shove") and e.ai != e.AI.DEAD and _lit(e.hurtbox_rect()):
				MapObject.hurt(e, SHARE, Vector2(0, -20))
				GameFeel.hit_spark(e.hurtbox_rect().get_center(), 0.0, LIGHT, 0.7)
	_beam.queue_redraw()


func _lit(box: Rect2) -> bool:
	var c := box.get_center()
	for i in range(1, _path.size() - 1):
		var q := Geometry2D.get_closest_point_to_segment(c, _path[i], _path[i + 1])
		if box.grow(20.0).has_point(q):
			return true
	return false


func _paint_beam(b: MeshBrush) -> void:
	var k := (0.75 if Settings.reduce_flashes else 0.9) + 0.1 * sin(_t * 9.0)
	for i in _path.size() - 1:
		var w := 1.5 if i == 0 else 1.0
		b.draw_line(_path[i], _path[i + 1], Color(1.0, 0.7, 0.25, 0.2 * k), 52.0 * w)
		b.draw_line(_path[i], _path[i + 1], Color(1.0, 0.85, 0.45, 0.45 * k), 26.0 * w)
		b.draw_line(_path[i], _path[i + 1], Color(1, 1, 0.92, 0.9 * k), 8.0 * w)
		b.glow(_path[i + 1], 80, 80, Color(1.0, 0.9, 0.55, 0.7 * k))
		var d := _path[i + 1] - _path[i]
		for n in int(d.length() / 90.0):
			var at := _path[i] + d * fposmod((n + _t * 1.6) * 90.0 / d.length(), 1.0)
			b.draw_circle(at + d.normalized().orthogonal() * sin(n * 2.0 + _t * 3.0) * 14.0, 2.5, Color(1, 1, 0.8, 0.9 * k))


func _paint_hall(b: MeshBrush) -> void:
	var stone := Color(0.5, 0.3, 0.2)
	var top := y - 640.0
	b.grad(Rect2(x0, top, x1 - x0, 640), stone.darkened(0.62), stone.darkened(0.35))
	var i := 0
	var yy := top + 10.0
	while yy < y - 10.0:
		var x := x0 - (i % 2) * 50.0
		while x < x1:
			var l := maxf(x, x0)
			b.draw_rect(Rect2(l, yy, minf(x + 96.0, x1) - l, 38), Color(stone.darkened(0.48 + 0.05 * ((i * 3 + int(x)) % 3)), 0.7))
			x += 100.0
		yy += 42.0
		i += 1
	# Columns with a sun disc between them.
	for n in 6:
		var x := x0 + 20.0 + n * 264.0
		b.grad(Rect2(x, top, 44, 640), stone.lightened(0.12), stone.darkened(0.15))
		b.draw_rect(Rect2(x + 34, top, 10, 640), Color(stone.darkened(0.45), 0.8))
		for s: float in [y - 26.0, y - 420.0]:
			b.draw_rect(Rect2(x - 10, s, 64, 26), stone.lightened(0.22))
		if n < 5:
			var c := Vector2(x + 154.0, y - 440.0)
			b.glow(c, 110, 110, Color(1.0, 0.7, 0.3, 0.25))
			for r in 12:
				var a := TAU * r / 12.0
				b.draw_line(c + Vector2(cos(a), sin(a)) * 44.0, c + Vector2(cos(a), sin(a)) * 62.0, Color(0.85, 0.6, 0.26), 6.0)
			b.draw_circle(c, 38, Color(0.85, 0.6, 0.26))
			b.draw_circle(c, 29, Color(0.98, 0.8, 0.45))
			b.draw_colored_polygon(PackedVector2Array([c + Vector2(-26, 96), c + Vector2(26, 96), c + Vector2(26, 240), c + Vector2(0, 215), c + Vector2(-26, 240)]), Color(0.6, 0.14, 0.13))
	# Roof with the hole the light comes through.
	var m := (x0 + x1) * 0.5 - 60.0
	b.draw_rect(Rect2(x0 - 30, top - 40, m - 90 - x0 + 30, 50), stone.darkened(0.1))
	b.draw_rect(Rect2(m + 90, top - 40, x1 + 30 - m - 90, 50), stone.darkened(0.1))
	b.draw_rect(Rect2(x0 - 40, top - 52, m - 80 - x0 + 40, 14), stone.lightened(0.25))
	b.draw_rect(Rect2(m + 80, top - 52, x1 + 40 - m - 80, 14), stone.lightened(0.25))
	b.draw_polygon(PackedVector2Array([Vector2(m - 90, top), Vector2(m + 90, top), Vector2(m + 210, y), Vector2(m - 70, y)]),
		PackedColorArray([Color(1.0, 0.8, 0.45, 0.4), Color(1.0, 0.8, 0.45, 0.4), Color(1.0, 0.8, 0.45, 0.0), Color(1.0, 0.8, 0.45, 0.0)]))
