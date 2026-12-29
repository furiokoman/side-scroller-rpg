extends "res://scripts/world/places/place.gd"
## A ship that sails through the rift: its decks (`decks`) and floors (ground
## pieces with the same `ship`). The first one waits at the pier, the others
## come alongside when someone boards the ship before them (`ship`: which one).
## Their crew comes with them (enemy_groups.gd).

const COMES := 3.2
const NEAR := 1500.0        # a player this close is on the ship before

var _body: StaticBody2D
var _floors: Array = []
var _k := 0.0                # 0 far away, 1 alongside
var _art: Array[Node2D] = []


func _build() -> void:
	_body = StaticBody2D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	for g: Dictionary in MapGen.current.ground:
		if g.has("ship") and g.x0 >= x0 - 1.0 and g.x1 <= x1 + 1.0:
			_floors.append(g)
			_shape(Rect2(g.x0, g.y, g.x1 - g.x0, g.thick), false)
	for r: Rect2 in place.decks:
		_shape(r, true)
	add_child(_body)
	_art = [_layer(-4, _paint_hull), _layer(-2, _paint_deck)]
	_k = 1.0 if int(place.ship) == 0 else 0.0
	_settle()


func _shape(r: Rect2, one_way: bool) -> void:
	var s := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = r.size
	s.shape = box
	s.position = r.get_center()
	s.one_way_collision = one_way
	_body.add_child(s)


func _settle() -> void:
	for s: CollisionShape2D in _body.get_children():
		s.set_deferred("disabled", _k < 1.0)
	for g: Dictionary in _floors:
		if _k < 1.0:
			g["gone"] = true
		else:
			g.erase("gone")
	_move()


func _move() -> void:
	var k := 1.0 - pow(1.0 - _k, 2.0)
	for a in _art:
		a.position = Vector2(1500.0, -520.0) * (1.0 - k)
		a.visible = _k > 0.0


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _k >= 1.0 or (_k == 0.0 and not _anyone(NEAR)):
		return
	if _k == 0.0 and _awake():
		Sfx.play("warning", 0.5)
	_k = minf(1.0, _k + delta / COMES)
	if _k >= 1.0:
		_settle()
		if _awake():
			Sfx.play("explosion", 0.5)
			GameFeel.shake(6.0)
	else:
		_move()


func _wood() -> Color:
	return [Color(0.27, 0.18, 0.2), Color(0.17, 0.2, 0.27), Color(0.3, 0.23, 0.15)][int(place.style)]


func _paint_hull(b: MeshBrush) -> void:
	var c := _wood()
	var d := c.darkened(0.5)
	var low := y + (float(place.h) if place.hold else 60.0)
	var gold := Color(0.85, 0.62, 0.32)
	# The hull, with a bow that reaches far out and a keel of light
	b.glow(Vector2((x0 + x1) * 0.5, low + 130), (x1 - x0) * 0.55, 130, Color(0.65, 0.4, 1.0, 0.4))
	b.draw_polygon(PackedVector2Array([Vector2(x0 - 50, y - 24), Vector2(x0, y + 4), Vector2(x1, y + 4), Vector2(x1 + 120, y - 60), Vector2(x1 + 40, low + 40), Vector2(x1 - 120, low + 130), Vector2(x0 + 130, low + 130), Vector2(x0 - 10, low + 30)]),
		PackedColorArray([c, c, c, c.lightened(0.1), d, d.darkened(0.3), d.darkened(0.3), d]))
	for k in 5:
		var yy := y + 28 + k * (low + 80 - y) / 5.0
		b.draw_line(Vector2(x0 - 20 + k * 14, yy), Vector2(x1 + 60 - k * 18, yy), d, 3.0)
	b.draw_line(Vector2(x0 - 48, y - 20), Vector2(x0 + 6, y + 8), gold, 7.0)
	b.draw_line(Vector2(x1 - 4, y + 8), Vector2(x1 + 118, y - 58), gold, 7.0)
	if place.hold:
		# The far wall of the hold, ribs and lamps
		b.grad(Rect2(x0 + 60, y + 40, x1 - x0 - 120, 290), c.darkened(0.25), c.darkened(0.55))
		var rx := x0 + 130.0
		var i := 0
		while rx < x1 - 100.0:
			b.grad(Rect2(rx, y + 40, 22, 290), c.lightened(0.05), d)
			if i % 2 == 0:
				b.glow(Vector2(rx + 95, y + 105), 120, 110, Color(1.0, 0.65, 0.3, 0.3))
				b.draw_circle(Vector2(rx + 95, y + 105), 9, Color(1.0, 0.84, 0.5))
				b.draw_line(Vector2(rx + 95, y + 44), Vector2(rx + 95, y + 96), d, 3.0)
			else:
				b.draw_circle(Vector2(rx + 95, y + 175), 27, gold.darkened(0.3))
				b.draw_circle(Vector2(rx + 95, y + 175), 20, Color(0.36, 0.2, 0.55))
			rx += 170.0
			i += 1
	# Masts and sails
	for s: float in [0.24, 0.62]:
		var m := x0 + (x1 - x0) * s
		b.grad(Rect2(m - 10, y - 640, 20, 640), c.lightened(0.15), c)
		var cloth: Color = [Color(0.45, 0.3, 0.55), Color(0.32, 0.42, 0.55), Color(0.6, 0.42, 0.32)][int(place.style)]
		for k in 2:
			var ty := y - 620.0 + k * 210.0
			var hw := 190.0 + k * 45.0
			b.draw_polygon(PackedVector2Array([Vector2(m - hw, ty), Vector2(m + hw, ty), Vector2(m + hw + 46, ty + 90), Vector2(m + hw - 10, ty + 180), Vector2(m, ty + 200), Vector2(m - hw + 30, ty + 176), Vector2(m - hw + 50, ty + 90)]),
				PackedColorArray([cloth.darkened(0.25), cloth.darkened(0.25), cloth, cloth.darkened(0.3), cloth.darkened(0.45), cloth.darkened(0.35), cloth.darkened(0.3)]))
			b.draw_rect(Rect2(m - hw - 14, ty - 7, hw * 2.0 + 28, 10), c.lightened(0.1))


func _paint_deck(b: MeshBrush) -> void:
	var c := _wood().lightened(0.08)
	for g: Dictionary in _floors:
		var h := minf(g.thick, 40.0)
		b.grad(Rect2(g.x0, g.y, g.x1 - g.x0, h), c.lightened(0.2), c)
		b.draw_rect(Rect2(g.x0, g.y, g.x1 - g.x0, 5), Color(0.82, 0.72, 0.58))
		var x: float = g.x0 + 50.0
		while x < g.x1 - 10.0:
			b.draw_rect(Rect2(x, g.y + 5, 3, h - 5), c.darkened(0.45))
			x += 58.0
	for r: Rect2 in place.decks:
		b.grad(Rect2(r.position.x, r.position.y, r.size.x, 15), c.lightened(0.28), c)
		b.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 4), Color(0.82, 0.72, 0.58))
		var tall := y - r.position.y
		if tall > 100.0 and tall < 145.0:
			for lx: float in [r.position.x + 10.0, r.end.x - 22.0]:
				b.grad(Rect2(lx, r.position.y + 14, 12, tall - 14), c, c.darkened(0.4))
	# Railing at both ends, a lantern on the stern
	b.draw_rect(Rect2(x0 + 8, y - 46, 10, 46), c)
	b.draw_line(Vector2(x0 + 13, y - 46), Vector2(x0 + 13, y - 96), c, 5.0)
	b.glow(Vector2(x0 + 13, y - 108), 70, 70, Color(1.0, 0.65, 0.3, 0.45))
	b.draw_circle(Vector2(x0 + 13, y - 108), 12, Color(1.0, 0.84, 0.5))
