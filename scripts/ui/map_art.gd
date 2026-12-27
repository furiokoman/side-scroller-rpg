extends RefCounted
## The painted map of Aurem behind the world map screen. The island itself is
## a picture (tools/map/make_world_map.py paints it); on top lie the road one
## has come, the light of the act, clouds over what nobody has seen yet, and a
## little life: smoke, the beam of the lighthouse, glints on the sea.
## All positions are in a box of SIZE.

const PICTURE := preload("res://assets/map/aurem.webp")
const CLOUD := preload("res://assets/map/cloud.webp")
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
## Light of each act: noon, dusk, gold, the void, night.
const LIGHT := [Color.WHITE, Color(0.86, 0.8, 0.9), Color(1.0, 0.92, 0.78), Color(0.8, 0.62, 0.95), Color(0.46, 0.56, 0.84)]
## Windows that shine once it gets dark: region, place.
const WINDOWS := [[0, Vector2(268, 424)], [0, Vector2(302, 432)], [0, Vector2(286, 458)], [0, Vector2(248, 556)],
	[1, Vector2(210, 128)], [1, Vector2(226, 150)], [1, Vector2(244, 306)], [2, Vector2(640, 470)], [2, Vector2(588, 548)], [3, Vector2(585, 142)]]
const VOLCANO := Vector2(133, 400)
const LAMP := Vector2(253, 178)
const RIFT := [Vector2(748, 112), Vector2(752, 172), Vector2(728, 220), Vector2(738, 268), Vector2(718, 308), Vector2(740, 354), Vector2(762, 400)]
const GLINTS := [Vector2(40, 300), Vector2(150, 50), Vector2(560, 36), Vector2(690, 60), Vector2(960, 260), Vector2(800, 460), Vector2(745, 590),
	Vector2(400, 612), Vector2(210, 612), Vector2(36, 440), Vector2(420, 40), Vector2(560, 616), Vector2(966, 420), Vector2(30, 130)]

var _brush: MeshBrush
var _puffs := []            # clouds over the unknown: [place, width, phase, light]
var _key := ""


## `known`: how many regions of this act are uncovered (1..5), `act`: 1..5. `t`: seconds,
## for everything that moves; 0 = the map keeps still.
func draw(canvas: Control, r: Rect2, act: int, known: int, t := 0.0) -> void:
	# The picture is larger than most screens show it.
	if canvas.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var key := "%s %d %d" % [r, act, known]
	if key != _key:
		_key = key
		_brush = MeshBrush.new()
		_puffs = _cover(known)
		_paint(_brush, r, act, known)
	var light: Color = LIGHT[act - 1]
	canvas.draw_texture_rect(PICTURE, r, false, light)
	_brush.commit(canvas)
	var b := MeshBrush.new()
	_life(b, r, act, known, t)
	b.commit(canvas)
	_smoke(canvas, r, light, t)
	for puff: Array in _puffs:
		var sway := Vector2(sin(t * 0.22 + puff[2]) * 9.0, cos(t * 0.17 + puff[2] * 1.7) * 4.0)
		_cloud(canvas, r, puff[0] + sway, puff[1], Color(light.lerp(Color.WHITE, 0.25) * puff[3], 0.96))
	# Two small ones pass by, high above the island.
	for i in 2:
		var p := Vector2(fposmod(260.0 + i * 520.0 + t * (7.0 + i * 3.0), 900.0) + 50.0, 72.0 + i * 500.0)
		var a := smoothstep(50.0, 160.0, p.x) * smoothstep(950.0, 840.0, p.x)
		_cloud(canvas, r, p + Vector2(16, 22), 104.0, Color(0.0, 0.04, 0.1, 0.22 * a))
		_cloud(canvas, r, p, 104.0, Color(light, 0.75 * a))


## A point of the map on the screen.
static func at(r: Rect2, p: Vector2) -> Vector2:
	return r.position + p * r.size / SIZE


func _cloud(canvas: Control, r: Rect2, p: Vector2, width: float, c: Color) -> void:
	var size := Vector2(width, width * 0.625) * r.size / SIZE
	canvas.draw_texture_rect(CLOUD, Rect2(at(r, p) - size * 0.5, size), false, c)


## Clouds in rows over every region nobody has reached, near ones last.
func _cover(known: int) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(known, LANDS.size()):
		var land := PackedVector2Array(LANDS[i])
		for y in range(60, 620, 34):
			for x in range(40, 980, 62):
				var p := Vector2(x + (31 if (y / 34) % 2 == 0 else 0), y) + Vector2(rng.randf_range(-22, 22), rng.randf_range(-17, 17))
				if Geometry2D.is_point_in_polygon(p, land):
					out.append([p, rng.randf_range(150, 260), rng.randf() * TAU, rng.randf_range(0.88, 1.0)])
	out.sort_custom(func(a: Array, c: Array) -> bool: return a[0].y < c[0].y)
	return out


## What does not move.
func _paint(b: MeshBrush, r: Rect2, act: int, known: int) -> void:
	b.draw_set_transform(r.position, 0.0, r.size / SIZE)
	# Haze below the clouds, so that no gap between them shows the land.
	for puff: Array in _puffs:
		for i in 3:
			b.glow(puff[0], 88 - i * 14, 62 - i * 10, Color(Color(0.62, 0.68, 0.82) * LIGHT[act - 1], 0.95))
	_road(b, known)
	if act == 2 or act >= 4:
		for w: Array in WINDOWS:
			if w[0] < known:
				b.glow(w[1], 24, 18, Color(1.0, 0.75, 0.35, 0.55))
	# The void tears the land open.
	if act == 4:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for k in 5:
			var p := Vector2(110 + k * 175, rng.randf_range(100, 540))
			for n in 6:
				var q := (p + Vector2(rng.randf_range(8, 24), rng.randf_range(-34, 34))).clamp(Vector2(24, 24), SIZE - Vector2(24, 24))
				b.draw_line(p, q, Color(0.6, 0.25, 1.0, 0.35), 13.0 - n * 2.0)
				b.draw_line(p, q, Color(0.95, 0.8, 1.0, 0.95), 4.2 - n * 0.6)
				p = q
	b.draw_set_transform(Vector2.ZERO)


## Beads along the road: gold as far as one has come, pale beyond.
func _road(b: MeshBrush, known: int) -> void:
	for i in SPOTS.size() - 1:
		var from: Vector2 = SPOTS[i]
		var to: Vector2 = SPOTS[i + 1]
		var side := (to - from).orthogonal().normalized() * (26.0 if i % 2 == 0 else -26.0)
		var n := int(from.distance_to(to) / 17.0)
		if i + 1 >= known:
			continue
		for k in range(2, n - 1):
			var u := k / float(n)
			var p := from.lerp(to, u) + side * sin(u * PI)
			b.draw_circle(p + Vector2(1, 2), 5.6, Color(0.1, 0.05, 0.02, 0.55))
			b.draw_circle(p, 4.8, Color(0.62, 0.36, 0.1))
			b.draw_circle(p + Vector2(-0.4, -0.6), 3.6, Color(1.0, 0.86, 0.46))


## Glowing lava, the lighthouse, the rift, the sea.
func _life(b: MeshBrush, r: Rect2, act: int, known: int, t: float) -> void:
	b.draw_set_transform(r.position, 0.0, r.size / SIZE)
	b.glow(VOLCANO, 60, 44, Color(1.0, 0.45, 0.15, 0.42 + 0.14 * sin(t * 1.7)))
	if known > 1:
		var dark := 0.34 if act == 2 or act >= 4 else 0.2
		b.glow(LAMP, 34, 28, Color(1.0, 0.92, 0.6, 0.6))
		for turn in 2:
			var a := t * 0.5 + turn * PI + 2.6
			var far := LAMP + Vector2(cos(a) * 130.0, sin(a) * 52.0)
			var wide := Vector2(-sin(a) * 22.0, cos(a) * 16.0)
			b.draw_polygon(PackedVector2Array([LAMP, far + wide, far - wide]),
				PackedColorArray([Color(1.0, 0.95, 0.7, dark * 2.0), Color(1.0, 0.95, 0.7, 0.0), Color(1.0, 0.95, 0.7, 0.0)]))
	if known > 4:
		for i in RIFT.size():
			b.glow(RIFT[i], 46, 40, Color(0.75, 0.4, 1.0, 0.24 + 0.12 * sin(t * 1.3 + i * 1.1)))
			# Splinters rise out of the rift.
			var up := fposmod(t * 0.16 + i * 0.37, 1.0)
			var p: Vector2 = RIFT[i] + Vector2(sin(i * 5.0 + t * 0.6) * 9.0, -up * 62.0)
			b.draw_colored_polygon(PackedVector2Array([p + Vector2(-2.4, 0), p + Vector2(0, -5), p + Vector2(2.4, 0), p + Vector2(0, 5)]), Color(1.0, 0.85, 1.0, sin(up * PI) * 0.9))
	for i in GLINTS.size():
		var a := maxf(0.0, sin(t * 0.9 + i * 2.1)) * 0.5
		var p: Vector2 = GLINTS[i] + Vector2(sin(t * 0.3 + i) * 4.0, 0)
		b.draw_line(p + Vector2(-9, 0), p + Vector2(9, 0), Color(0.85, 1.0, 1.0, a), 1.8)
		b.draw_line(p + Vector2(-2, 5), p + Vector2(13, 5), Color(0.85, 1.0, 1.0, a * 0.7), 1.6)
	b.draw_set_transform(Vector2.ZERO)


func _smoke(canvas: Control, r: Rect2, light: Color, t: float) -> void:
	for i in 6:
		var up := fposmod(t * 0.055 + i / 6.0, 1.0)
		var p := VOLCANO + Vector2(up * up * 64.0 + sin(i * 2.0 + t * 0.4) * 4.0, -6.0 - up * 82.0)
		var c := Color(1.0, 0.62, 0.42).lerp(Color(0.74, 0.7, 0.72), minf(1.0, up * 2.5)) * light
		_cloud(canvas, r, p, 34.0 + up * 62.0, Color(c, 0.95 * smoothstep(0.0, 0.1, up) * sqrt(1.0 - up)))
