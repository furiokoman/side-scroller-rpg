extends "res://scripts/world/places/place.gd"
## Rocks the defenders let roll down a terrace, from `from` in direction
## `dir`, between wave `after` and `until`. Jump over them, or stand on
## something. They sweep enemies along as well.

const EVERY := 3.4
const SPEED := 330.0
const R := 34.0
const DAMAGE := 0.05

var _rocks: Array = []       # {x, a, hit}
var _next := 1.0
var _art: Node2D


func _build() -> void:
	_art = _layer(2, _paint)


func _busy() -> bool:
	var d := get_tree().current_scene.get("director") as Node
	return d != null and d.in_arena()


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	var dir := float(place.dir)
	var on: bool = MapGen.cleared >= int(place.after) and MapGen.cleared < int(place.until) and not _busy()
	var p := _me(100.0)
	if on and p and absf(p.global_position.y - y) < 260.0:
		_next -= delta
		if _next <= 0.0:
			_next = EVERY
			_rocks.append({"x": (place.from as Vector2).x, "a": 0.0, "hit": {}})
			Sfx.play("hit", 0.4)
	if _rocks.is_empty():
		return
	for r: Dictionary in _rocks:
		r.x += dir * SPEED * delta
		r.a += dir * SPEED * delta / R
		var at := Vector2(r.x, y - R)
		if p and not r.hit.has(p) and (p.global_position + Vector2(0, -36)).distance_to(at) < R + 24.0:
			r.hit[p] = true
			if not p.invulnerable:
				_sting(p, DAMAGE)
				p.throw_up(Vector2(dir * 360.0, -380.0))
				GameFeel.shake(4.0)
				Sfx.play("hurt")
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD and not r.hit.has(e) and e.hurtbox_rect().grow(R * 0.7).has_point(at):
				r.hit[e] = true
				MapObject.hurt(e, 0.2, Vector2(dir * 420.0, -260.0))
	_rocks = _rocks.filter(func(r: Dictionary) -> bool: return is_finite(MapGen.ground_at(r.x, y - 40.0)) and absf(r.x - (place.from as Vector2).x) < 1500.0)
	_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	for r: Dictionary in _rocks:
		var at := Vector2(r.x, y - R)
		var c := ground.lightened(0.3)
		var pts := PackedVector2Array()
		for i in 9:
			var a: float = r.a + TAU * i / 9.0
			pts.append(at + Vector2(cos(a), sin(a)) * R * (0.92 + 0.1 * sin(i * 2.3)))
		b.draw_colored_polygon(pts, c)
		for i in 3:
			var a: float = r.a + i * 2.1
			b.draw_line(at, at + Vector2(cos(a), sin(a)) * R * 0.8, c.darkened(0.35), 3.0)
		b.draw_arc(at, R * 0.95, -2.4, -0.6, 8, c.lightened(0.3), 4.0)
