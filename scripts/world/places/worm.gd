extends "res://scripts/world/places/place.gd"
## Something big digs under the floor of a cave. The sand trembles where it
## will come up; whoever stands there is thrown into the air, friend or foe.

const CYCLE := 7.5
const WARN := 1.3
const OUT := 1.1
const DAMAGE := 0.05

var _at := 0.0
var _round := -1
var _k := -1.0               # -1 away, 0..1 warning, 1..2 out
var _hit := {}
var _art: Node2D


func _build() -> void:
	_art = _layer(3, _paint)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	MapClock.tick(delta)
	var d := get_tree().current_scene.get("director") as Node
	var p := _me()
	if d == null or not d.in_arena() or p == null or absf(p.global_position.y - y) > 700.0:
		if _k >= 0.0:
			_k = -1.0
			_art.queue_redraw()
		return
	var now := MapClock.now()
	var round_n := int(now / CYCLE)
	var t := fmod(now, CYCLE) - (CYCLE - WARN - OUT)
	if t < 0.0:
		if _k >= 0.0:
			_k = -1.0
			_art.queue_redraw()
		return
	if round_n != _round:
		_round = round_n
		_hit.clear()
		# The same place for everyone in co-op.
		_at = lerpf(x0 + 130.0, x1 - 130.0, fposmod(sin(round_n * 12.9898 + x0) * 43758.5, 1.0))
		Sfx.play("warning", 0.5)
	_t += delta
	if t < WARN:
		_k = t / WARN
	else:
		if _k < 1.0:
			Sfx.play("explosion", 0.7)
			GameFeel.shake(8.0)
		_k = 1.0 + (t - WARN) / OUT
		var box := Rect2(_at - 70.0, y - 240.0, 140.0, 246.0)
		if _k < 1.6:
			if not _hit.has(p) and box.has_point(p.global_position + Vector2(0, -20)):
				_hit[p] = true
				if not p.invulnerable:
					_sting(p, DAMAGE)
					p.throw_up(Vector2(signf(p.global_position.x - _at) * 200.0, -900.0))
					Sfx.play("hurt")
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD and not _hit.has(e) and box.intersects(e.hurtbox_rect()):
					_hit[e] = true
					MapObject.hurt(e, 0.25, Vector2(signf(e.global_position.x - _at) * 260.0, -620.0))
	_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	if _k < 0.0:
		return
	var sand := Color(0.92, 0.76, 0.45)
	if _k < 1.0:
		for i in 12:
			var px := _at + (i - 5.5) * 13.0
			var h := (14.0 + 16.0 * _k) * absf(sin(_t * 21.0 + i * 1.7))
			b.draw_circle(Vector2(px, y - h), 4.0 + 4.0 * _k, Color(sand, 0.9))
		b.draw_colored_polygon(PackedVector2Array([Vector2(_at - 90, y + 1), Vector2(_at - 30, y - 24 * _k), Vector2(_at + 30, y - 24 * _k), Vector2(_at + 90, y + 1)]), sand.darkened(0.1))
		return
	var up := sin(clampf(_k - 1.0, 0.0, 1.0) * PI)
	var h := 260.0 * up
	var skin := Color(0.58, 0.32, 0.27)
	var n := 8
	for i in n:
		var k := float(i) / n
		var at := Vector2(_at + sin(k * 2.4 + _t * 2.0) * 20.0, y - h * k)
		b.draw_circle(at, 48.0 - 10.0 * k, skin.darkened(0.35 - 0.3 * k))
		b.draw_arc(at, 44.0 - 10.0 * k, PI * 0.1, PI * 0.9, 10, skin.lightened(0.15), 5.0)
	var head := Vector2(_at + sin(2.4 + _t * 2.0) * 20.0, y - h)
	b.draw_circle(head, 40, skin)
	b.draw_circle(head + Vector2(0, -12), 29, Color(0.2, 0.05, 0.07))
	for i in 9:
		var a := TAU * i / 9.0
		var o := head + Vector2(cos(a) * 30.0, -12 + sin(a) * 29.0)
		b.draw_colored_polygon(PackedVector2Array([o + Vector2(sin(a), -cos(a)) * 7.0, o - Vector2(sin(a), -cos(a)) * 7.0, head + Vector2(cos(a) * 12.0, -12 + sin(a) * 12.0)]), Color(0.95, 0.9, 0.78))
	b.draw_colored_polygon(PackedVector2Array([Vector2(_at - 100, y + 2), Vector2(_at - 44, y - 34), Vector2(_at + 44, y - 34), Vector2(_at + 100, y + 2)]), sand)
