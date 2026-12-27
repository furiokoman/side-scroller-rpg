extends "res://scripts/world/places/place.gd"
## The great lift. The platform stands still, the shaft runs past it: fast
## while a wave is fought on it, slower the closer it is to a stop. Now and
## then a beam sticks out of the wall and sweeps the platform at head height
## or at the feet; an arrow of dust shows where it will come.

const FAST := 520.0
const EVERY := 6.5
const WARN := 1.1
const DAMAGE := 0.05
const SWEEP := 0.75

var _v := 0.0
var _way := 0.0
var _deck: Rect2
var _wall: Node2D
var _front: Node2D
var _beam := -1.0            # seconds of the running sweep
var _side := 1.0
var _low := true
var _next := 4.0
var _hit := {}


func _build() -> void:
	_deck = place.deck
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var s := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = _deck.size
	s.shape = r
	s.position = _deck.get_center()
	body.add_child(s)
	add_child(body)
	# Railings: nobody falls off.
	for x: float in [_deck.position.x - 20.0, _deck.end.x + 20.0]:
		var w := StaticBody2D.new()
		w.collision_layer = 1
		w.collision_mask = 0
		var ws := CollisionShape2D.new()
		var wr := RectangleShape2D.new()
		wr.size = Vector2(40, 1300)
		ws.shape = wr
		ws.position = Vector2(x, y - 610.0)
		w.add_child(ws)
		add_child(w)
	_wall = _layer(-3, _paint_shaft)
	_layer(-1, _paint_deck)
	_front = _layer(4, _paint_beam)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	var p := _me()
	var d := get_tree().current_scene.get("director") as Node
	var riding: bool = p != null and d != null and d.in_arena()
	_v = move_toward(_v, FAST if riding else 0.0, 260.0 * delta)
	_way += _v * delta
	_t += delta
	if _v > 0.0:
		_wall.queue_redraw()
	if not riding:
		if _beam >= 0.0:
			_beam = -1.0
			_front.queue_redraw()
		_next = 4.0
		return
	if _beam < 0.0:
		_next -= delta
		if _next <= 0.0:
			_next = EVERY
			_beam = 0.0
			_hit.clear()
			_low = randf() < 0.6
			_side = 1.0 if randf() < 0.5 else -1.0
			Sfx.play("warning", 0.9)
		return
	_beam += delta
	_front.queue_redraw()
	if _beam > WARN + SWEEP:
		_beam = -1.0
		return
	if _beam < WARN:
		return
	var at := _beam_y()
	if absf(p.global_position.x - _beam_mid()) < 330.0 and not _hit.has(p) and absf(p.global_position.y - 40.0 - at) < 46.0:
		_hit[p] = true
		if not p.invulnerable:
			_sting(p, DAMAGE)
			p.throw_up(Vector2(-_side * 380.0, -300.0))
			GameFeel.shake(5.0)
			Sfx.play("hurt")
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD and not _hit.has(e) and absf(e.global_position.x - _beam_mid()) < 330.0 and absf(e.hurtbox_rect().get_center().y - at) < 60.0:
			_hit[e] = true
			MapObject.hurt(e, 0.25, Vector2(-_side * 420.0, -260.0))


## The beam rushes up from below: it passes the platform's height.
func _beam_y() -> float:
	return lerpf(y + 260.0, y - 760.0, (_beam - WARN) / SWEEP)


func _beam_mid() -> float:
	return (_deck.end.x + 160.0 if _side > 0.0 else _deck.position.x - 160.0) - _side * 330.0


func _paint_shaft(b: MeshBrush) -> void:
	var top := y - 1300.0
	b.grad(Rect2(x0, top, x1 - x0, 2100), Color(0.1, 0.15, 0.19), Color(0.05, 0.09, 0.13))
	var row := 150.0
	var o := fposmod(-_way, row * 2.0)
	var yy := top - row * 2.0 + o
	var i := 0
	while yy < y + 800.0:
		b.draw_rect(Rect2(x0, yy, x1 - x0, 5), Color(0.03, 0.05, 0.07, 0.9))
		var bx := x0 + (60.0 if i % 2 == 0 else 160.0)
		while bx < x1:
			b.draw_rect(Rect2(bx, yy, 4, row), Color(0.03, 0.05, 0.07, 0.6))
			bx += 200.0
		if i % 2 == 0:
			for lx: float in [x0 + 230.0, x1 - 230.0]:
				b.glow(Vector2(lx, yy + 60), 150, 150, Color(0.4, 0.8, 0.85, 0.3))
				b.draw_circle(Vector2(lx, yy + 60), 13, Color(0.7, 1.0, 0.95))
		else:
			# Water that runs down the wall
			b.grad(Rect2(x0 + 520, yy, 46, row * 2.0), Color(0.4, 0.75, 0.85, 0.05), Color(0.4, 0.75, 0.85, 0.3))
		yy += row
		i += 1
	for rx: float in [_deck.position.x + 40.0, _deck.end.x - 52.0]:
		b.draw_rect(Rect2(rx, top, 12, 1300), Color(0.36, 0.3, 0.24))
		var ry := top + fposmod(_way * 0.4, 40.0)
		while ry < y:
			b.draw_line(Vector2(rx, ry), Vector2(rx + 12, ry + 14), Color(0.2, 0.16, 0.13), 3.0)
			ry += 40.0


func _paint_deck(b: MeshBrush) -> void:
	var c := Color(0.36, 0.28, 0.22)
	b.grad(Rect2(_deck.position.x - 30, y, _deck.size.x + 60, 44), c, c.darkened(0.45))
	b.draw_rect(Rect2(_deck.position.x - 30, y, _deck.size.x + 60, 5), Color(0.75, 0.68, 0.55))
	var x := _deck.position.x - 10.0
	while x < _deck.end.x + 20.0:
		b.draw_rect(Rect2(x, y + 5, 3, 24), c.darkened(0.5))
		x += 52.0
	for s: float in [-1.0, 1.0]:
		var rx := _deck.get_center().x + s * (_deck.size.x * 0.5 + 14.0)
		b.draw_rect(Rect2(rx - 5, y - 110, 10, 110), Color(0.4, 0.42, 0.45))
		b.draw_rect(Rect2(rx - 5 - (30.0 if s > 0.0 else 0.0), y - 112, 40, 8), Color(0.55, 0.58, 0.6))
	b.draw_line(Vector2(_deck.position.x, y + 44), Vector2(_deck.get_center().x, y + 130), Color(0.3, 0.32, 0.35), 12.0)
	b.draw_line(Vector2(_deck.end.x, y + 44), Vector2(_deck.get_center().x, y + 130), Color(0.3, 0.32, 0.35), 12.0)


func _paint_beam(b: MeshBrush) -> void:
	if _beam < 0.0:
		return
	var m := _beam_mid()
	if _beam < WARN:
		var a := 0.3 + 0.4 * absf(sin(_beam * 12.0))
		b.grad(Rect2(m - 330, y - 420, 660, 420), Color(1.0, 0.6, 0.3, 0.0), Color(1.0, 0.6, 0.3, 0.2 * a + 0.05))
		b.draw_rect(Rect2(m - 330, y - 4, 660, 5), Color(1.0, 0.7, 0.35, a))
		return
	var at := _beam_y()
	var c := Color(0.34, 0.25, 0.2)
	b.grad(Rect2(m - 330, at - 17, 660, 34), c.lightened(0.2), c.darkened(0.3))
	b.draw_rect(Rect2(m - 330, at - 17, 660, 5), c.lightened(0.4))
	b.grad(Rect2(m - 330, at + 17, 660, 120), Color(0.8, 0.85, 0.9, 0.16), Color(0.8, 0.85, 0.9, 0.0))
