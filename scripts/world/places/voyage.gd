extends "res://scripts/world/places/place.gd"
## The journey: while the ships sail (until wave `until` is won) the backdrop
## rushes past (MapGen.drift), and now and then a splinter of the rift hits
## the deck where a ring of light announces it. Friend and foe get hurt.

const SPEED := 620.0
const EVERY := 4.6
const WARN := 1.3
const R := 86.0

var _v := 0.0
var _hit := Vector2.ZERO
var _at := -1.0
var _wait := 5.0
var _art: Node2D
var _wind: Node2D


func _build() -> void:
	_art = _layer(5, _paint)
	_wind = _layer(-6, _paint_wind)
	MapGen.drift = 0.0


func _exit_tree() -> void:
	MapGen.drift = 0.0


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	var p := _me()
	var sails: bool = MapGen.cleared < int(place.until) and p != null
	_v = move_toward(_v, SPEED if sails else 0.0, 200.0 * delta)
	MapGen.drift += _v * delta
	_wind.queue_redraw()
	var d := get_tree().current_scene.get("director") as Node
	if _at < 0.0:
		_wait -= delta
		if _wait <= 0.0 and p and d and d.in_arena() and p.is_on_floor():
			_at = 0.0
			_wait = EVERY
			_hit = p.global_position + Vector2(p.velocity.x * 0.35, 0.0)
			Sfx.play("warning", 1.2)
		return
	var before := _at
	_at += delta
	_art.queue_redraw()
	if before < WARN and _at >= WARN:
		Sfx.play("explosion", 1.1)
		GameFeel.shake(5.0)
		if p and p.global_position.distance_to(_hit) < R and not p.invulnerable:
			_sting(p, 0.05)
			p.throw_up(Vector2(signf(p.global_position.x - _hit.x) * 260.0, -300.0))
			Sfx.play("hurt")
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD and e.global_position.distance_to(_hit) < R + 20.0:
				MapObject.hurt(e, 0.3, Vector2(signf(e.global_position.x - _hit.x) * 260.0, -280.0))
	elif _at > WARN + 0.5:
		_at = -1.0


## Shreds of cloud and splinters that fly past far behind the ships.
func _paint_wind(b: MeshBrush) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _v < 10.0:
		return
	var c := cam.get_screen_center_position()
	var k := _v / SPEED
	for i in 26:
		var f := 1.2 + 0.9 * fposmod(i * 0.377, 1.0)
		var px := c.x + 1000.0 - fposmod(MapGen.drift * f + i * 331.0, 2000.0)
		var py := c.y - 420.0 + fposmod(i * 197.0, 860.0)
		if i % 4 == 0:
			b.draw_colored_polygon(PackedVector2Array([Vector2(px, py), Vector2(px + 26, py - 14), Vector2(px + 44, py + 6), Vector2(px + 14, py + 20)]), Color(0.32, 0.2, 0.45, 0.8 * k))
		else:
			b.draw_rect(Rect2(px, py, 90.0 * f, 3), Color(0.8, 0.7, 1.0, 0.22 * k))


func _paint(b: MeshBrush) -> void:
	if _at < 0.0:
		return
	if _at < WARN:
		var k := _at / WARN
		b.draw_rect(Rect2(_hit.x - R, _hit.y - 4, R * 2.0, 6), Color(0.85, 0.6, 1.0, 0.3 + 0.6 * k))
		b.draw_arc(_hit, R * (1.6 - 0.6 * k), PI, TAU, 24, Color(0.85, 0.6, 1.0, 0.2 + 0.6 * k), 4.0)
		if k > 0.7:
			var u := (k - 0.7) / 0.3
			var at := _hit + Vector2(620, -700) * (1.0 - u)
			b.draw_line(at, at + Vector2(150, -170), Color(0.8, 0.5, 1.0, 0.5), 22.0)
			b.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, 20), at + Vector2(-10, -26), at + Vector2(32, -30), at + Vector2(24, 10)]), Color(0.95, 0.85, 1.0))
		return
	var a := 1.0 - (_at - WARN) / 0.5
	for i in 9:
		var dir := Vector2.from_angle(-PI * (i + 0.5) / 9.0)
		b.draw_line(_hit + dir * 30.0 * (2.0 - a), _hit + dir * R * (1.7 - a * 0.7), Color(0.92, 0.75, 1.0, a), 7.0)
