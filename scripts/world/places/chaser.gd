extends "res://scripts/world/places/place.gd"
## The mask that hunts whoever runs through this stretch, until one
## is through or the group at its end (number `until`) is beaten. It is a bit slower than a runner. When it catches one
## it bites and shoves him on; it never kills.

const SPEED := 262.0
const BITE := 0.07
const PAUSE := 2.2           # at the start, and after a bite

var _x := 0.0
var _y := 0.0
var _on := false
var _over := false
var _wait := PAUSE
var _dir := 1.0
var _art: Node2D
var _jaw := 0.0


func _build() -> void:
	_dir = float(place.dir)
	_x = x0 if _dir > 0.0 else x1
	_y = y - 110.0
	_art = _layer(6, _paint)
	_art.visible = false


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var p := _me(60.0) if not _over and not MapGen.won.has(int(place.until) - 1) else null
	if p == null:
		# Out at the far end: it gives up on this stretch.
		if _on:
			var who := get_tree().get_first_node_in_group("player") as Node2D
			_over = who != null and (who.global_position.x > x1 if _dir > 0.0 else who.global_position.x < x0)
		_art.visible = false
		_on = false
		return
	_t += delta
	if not _on:
		_on = true
		_wait = PAUSE
		_x = p.global_position.x - _dir * 620.0
		_y = p.global_position.y - 90.0
		if int(place.after) == 0 or randf() < 0.4:
			Sfx.play("warning", 0.6)
	_wait -= delta
	var gap: float = (p.global_position.x - _x) * _dir
	if _wait <= 0.0:
		# Far behind it hurries, so it never gets lost.
		_x += _dir * SPEED * (1.5 if gap > 640.0 else 1.0) * delta
	_y = lerpf(_y, p.global_position.y - 90.0 + sin(_t * 3.0) * 22.0, 1.0 - exp(-2.5 * delta))
	_jaw = lerpf(_jaw, clampf(1.0 - gap / 420.0, 0.0, 1.0), 1.0 - exp(-6.0 * delta))
	if _wait <= 0.0 and gap < 70.0 and absf(p.global_position.y - 60.0 - _y) < 190.0:
		_wait = PAUSE
		_x -= _dir * 260.0
		if not p.invulnerable:
			_sting(p, BITE)
			p.throw_up(Vector2(_dir * 520.0, -420.0))
			p.env_push = _dir * 260.0
			p.env_push_t = 0.4
			GameFeel.shake(7.0)
			Sfx.play("hurt")
	_art.position = Vector2(_x, _y)
	_art.visible = true
	_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	var red := Color(1.0, 0.25, 0.2)
	b.glow(Vector2.ZERO, 260, 240, Color(0.75, 0.08, 0.1, 0.35))
	# Smoke behind it
	for i in 9:
		var k := fmod(_t * 0.6 + i / 9.0, 1.0)
		b.draw_circle(Vector2(-_dir * (60.0 + 260.0 * k), sin(i * 2.3 + _t) * 70.0), 60.0 * (1.0 - k) + 14.0, Color(0.05, 0.02, 0.05, 0.55 * (1.0 - k)))
	var o := 26.0 * _jaw
	var bone := Color(0.93, 0.89, 0.82)
	var f := _dir
	b.draw_polygon(PackedVector2Array([Vector2(-58 * f, -84 - o), Vector2(30 * f, -98 - o), Vector2(76 * f, -48 - o), Vector2(66 * f, 14 - o), Vector2(-46 * f, 18 - o)]),
		PackedColorArray([bone.darkened(0.25), bone, bone, bone.darkened(0.1), bone.darkened(0.3)]))
	b.draw_polygon(PackedVector2Array([Vector2(-44 * f, 26 + o), Vector2(62 * f, 22 + o), Vector2(40 * f, 78 + o), Vector2(-20 * f, 84 + o)]),
		PackedColorArray([bone.darkened(0.3), bone.darkened(0.12), bone.darkened(0.25), bone.darkened(0.4)]))
	for i in 5:
		var tx := (-30.0 + 22.0 * i) * f
		b.draw_colored_polygon(PackedVector2Array([Vector2(tx - 9, 14 - o), Vector2(tx + 9, 14 - o), Vector2(tx, 36 - o)]), bone)
		b.draw_colored_polygon(PackedVector2Array([Vector2(tx - 9, 28 + o), Vector2(tx + 9, 28 + o), Vector2(tx, 6 + o)]), bone.darkened(0.1))
	for e: Vector2 in [Vector2(36, -44), Vector2(-8, -42)]:
		var at := Vector2(e.x * f, e.y - o)
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(-19 * f, -10), at + Vector2(19 * f, 2), at + Vector2(4 * f, 15), at + Vector2(-15 * f, 8)]), Color(0.06, 0.02, 0.04))
		b.glow(at, 34, 30, Color(red, 0.7))
		b.draw_circle(at, 5, Color(1.0, 0.75, 0.5))
	for s: float in [-1.0, 1.0]:
		b.draw_line(Vector2(6 * f, -92 - o), Vector2((-20 + 18 * s) * f, 8 - o), Color(red.darkened(0.2), 0.85), 6.0)
