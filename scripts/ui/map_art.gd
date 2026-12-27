extends RefCounted
## The painted map of Aurem behind the world map screen: one island, five
## regions, the road that joins them. Painted in a box of SIZE and stretched
## to the screen; the picture is only rebuilt when the act or the size
## changes, so it costs nothing to look at.

const SIZE := Vector2(1000, 640)
## Where the marker of each region stands (index = region, as in
## StageData.THEMES).
const SPOTS := [Vector2(205, 455), Vector2(180, 215), Vector2(545, 480), Vector2(480, 235), Vector2(805, 215)]
## Outline of each region.
const LANDS := [
	[Vector2(75, 390), Vector2(180, 335), Vector2(330, 350), Vector2(372, 430), Vector2(355, 540), Vector2(262, 590), Vector2(140, 566), Vector2(66, 490)],
	[Vector2(96, 150), Vector2(170, 92), Vector2(290, 100), Vector2(335, 180), Vector2(330, 350), Vector2(180, 335), Vector2(75, 390), Vector2(48, 290), Vector2(110, 240)],
	[Vector2(372, 430), Vector2(330, 350), Vector2(520, 362), Vector2(690, 356), Vector2(748, 440), Vector2(716, 540), Vector2(590, 594), Vector2(430, 582), Vector2(355, 540)],
	[Vector2(335, 180), Vector2(290, 100), Vector2(420, 62), Vector2(565, 72), Vector2(650, 150), Vector2(690, 356), Vector2(520, 362), Vector2(330, 350)],
	[Vector2(650, 150), Vector2(735, 74), Vector2(880, 84), Vector2(950, 190), Vector2(925, 320), Vector2(830, 392), Vector2(748, 440), Vector2(690, 356)],
]
const COLORS := [Color(0.42, 0.23, 0.2), Color(0.2, 0.36, 0.42), Color(0.68, 0.48, 0.26), Color(0.2, 0.4, 0.25), Color(0.32, 0.22, 0.5)]

var _brush: MeshBrush
var _key := ""


## `known`: how many regions of this act are uncovered (1..5).
func draw(canvas: Control, r: Rect2, act: int, known: int) -> void:
	var key := "%s %d %d" % [r, act, known]
	if key != _key:
		_key = key
		_brush = MeshBrush.new()
		_paint(_brush, r, act, known)
	_brush.commit(canvas)


## A point of the map on the screen.
static func at(r: Rect2, p: Vector2) -> Vector2:
	return r.position + p * r.size / SIZE


func _paint(b: MeshBrush, r: Rect2, act: int, known: int) -> void:
	var s := r.size / SIZE
	b.draw_set_transform(r.position, 0.0, s)
	b.grad(Rect2(Vector2.ZERO, SIZE), Color(0.06, 0.12, 0.22), Color(0.04, 0.17, 0.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 80:
		var p := Vector2(rng.randf_range(10, 950), rng.randf_range(10, 630))
		b.draw_line(p, p + Vector2(rng.randf_range(12, 40), 0), Color(0.5, 0.75, 0.85, 0.16), 2.0)
	# Shallow water, then the coast, then the land.
	var middle := Vector2(500, 330)
	for ring: Array in [[1.1, Color(0.12, 0.32, 0.4, 0.5)], [1.05, Color(0.2, 0.44, 0.5, 0.6)], [1.018, Color(0.75, 0.66, 0.45)]]:
		for land: Array in LANDS:
			b.draw_colored_polygon(_grown(land, middle, ring[0]), ring[1] if ring[0] < 1.04 else Color(ring[1], 1.0).darkened(0.35))
	for i in LANDS.size():
		var c: Color = COLORS[i]
		if i >= known:
			c = c.lerp(Color(0.2, 0.22, 0.28), 0.75)
		b.draw_colored_polygon(PackedVector2Array(LANDS[i]), c)
		b.draw_colored_polygon(_grown(LANDS[i], SPOTS[i], 0.8), c.lightened(0.05))
	for i in LANDS.size():
		var line := PackedVector2Array(LANDS[i])
		line.append(line[0])
		b.draw_polyline(line, Color(0.05, 0.04, 0.06, 0.35), 3.0)
	_road(b, known)
	for i in LANDS.size():
		if i < known:
			_sights(b, i, rng)
	# What an act does to the land.
	if act == 2:
		b.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.18, 0.2, 0.32, 0.28))
	elif act == 4:
		b.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.26, 0.05, 0.4, 0.3))
		for k in 5:
			var p := Vector2(110 + k * 175, rng.randf_range(80, 560))
			for n in 5:
				var q := p + Vector2(rng.randf_range(8, 26), rng.randf_range(-34, 34))
				q = q.clamp(Vector2(20, 20), SIZE - Vector2(20, 20))
				b.draw_line(p, q, Color(0.75, 0.4, 1.0, 0.7), 4.5 - n * 0.7)
				p = q
	# Clouds over what nobody has seen yet.
	for i in range(known, LANDS.size()):
		for k in 13:
			var p: Vector2 = SPOTS[i] + Vector2(rng.randf_range(-125, 125), rng.randf_range(-92, 92))
			b.glow(p, rng.randf_range(60, 105), rng.randf_range(34, 58), Color(0.62, 0.67, 0.8, 0.42))
	b.draw_set_transform(Vector2.ZERO)


static func _grown(pts: Array, center: Vector2, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(center + (p - center) * k)
	return out


func _road(b: MeshBrush, known: int) -> void:
	for i in SPOTS.size() - 1:
		var from: Vector2 = SPOTS[i]
		var to: Vector2 = SPOTS[i + 1]
		var side := (to - from).orthogonal().normalized() * (26.0 if i % 2 == 0 else -26.0)
		var n := int(from.distance_to(to) / 19.0)
		var gone := i + 1 < known
		for k in range(2, n - 1):
			var u := k / float(n)
			var p := from.lerp(to, u) + side * sin(u * PI)
			b.draw_circle(p, 4.6 if gone else 3.2, Color(1.0, 0.86, 0.5, 0.95) if gone else Color(0.85, 0.88, 1.0, 0.35))


func _sights(b: MeshBrush, region: int, rng: RandomNumberGenerator) -> void:
	var o: Vector2 = SPOTS[region]
	match region:
		0:   # the volcano and the roofs of the village
			var top := o + Vector2(-62, -78)
			b.draw_polygon(PackedVector2Array([top + Vector2(-13, 0), top + Vector2(13, 0), top + Vector2(66, 82), top + Vector2(-60, 82)]),
				PackedColorArray([Color(0.4, 0.22, 0.26), Color(0.4, 0.22, 0.26), Color(0.24, 0.13, 0.17), Color(0.24, 0.13, 0.17)]))
			b.draw_colored_polygon(PackedVector2Array([top + Vector2(-9, 0), top + Vector2(9, 0), top + Vector2(17, 38), top + Vector2(2, 20), top + Vector2(-13, 32)]), Color(1.0, 0.45, 0.18))
			b.glow(top + Vector2(0, -8), 46, 34, Color(1.0, 0.45, 0.2, 0.5))
			for v: Vector2 in [Vector2(56, -22), Vector2(92, 8), Vector2(56, 52), Vector2(-70, 52), Vector2(98, 58)]:
				_house(b, o + v, Color(0.62, 0.3, 0.26))
		1:   # ships and the lighthouse
			for v: Vector2 in [Vector2(-78, 34), Vector2(-108, -36)]:
				var p := o + v
				b.draw_colored_polygon(PackedVector2Array([p + Vector2(-24, 0), p + Vector2(26, 0), p + Vector2(17, 14), p + Vector2(-15, 14)]), Color(0.42, 0.28, 0.2))
				b.draw_line(p, p + Vector2(0, -44), Color(0.3, 0.2, 0.15), 4.0)
				b.draw_colored_polygon(PackedVector2Array([p + Vector2(4, -42), p + Vector2(27, -8), p + Vector2(4, -8)]), Color(0.88, 0.87, 0.8))
			var l := o + Vector2(68, 6)
			b.glow(l + Vector2(0, -66), 60, 40, Color(1.0, 0.92, 0.6, 0.5))
			b.draw_colored_polygon(PackedVector2Array([l + Vector2(-7, -58), l + Vector2(7, -58), l + Vector2(12, 0), l + Vector2(-12, 0)]), Color(0.85, 0.86, 0.86))
			b.draw_rect(Rect2(l.x - 10, l.y - 38, 20, 12), Color(0.72, 0.28, 0.24))
			b.draw_rect(Rect2(l.x - 7, l.y - 72, 14, 14), Color(1.0, 0.9, 0.55))
			b.draw_colored_polygon(PackedVector2Array([l + Vector2(-11, -72), l + Vector2(11, -72), l + Vector2(0, -84)]), Color(0.2, 0.26, 0.32))
			for v: Vector2 in [Vector2(30, 62), Vector2(76, 70), Vector2(-20, 84)]:
				_house(b, o + v, Color(0.3, 0.42, 0.5))
		2:   # the fortress and dunes
			for v: Vector2 in [Vector2(-125, 54), Vector2(110, 62), Vector2(-60, 78)]:
				var p := o + v
				b.draw_colored_polygon(PackedVector2Array([p + Vector2(-46, 0), p + Vector2(-8, -20), p + Vector2(50, 0)]), Color(0.8, 0.6, 0.34))
			var f := o + Vector2(98, 14)
			var stone := Color(0.86, 0.68, 0.42)
			b.grad(Rect2(f.x - 58, f.y - 34, 116, 40), stone, stone.darkened(0.25))
			for k in 6:
				b.draw_rect(Rect2(f.x - 58 + k * 21, f.y - 42, 11, 9), stone)
			for dx: float in [-58.0, 38.0]:
				b.grad(Rect2(f.x + dx, f.y - 66, 22, 72), stone.lightened(0.1), stone.darkened(0.2))
				b.draw_colored_polygon(PackedVector2Array([Vector2(f.x + dx - 4, f.y - 66), Vector2(f.x + dx + 26, f.y - 66), Vector2(f.x + dx + 11, f.y - 86)]), Color(0.72, 0.3, 0.22))
			b.draw_rect(Rect2(f.x - 10, f.y - 20, 20, 26), Color(0.35, 0.2, 0.14))
			var sun := o + Vector2(-104, -34)
			b.glow(sun, 44, 44, Color(1.0, 0.85, 0.4, 0.5))
			b.draw_circle(sun, 13, Color(1.0, 0.88, 0.45))
		3:   # trees, and the temple between them
			var t := o + Vector2(-88, 24)
			b.draw_rect(Rect2(t.x - 22, t.y - 26, 44, 28), Color(0.62, 0.56, 0.44))
			b.draw_rect(Rect2(t.x - 7, t.y - 18, 14, 20), Color(0.2, 0.22, 0.18))
			b.eave(t.x - 36, t.x + 36, t.y - 26, 20, Color(0.45, 0.22, 0.18))
			b.eave(t.x - 24, t.x + 24, t.y - 44, 17, Color(0.5, 0.25, 0.2))
			var spots := []
			for k in 30:
				var p := o + Vector2(rng.randf_range(-112, 160), rng.randf_range(-116, 104))
				if p.distance_to(o) > 44.0 and p.distance_to(t) > 46.0:
					spots.append(p)
			spots.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.y < q.y)
			for p: Vector2 in spots:
				var c := Color(0.1, 0.3, 0.18).lerp(Color(0.36, 0.62, 0.3), rng.randf())
				b.draw_rect(Rect2(p.x - 2, p.y, 4, 8), Color(0.25, 0.17, 0.12))
				b.draw_colored_polygon(PackedVector2Array([p + Vector2(-17, 3), p + Vector2(17, 3), p + Vector2(0, -24)]), c)
				b.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -12), p + Vector2(12, -12), p + Vector2(0, -38)]), c.lightened(0.08))
		_:   # the rift, and what floats around it
			var p := o + Vector2(-92, 112)
			for k in 6:
				var q := p + Vector2(rng.randf_range(26, 40), -rng.randf_range(24, 48))
				b.draw_line(p, q, Color(0.7, 0.35, 1.0, 0.4), 22.0 - k * 2.0)
				b.draw_line(p, q, Color(0.95, 0.8, 1.0), 7.0 - k * 0.6)
				p = q
			for v: Vector2 in [Vector2(-84, -34), Vector2(-30, -84), Vector2(56, -72), Vector2(84, 34), Vector2(24, 92)]:
				var c := o + v
				b.draw_colored_polygon(PackedVector2Array([c + Vector2(-24, 0), c + Vector2(24, 0), c + Vector2(6, 25), c + Vector2(-9, 19)]), Color(0.23, 0.17, 0.36))
				b.draw_rect(Rect2(c.x - 24, c.y - 4, 48, 6), Color(0.66, 0.5, 0.95))


func _house(b: MeshBrush, p: Vector2, roof: Color) -> void:
	b.draw_rect(Rect2(p.x - 10, p.y - 10, 20, 14), roof.darkened(0.5).lerp(Color(0.5, 0.42, 0.35), 0.4))
	b.draw_rect(Rect2(p.x - 3, p.y - 5, 6, 7), Color(1.0, 0.78, 0.4))
	b.draw_colored_polygon(PackedVector2Array([p + Vector2(-15, -9), p + Vector2(15, -9), p + Vector2(0, -23)]), roof)
