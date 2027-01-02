extends "res://scripts/world/objects/map_object.gd"
## A big sun mirror. A hit turns it that way, and it throws a beam of
## sunlight along the ground that burns whoever stands in it.

const REST := 10.0
const LASTS := 1.2
const EVERY := 0.18
const HEIGHT := 64.0        # of the beam above the ground
const THICK := 58.0

var _dir := 1.0
var _turn := 0.0            # -1 .. 1, where the disc faces
var _beam := 0.0            # seconds left
var _next := 0.0


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-34, -112), Vector2(68, 112))


func trigger(dir: float, _heavy: bool) -> void:
	_cool = REST
	_dir = dir
	_beam = LASTS
	_next = 0.12
	Sfx.play("beam", 1.35)


func _tick(delta: float) -> void:
	if _beam <= 0.0 and is_equal_approx(_turn, _dir if _cool > 0.0 else 0.0):
		return
	_turn = move_toward(_turn, _dir if _cool > 1.0 else 0.0, delta * 9.0)
	_beam = maxf(0.0, _beam - delta)
	_next -= delta
	if _beam > 0.0 and _next <= 0.0:
		_next = EVERY
		var x := global_position.x + (0.0 if _dir > 0.0 else -ObjectData.MIRROR_LENGTH)
		var r := Rect2(x, global_position.y - HEIGHT - THICK * 0.5, ObjectData.MIRROR_LENGTH, THICK)
		for e in foes():
			if r.intersects(e.hurtbox_rect()):
				hurt(e, ObjectData.SHARE.mirror, Vector2(_dir * 90.0, -40.0))
	queue_redraw()


func _paint(b: MeshBrush) -> void:
	var gold := Color(0.86, 0.64, 0.28)
	var stone := ground.lightened(0.12)
	var pic := FotoThings.put(b, "mirrorfoot")
	if not pic:
		b.draw_colored_polygon(PackedVector2Array([Vector2(-30, 0), Vector2(-20, -16), Vector2(20, -16), Vector2(30, 0)]), stone.darkened(0.25))
		b.draw_rect(Rect2(-22, -20, 44, 6), stone.lightened(0.1))
		b.draw_line(Vector2(0, -18), Vector2(0, -44), gold.darkened(0.45), 8.0)
	# The disc: narrower the more it is turned to the side.
	var w := lerpf(34.0, 13.0, absf(_turn))
	var c := Vector2(0, -HEIGHT - 6.0)
	if pic:
		FotoThings.put(b, "mirrordisc", c, Color.WHITE, Vector2(w / 34.0, 1.0))
	for ring: Array in [] if pic else [[1.0, gold.darkened(0.3)], [0.86, gold], [0.7, Color(1.0, 0.93, 0.7)]]:
		var k: float = ring[0]
		var pts := PackedVector2Array()
		for i in 20:
			var a := TAU * i / 20.0
			pts.append(c + Vector2(cos(a) * w * k + _turn * 5.0 * (1.0 - k), sin(a) * 40.0 * k))
		b.draw_colored_polygon(pts, ring[1])
	b.draw_line(c + Vector2(-w * 0.35, 12), c + Vector2(w * 0.3, -20), Color(1, 1, 1, 0.8), 4.0)
	for i in 0 if pic else 8:
		var a := TAU * i / 8.0
		var o := c + Vector2(cos(a) * (w + 3.0), sin(a) * 43.0)
		b.draw_line(o, o + Vector2(cos(a) * 7.0, sin(a) * 7.0), gold, 4.0)
	if _beam > 0.0:
		var a := minf(1.0, _beam * 4.0) * minf(1.0, (LASTS - _beam) * 9.0) * (0.55 if Settings.reduce_flashes else 1.0)
		var far := _dir * ObjectData.MIRROR_LENGTH
		# In from the sky, out along the ground.
		b.draw_polygon(PackedVector2Array([Vector2(-_dir * 150 - 60, -900), Vector2(-_dir * 150 + 60, -900), c + Vector2(16, 0), c + Vector2(-16, 0)]),
			PackedColorArray([Color(1, 0.9, 0.5, 0.0), Color(1, 0.9, 0.5, 0.0), Color(1, 0.92, 0.6, 0.4 * a), Color(1, 0.92, 0.6, 0.4 * a)]))
		for band: Array in [[1.0, Color(1.0, 0.72, 0.25, 0.4)], [0.62, Color(1.0, 0.86, 0.45, 0.7)], [0.26, Color(1, 1, 0.92, 0.95)]]:
			var h: float = THICK * 0.5 * float(band[0])
			var col: Color = band[1]
			col.a *= a
			b.draw_polygon(PackedVector2Array([Vector2(0, -HEIGHT - h * 0.7), Vector2(far, -HEIGHT - h), Vector2(far, -HEIGHT + h), Vector2(0, -HEIGHT + h * 0.7)]),
				PackedColorArray([col, Color(col, 0.0), Color(col, 0.0), col]))
		b.glow(c, 80, 80, Color(1, 0.95, 0.7, 0.8 * a))
