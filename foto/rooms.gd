class_name FotoRooms
extends RefCounted
## Insides out of rendered pictures: far walls, blocks between rooms, floors
## and house fronts (atlas art/kit/rooms, made by "kit.py rooms"). Everything repeats along the world, so pieces fit together.

const WALL := 196.0        # 4 m
const BLOCK := 147.0       # 3 m
const FRONT := 294.0       # 6 m
const LIGHTS := {          # style -> [x, height above the floor, radius, color]
	"house": [49.0, 184.0, 120.0, Color(1.0, 0.5, 0.2, 0.34)],
	"fort": [49.0, 185.0, 140.0, Color(1.0, 0.72, 0.36, 0.34)],
	"dojo": [98.0, 135.0, 150.0, Color(1.0, 0.75, 0.42, 0.3)],
	"temple": [98.0, 176.0, 110.0, Color(0.5, 1.0, 0.55, 0.3)],
	"throne": [49.0, 90.0, 90.0, Color(1.0, 0.55, 0.25, 0.36)],
	"hold": [98.0, 220.0, 130.0, Color(1.0, 0.6, 0.3, 0.2)],
}


## The rock between rooms has the light of its region.
const EARTH := {"roofs": Color(0.92, 0.8, 0.76), "masts": Color(0.62, 0.86, 1.02), "towers": Color(1.3, 1.12, 0.92), "pines": Color(0.7, 0.92, 0.66), "ruins": Color(0.72, 0.6, 1.12)}


static func _kit() -> FotoWorld.Kit:
	return FotoWorld.kit("rooms")


static func _tint(warped: bool, v := 1.0) -> Color:
	return Color(0.66 * v, 0.46 * v, 0.95 * v) if warped else Color(v, v, v)


## Repeats picture `n` between a and e. cut: top and low share of its height; y0, y1: where that goes.
static func _row(b: MeshBrush, n: String, period: float, a: float, e: float, cut: Vector2, y0: float, y1: float, top: Color, low: Color, shift := 0.0) -> void:
	var k := _kit()
	var i := floorf((a - shift) / period)
	while i * period + shift < e:
		var x := i * period + shift
		var l := maxf(a, x)
		var r := minf(e, x + period)
		if r > l:
			b.part(k, n, Rect2((l - x) / period, cut.x, (r - l) / period, cut.y - cut.x), Rect2(l, y0, r - l, y1 - y0), top, low)
		i += 1.0


## The far wall of a room (MapGen `rooms`). `warped`: act IV.
static func wall(b: MeshBrush, r: Rect2, style: String, warped: bool) -> void:
	var k := _kit()
	var n := "w_" + style
	var box := k.box(n)
	var y1 := r.end.y
	var shift := fposmod(r.position.x, WALL)
	var c := _tint(warped, 0.86)
	# From the floor up; what is higher shows the upper third again.
	var y := y1 + box.end.y
	var h := minf(y - r.position.y, box.size.y)
	_row(b, n, WALL, r.position.x, r.end.x, Vector2(1.0 - h / box.size.y, 1.0 - box.end.y / box.size.y), y - h, y1, c, c, shift)
	y -= h
	var dark := 0.12
	while y > r.position.y + 1.0:
		# (Every further row lies deeper in the dark.)
		var next := lerpf(dark, 0.8, 0.45)
		h = minf(y - r.position.y, box.size.y * 0.62)
		_row(b, n, WALL, r.position.x, r.end.x, Vector2(0.62 - h / box.size.y, 0.62), y - h, y, c.darkened(next), c.darkened(dark), shift)
		dark = next
		y -= h
	b.smooth = true
	if LIGHTS.has(style):
		var l: Array = LIGHTS[style]
		var x := r.position.x + float(l[0])
		while x < r.end.x:
			var ly := y1 - float(l[1])
			if ly > r.position.y + 20.0:
				b.glow(Vector2(x, ly), minf(l[2], minf(x - r.position.x, r.end.x - x) + 40.0), l[2], l[3])
			x += WALL
	b.grad(Rect2(r.position.x, r.position.y, r.size.x, minf(90.0, r.size.y)), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0))
	b.grad(Rect2(r.position.x, y1 - 50, r.size.x, 50), Color(0, 0, 0, 0), Color(0, 0, 0, 0.42))
	var side := minf(60.0, r.size.x * 0.3)
	for s: Array in [[r.position.x, side], [r.end.x, -side]]:
		var v := Color(0, 0, 0, 0.45)
		var z := Color(0, 0, 0, 0)
		b.draw_polygon(PackedVector2Array([Vector2(s[0], r.position.y), Vector2(s[0] + s[1], r.position.y), Vector2(s[0] + s[1], y1), Vector2(s[0], y1)]), PackedColorArray([v, z, z, v]))
	b.smooth = false


## Wall or ceiling between rooms, the part of it between x0 and x1.
static func solid(b: MeshBrush, r: Rect2, look: String, x0: float, x1: float) -> void:
	var a := maxf(r.position.x, x0)
	var e := minf(r.end.x, x1)
	if e <= a:
		return
	var k := _kit()
	var n: String = {"wood": "k_wood", "stone": "k_stone", "brick": "k_brick"}.get(look, "k_earth")
	var h := k.box(n).size.y
	var c: Color = EARTH.get(FotoWorld.sky(), Color.WHITE) if n in ["k_earth", "k_stone"] else Color(0.8, 0.8, 0.8)
	var i := floorf(r.position.y / h)
	while i * h < r.end.y:
		var t := maxf(r.position.y, i * h)
		var l := minf(r.end.y, (i + 1.0) * h)
		_row(b, n, BLOCK, a, e, Vector2(t / h - i, l / h - i), t, l, c, c.darkened(0.1))
		i += 1.0
	# Lit rims, so the way through reads clearly.
	b.smooth = true
	var lit := Color(1.0, 0.86, 0.7, 0.34)
	if a <= r.position.x:
		b.grad(Rect2(r.position.x, r.position.y, 3, r.size.y), lit, lit)
	if e >= r.end.x:
		b.grad(Rect2(r.end.x - 3, r.position.y, 3, r.size.y), lit, lit)
	b.grad(Rect2(a, r.position.y, e - a, 3), lit, Color(lit, 0.1))
	b.grad(Rect2(a, r.end.y - 16, e - a, 16), Color(0, 0, 0, 0), Color(0, 0, 0, 0.7))
	b.smooth = false


## A floor that is no earth: "boards", "tiles" (a roof), "stone", "brick".
static func floor_slab(b: MeshBrush, a: float, e: float, y: float, h: float, skin: String, warped: bool) -> void:
	var k := _kit()
	var n := "f_" + skin
	var box := k.box(n)
	var c := _tint(warped)
	if h > 200.0 and skin == "tiles":
		var fb := k.box("front")
		var fy := y + 26.0
		var fh := minf(h - 26.0, fb.size.y)
		_row(b, "front", FRONT, a, e, Vector2(0, fh / fb.size.y), fy, fy + fh, _tint(warped, 0.92), _tint(warped, 0.4))
		b.smooth = true
		b.grad(Rect2(a, fy, e - a, 70), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0))
		if h - 26.0 > fh:
			b.draw_rect(Rect2(a, fy + fh, e - a, h - 26.0 - fh), Color(0.03, 0.02, 0.025))
		b.smooth = false
		_row(b, n, BLOCK, a, e, Vector2(0, 1), y + box.position.y, y + box.end.y, c, c)
		return
	var hh := minf(h, box.end.y)
	_row(b, n, BLOCK, a, e, Vector2(0, (hh - box.position.y) / box.size.y), y + box.position.y, y + hh, c, c.darkened(0.25 * hh / box.end.y))
	if h > hh:
		b.smooth = true
		b.draw_rect(Rect2(a, y + hh - 1.0, e - a, h - hh + 1.0), Color(0.03, 0.02, 0.025))
		b.smooth = false
		if h > 200.0:
			_row(b, n, BLOCK, a, e, Vector2(0.55, 1.0), y + hh - 2.0, y + hh + box.size.y * 0.45, c.darkened(0.5), c.darkened(0.95))
