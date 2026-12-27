extends "res://scripts/world/places/place.gd"
## A ship of the sinking fleet. After its wave (`after`) it goes down by the
## bow until the deck is awash; the way on stays open.
##   style "cog", "raft": the deck and its platforms belong to this node
##         "galley", "wreck": the floors come from the map, only the picture
##         and the water inside are here

const SINK := 96.0           # how deep it settles
const TIME := 14.0

var _down := 0.0             # 0 afloat, 1 sunk
var _body: AnimatableBody2D
var _piece := {}
var _hull: Node2D
var _sea: Node2D
var _was := false


func _build() -> void:
	var own: bool = place.style in ["cog", "raft"]
	_hull = _layer(-1 if own else -4, _paint_hull)
	_sea = _layer(3, _paint_sea)
	if not own:
		return
	for g: Dictionary in MapGen.current.ground:
		if g.has("own") and is_equal_approx(g.x0, x0):
			_piece = g
	_body = AnimatableBody2D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.sync_to_physics = true
	_shape(Rect2(x0, y, x1 - x0, 60.0), false)
	for r: Rect2 in place.decks:
		_shape(r, true)
	add_child(_body)


func _shape(r: Rect2, one_way: bool) -> void:
	var s := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = r.size
	s.shape = box
	s.position = r.get_center()
	s.one_way_collision = one_way
	_body.add_child(s)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	if MapGen.cleared >= int(place.after):
		if not _was:
			_was = true
			if _t > 0.5:
				Sfx.play("explosion", 0.5)
				GameFeel.shake(8.0)
		_down = minf(1.0, _down + delta / TIME)
	var dip := _dip()
	if _body:
		_body.position.y = dip
		_piece.y = y + dip
		_hull.position.y = dip
	var p := _me()
	if p and _down > 0.35 and p.is_on_floor():
		var wet := y + 66.0 - 10.0 if _body else y + float(place.h) - 110.0 * _down
		if p.global_position.y > wet:
			p.env_slow_t = 0.2
	_sea.queue_redraw()


func _dip() -> float:
	var k := _down * _down * (3.0 - 2.0 * _down)
	return SINK * k


func _wood() -> Color:
	return Color(0.27, 0.2, 0.17) if not StoryData.is_warped(GameState.stage) else Color(0.2, 0.1, 0.28)


func _paint_hull(b: MeshBrush) -> void:
	var c := _wood()
	var d := c.darkened(0.45)
	var w := x1 - x0
	var m := (x0 + x1) * 0.5
	match String(place.style):
		"raft":
			var x := x0
			var i := 0
			while x < x1 - 1.0:
				var pw := minf(46.0 + (i * 17) % 20, x1 - x)
				b.grad(Rect2(x, y, pw - 3, 26 + (i * 7) % 9), c.lightened(0.14 + 0.05 * (i % 3)), c)
				x += pw
				i += 1
			for k in 6:
				var bx := x0 + w * (k + 0.5) / 6.0
				b.draw_circle(Vector2(bx, y + 44), 27, d.lightened(0.1))
				b.draw_circle(Vector2(bx, y + 44), 20, c)
			b.draw_rect(Rect2(x0, y, w, 4), Color(0.72, 0.64, 0.5))
			for r: Rect2 in place.decks:
				for lx: float in [r.position.x + 12.0, r.end.x - 22.0]:
					b.grad(Rect2(lx, r.position.y, 10, y - r.position.y), c, d)
		"cog":
			b.draw_polygon(PackedVector2Array([Vector2(x0 - 50, y + 4), Vector2(x1 + 80, y + 4), Vector2(x1 - 10, y + 210), Vector2(x0 + 40, y + 210)]), PackedColorArray([c, c, d, d]))
			for k in 6:
				b.draw_line(Vector2(x0 - 40 + k * 13, y + 26 + k * 29), Vector2(x1 + 66 - k * 13, y + 26 + k * 29), d, 3.0)
			b.draw_rect(Rect2(x0 - 46, y + 12, w + 118, 9), Color(0.72, 0.5, 0.25))
			for k in int(w / 110.0):
				b.draw_circle(Vector2(x0 + 60 + k * 110, y + 62), 13, d.darkened(0.4))
				b.draw_circle(Vector2(x0 + 60 + k * 110, y + 62), 9, Color(1.0, 0.76, 0.4) if k % 3 else Color(0.1, 0.16, 0.2))
			b.grad(Rect2(x0, y, w, 14), c.lightened(0.25), c)
			b.draw_rect(Rect2(x0, y, w, 4), Color(0.76, 0.68, 0.54))
			# Mast with a torn sail, castles under the side decks
			b.grad(Rect2(m + 86, y - 560, 20, 560), c.lightened(0.1), c)
			var sail := Color(0.62, 0.66, 0.66)
			b.draw_polygon(PackedVector2Array([Vector2(m - 130, y - 530), Vector2(m + 320, y - 530), Vector2(m + 300, y - 300), Vector2(m + 180, y - 330), Vector2(m + 90, y - 262), Vector2(m - 20, y - 330), Vector2(m - 110, y - 296)]),
				PackedColorArray([sail.darkened(0.3), sail.darkened(0.3), sail.darkened(0.45), sail.darkened(0.4), sail.darkened(0.5), sail.darkened(0.4), sail.darkened(0.45)]))
			b.draw_rect(Rect2(m - 146, y - 540, 484, 11), c.lightened(0.05))
			for i in 2:
				var r: Rect2 = place.decks[i]
				b.grad(Rect2(r.position.x + 8, r.end.y, r.size.x - 16, y - r.end.y), c.lightened(0.05), d)
				for k in 3:
					var wx := r.position.x + 40 + k * 84
					b.glow(Vector2(wx + 17, y - 60), 50, 50, Color(1.0, 0.65, 0.3, 0.3))
					b.draw_rect(Rect2(wx, y - 78, 34, 36), Color(1.0, 0.76, 0.42))
					b.draw_rect(Rect2(wx + 15, y - 78, 4, 36), d)
		_:
			# Hull of a galley or a wreck, below the floors of the map.
			var low := y + float(place.h)
			b.draw_polygon(PackedVector2Array([Vector2(x0 - 60, y + 8), Vector2(x1 + 90, y + 8), Vector2(x1 + 4, low + 130), Vector2(x0 + 20, low + 130)]), PackedColorArray([c, c, d, d]) )
			for k in 7:
				b.draw_line(Vector2(x0 - 44 + k * 10, y + 30 + k * (low + 90 - y) / 7.0), Vector2(x1 + 74 - k * 11, y + 30 + k * (low + 90 - y) / 7.0), d, 3.0)
			if place.style == "wreck":
				b.draw_line(Vector2(m - 60, y - 40), Vector2(m - 330, y - 520), c.lightened(0.1), 22.0)
				b.draw_line(Vector2(m - 330, y - 520), Vector2(m - 420, y - 430), c, 10.0)
				b.draw_colored_polygon(PackedVector2Array([Vector2(m - 230, y - 340), Vector2(m - 340, y - 505), Vector2(m - 470, y - 250), Vector2(m - 400, y - 300), Vector2(m - 330, y - 210)]), Color(0.42, 0.46, 0.46))
	for r: Rect2 in place.decks:
		b.grad(Rect2(r.position.x - 6, r.position.y, r.size.x + 12, 14), c.lightened(0.22), c)
		b.draw_rect(Rect2(r.position.x - 6, r.position.y, r.size.x + 12, 4), Color(0.76, 0.68, 0.54))


## The sea in front of the hull, and the water that comes in.
func _paint_sea(b: MeshBrush) -> void:
	var top := y + 74.0
	var t := MapClock.now()
	if _body:
		var x := x0 - 90.0
		while x < x1 + 100.0:
			var a := top + sin(t * 1.6 + x * 0.02) * 5.0
			var e := top + sin(t * 1.6 + (x + 40.0) * 0.02) * 5.0
			b.draw_polygon(PackedVector2Array([Vector2(x, a), Vector2(x + 40, e), Vector2(x + 40, top + 190), Vector2(x, top + 190)]),
				PackedColorArray([Color(0.13, 0.35, 0.43, 0.75), Color(0.13, 0.35, 0.43, 0.75), Color(0.04, 0.12, 0.18, 0.95), Color(0.04, 0.12, 0.18, 0.95)]))
			b.draw_line(Vector2(x, a), Vector2(x + 40, e), Color(0.75, 0.93, 0.98, 0.8), 3.0)
			x += 40.0
	elif place.style == "galley" and _down > 0.0:
		var low := y + float(place.h)
		var rise := 130.0 * _down
		b.grad(Rect2(x0 + 60, low - rise, x1 - x0 - 120, rise), Color(0.2, 0.5, 0.6, 0.45), Color(0.08, 0.25, 0.35, 0.7))
		var x := x0 + 60.0
		while x < x1 - 90.0:
			b.draw_line(Vector2(x, low - rise + sin(t * 3.0 + x * 0.04) * 3.0), Vector2(x + 30, low - rise + sin(t * 3.0 + (x + 30) * 0.04) * 3.0), Color(0.8, 0.95, 1.0, 0.7), 3.0)
			x += 30.0
