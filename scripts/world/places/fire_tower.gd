extends "res://scripts/world/places/place.gd"
## Ascheheim: the bell tower burns. One climbs it from the inside while the
## fire rises from below, and when one leaps out at the top the bell breaks
## loose and crashes down behind. The fire hurts but never kills and never
## takes the stairs away, so nobody can get stuck.

const SPEED := 74.0          # of the rising fire, px per second
const BURN := 0.025          # share of life per half second
const WAIT := 5.0            # burns at the top this long, then sinks

var _h := 0.0
var _fire := 0.0
var _state := 0              # 0 embers, 1 rising, 2 full, 3 sinking
var _hold := 0.0
var _tick := 0.0
var _bell := -1.0            # seconds since it fell, -1 = hangs
var _flames: Node2D
var _bell_art: Node2D


func _build() -> void:
	_h = place.h
	_layer(-2, _paint_inside)
	_bell_art = _layer(-1, _paint_bell)
	_layer(2, _paint_walls)
	_flames = _layer(4, _paint_fire)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	var p := _me()
	match _state:
		0:
			if p and p.global_position.y < y - 90.0 and p.global_position.y > y - _h * 0.6:
				_state = 1
				Sfx.play("warning", 0.8)
				GameFeel.shake(5.0)
				var main := get_tree().current_scene
				if main and main.get("hud") and _bell < 0.0:
					main.hud.banner("DER GLOCKENTURM BRENNT", "Nach oben, bevor das Feuer dich einholt!", 2.4)
		1:
			_fire = minf(_fire + SPEED * delta, _h - 60.0)
			if _fire >= _h - 61.0:
				_state = 2
				_hold = WAIT
		2:
			_hold -= delta
			if _hold <= 0.0 and p == null:
				_state = 3
		3:
			_fire = maxf(0.0, _fire - 260.0 * delta)
			if _fire <= 0.0:
				_state = 0
	if _bell >= 0.0:
		var before := _bell
		_bell += delta
		if before < 0.75 and _bell >= 0.75:
			Sfx.play("explosion", 0.7)
			Sfx.play("bell", 0.6)
			GameFeel.shake(12.0)
		if _bell < 1.2:
			_bell_art.queue_redraw()
	elif _state in [1, 2]:
		# Out over the wall at the top: that was the last beam's cue.
		var q := _me(200.0)
		if q and q.global_position.x > x1 - 34.0:
			_bell = 0.0
			_state = 1 if _state == 1 else 2
			Sfx.play("bell", 0.8)
			GameFeel.shake(6.0)
	_tick += delta
	if _tick >= 0.5:
		_tick = 0.0
		if p and _fire > 30.0 and p.global_position.y > y - _fire + 24.0 and p.global_position.x < x1 - 30.0:
			_sting(p, BURN)
			GameFeel.hit_spark(p.global_position + Vector2(0, -40), 0.0, Color(1.0, 0.5, 0.15), 1.0)
			Sfx.play("hurt", 1.3)
	_flames.queue_redraw()


func _paint_inside(b: MeshBrush) -> void:
	var top := y - _h - 90.0
	b.grad(Rect2(x0, top, x1 - x0, _h + 90.0), Color(0.12, 0.06, 0.07), Color(0.3, 0.12, 0.07))
	var beam := Color(0.09, 0.05, 0.05)
	for i in 4:
		b.draw_rect(Rect2(x0 + 60.0 + i * 170.0, top, 12, _h + 90.0), beam)
	var yy := y - 124.0
	while yy > top + 40.0:
		b.draw_rect(Rect2(x0, yy + 34.0, x1 - x0, 9), beam)
		b.draw_line(Vector2(x0 + 66, yy + 38), Vector2(x0 + 236, yy - 86), beam, 7.0)
		b.draw_line(Vector2(x1 - 66, yy + 38), Vector2(x1 - 236, yy - 86), beam, 7.0)
		yy -= 124.0
	# Windows with the red sky behind them.
	for i in 5:
		var at := Vector2(x0 + (170.0 if i % 2 == 0 else 420.0), y - 150.0 - i * 124.0)
		b.glow(at + Vector2(28, 20), 90, 70, Color(1.0, 0.4, 0.15, 0.4))
		b.grad(Rect2(at, Vector2(56, 46)), Color(0.75, 0.25, 0.22), Color(1.0, 0.5, 0.25))
		b.draw_rect(Rect2(at + Vector2(26, 0), Vector2(4, 46)), beam)
	# The belfry: open to both sides, under a temple roof.
	var belfry := y - _h
	for x: float in [x0 + 14.0, x0 + 210.0, x1 - 220.0, x1 - 26.0]:
		b.draw_rect(Rect2(x, belfry - 236.0, 14, 236.0 if x > x0 + 100.0 else 160.0), Color(0.24, 0.12, 0.1))
	b.draw_rect(Rect2(x0 - 10, belfry - 240, x1 - x0 + 20, 14), Color(0.3, 0.15, 0.12))
	b.eave(x0 - 90, x1 + 90, belfry - 238, 120, Color(0.11, 0.08, 0.13))
	b.eave(x0 + 90, x1 - 90, belfry - 338, 90, Color(0.14, 0.1, 0.16))
	b.draw_rect(Rect2((x0 + x1) * 0.5 - 5, belfry - 470, 10, 60), Color(0.5, 0.36, 0.2))


func _paint_walls(b: MeshBrush) -> void:
	for r: Rect2 in [Rect2(x0, y - _h - 90.0, 40, _h - 60.0), Rect2(x1 - 40, y - _h, 40, _h)]:
		b.grad(r, Color(0.4, 0.27, 0.24), Color(0.24, 0.15, 0.15))
		var yy := r.position.y + 10.0
		while yy < r.end.y:
			b.draw_rect(Rect2(r.position.x, yy, 40, 3), Color(0.12, 0.07, 0.07))
			yy += 31.0
		b.draw_rect(Rect2(r.position.x, r.position.y, 5, r.size.y), Color(0.5, 0.33, 0.28))
		b.draw_rect(Rect2(r.end.x - 5, r.position.y, 5, r.size.y), Color(0.13, 0.08, 0.08))
	# Door frame and the ledge on the far wall.
	b.draw_rect(Rect2(x0 - 8, y - 158, 58, 12), Color(0.5, 0.2, 0.15))
	b.draw_rect(Rect2(x1 - 46, y - _h - 3, 54, 8), Color(0.5, 0.33, 0.28))


func _paint_bell(b: MeshBrush) -> void:
	var at := Vector2(x0 + 300.0, y - _h - 205.0)
	var turn := 0.0
	if _bell >= 0.0:
		var k := minf(_bell / 0.75, 1.0)
		at.y = lerpf(at.y, y - 84.0, k * k)
		turn = k * 0.5
	else:
		b.draw_line(at + Vector2(0, -24), at, Color(0.1, 0.06, 0.06), 8.0)
	var g := Color(0.75, 0.5, 0.22)
	b.draw_set_transform(at, turn, Vector2(1.5, 1.5))
	var shape := [[0, 13], [10, 21], [30, 27], [58, 30], [74, 37], [84, 42]]
	for i in shape.size() - 1:
		var p: Array = shape[i]
		var q: Array = shape[i + 1]
		b.draw_polygon(PackedVector2Array([Vector2(-p[1], p[0]), Vector2(p[1], p[0]), Vector2(q[1], q[0]), Vector2(-q[1], q[0])]),
			PackedColorArray([g.lightened(0.2), g.darkened(0.42), g.darkened(0.45), g.lightened(0.1)]))
	b.draw_line(Vector2(-29, 54), Vector2(29, 54), g.darkened(0.5), 2.5)
	b.draw_set_transform(Vector2.ZERO)


func _paint_fire(b: MeshBrush) -> void:
	var calm := 0.6 if Settings.reduce_flashes else 1.0
	var a := x0 + 40.0
	var w := x1 - x0 - 80.0
	if _fire <= 0.0:
		# Embers on the floor: a warning.
		for i in 9:
			_flame(b, Vector2(a + 30 + i * w / 9.0, y), 10, 22 + 12 * sin(_t * 7.0 + i * 2.0), Color(1.0, 0.45, 0.12, 0.8 * calm), 4 * sin(_t * 5.0 + i))
		return
	var top := y - _fire
	b.grad(Rect2(a, top, w, minf(_fire, 240.0)), Color(1.0, 0.42, 0.1, 0.32 * calm), Color(0.9, 0.22, 0.05, 0.62))
	if _fire > 240.0:
		b.draw_rect(Rect2(a, top + 240.0, w, _fire - 240.0), Color(0.9, 0.22, 0.05, 0.62))
	b.glow(Vector2(a + w * 0.5, top), w * 0.7, 190, Color(1.0, 0.5, 0.15, 0.4 * calm))
	for row in 3:
		var n := 13
		for i in n:
			var ph := i * 1.7 + row * 2.3
			var h := (74.0 - row * 16.0) * (0.75 + 0.35 * sin(_t * (6.0 + row) + ph))
			var c: Color = [Color(0.95, 0.28, 0.06, 0.85), Color(1.0, 0.55, 0.12, 0.85), Color(1.0, 0.88, 0.45, 0.8)][row]
			_flame(b, Vector2(a + (i + 0.5) * w / n, top + 14.0 + row * 6.0), 28.0 - row * 7.0, h, c, 9.0 * sin(_t * 4.0 + ph))
	for i in 16:
		var k := fposmod(_t * (0.5 + 0.05 * i) + i * 0.37, 1.0)
		b.draw_rect(Rect2(a + fposmod(i * 83.0 + sin(_t * 2.0 + i) * 20.0, w), top - k * 330.0, 4, 4), Color(1.0, 0.7, 0.3, 1.0 - k))
