extends RefCounted
## Insides of buildings, caves and ships: the far wall of a room, floors that
## are no earth, and walls and ceilings between rooms (MapGen `rooms`, `blocks`
## and the `skin` of a ground piece). Everything goes into a MeshBrush.

const LAMP := Color(1.0, 0.72, 0.36)
## Far wall per style: [top, low, frame].
const WALLS := {
	"house": [Color(0.3, 0.21, 0.19), Color(0.19, 0.13, 0.14), Color(0.11, 0.07, 0.075)],
	"hold": [Color(0.2, 0.155, 0.13), Color(0.12, 0.09, 0.085), Color(0.07, 0.05, 0.05)],
	"fort": [Color(0.44, 0.31, 0.2), Color(0.27, 0.18, 0.13), Color(0.17, 0.1, 0.08)],
	"temple": [Color(0.2, 0.25, 0.21), Color(0.11, 0.14, 0.13), Color(0.06, 0.08, 0.07)],
	"cave": [Color(0.15, 0.13, 0.15), Color(0.08, 0.07, 0.09), Color(0.05, 0.04, 0.06)],
	"dojo": [Color(0.55, 0.47, 0.36), Color(0.36, 0.28, 0.21), Color(0.14, 0.08, 0.06)],
	"shaft": [Color(0.17, 0.2, 0.23), Color(0.1, 0.12, 0.14), Color(0.05, 0.06, 0.08)],
	"throne": [Color(0.24, 0.16, 0.24), Color(0.12, 0.08, 0.14), Color(0.07, 0.04, 0.08)],
	"mirror": [Color(0.24, 0.29, 0.38), Color(0.13, 0.16, 0.24), Color(0.07, 0.08, 0.13)],
	"void": [Color(0.1, 0.05, 0.18), Color(0.05, 0.02, 0.1), Color(0.03, 0.01, 0.06)],
}


static func _rng(r: Rect2) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.position.x * 13.0 + r.position.y * 7.0 + r.size.x)
	return rng


## The far wall. `warped`: act IV.
static func wall(b: MeshBrush, r: Rect2, style: String, warped := false) -> void:
	if FotoRooms.wall(b, r, style, warped):
		return
	var c: Array = WALLS.get(style, WALLS.cave).duplicate()
	if warped:
		for i in 3:
			c[i] = (c[i] as Color).darkened(0.2).lerp(Color(0.24, 0.08, 0.36), 0.45)
	var top: Color = c[0]
	var low: Color = c[1]
	var frame: Color = c[2]
	var rng := _rng(r)
	var x0 := r.position.x
	var y0 := r.position.y
	var y1 := r.end.y
	b.grad(r, top, low)
	match style:
		"house", "dojo":
			var bay := r.size.x / maxf(2.0, roundf(r.size.x / 190.0))
			var i := 0
			var x := x0
			while x < r.end.x - 20.0:
				var mid := x + bay * 0.5
				if style == "dojo":
					# Paper screens, light behind them.
					b.grad(Rect2(x + 14, y1 - 250, bay - 22, 230), Color(1.0, 0.9, 0.68, 0.75), Color(0.95, 0.75, 0.5, 0.55))
					for k in 4:
						b.draw_rect(Rect2(x + 14 + (bay - 22) * k / 3.0 - 1.5, y1 - 250, 3, 230), frame)
						b.draw_rect(Rect2(x + 14, y1 - 250 + 76 * k, bay - 22, 3), frame)
				elif i % 3 == 1:
					b.glow(Vector2(mid, y1 - 190), 120, 110, Color(1.0, 0.5, 0.2, 0.3))
					b.grad(Rect2(mid - 34, y1 - 235, 68, 88), LAMP, LAMP.darkened(0.25))
					b.draw_rect(Rect2(mid - 2, y1 - 235, 4, 88), frame)
					b.draw_rect(Rect2(mid - 34, y1 - 194, 68, 4), frame)
				elif i % 3 == 2:
					# A shelf with jugs
					b.draw_rect(Rect2(mid - 60, y1 - 150, 120, 8), frame.lightened(0.12))
					for k in 4:
						b.draw_circle(Vector2(mid - 44 + k * 29, y1 - 162), 11, top.lerp(Color(0.6, 0.35, 0.22), 0.5).darkened(0.12 * k))
				else:
					b.draw_line(Vector2(x + 14, y1 - 4), Vector2(x + bay, y1 - 120), frame, 9.0)
				x += bay
				i += 1
			x = x0
			while x < r.end.x + 5.0:
				b.draw_rect(Rect2(x - 7, y0, 14, r.size.y), frame)
				x += bay
			b.draw_rect(Rect2(x0, y1 - 276, r.size.x, 14), frame)
			b.draw_rect(Rect2(x0, y1 - 16, r.size.x, 16), frame.lightened(0.05))
		"hold":
			var py := y0 + 12.0
			while py < y1:
				b.draw_rect(Rect2(x0, py, r.size.x, 3), frame)
				py += 34.0
			var x := x0 + 40.0
			while x < r.end.x - 20.0:
				b.draw_polygon(PackedVector2Array([Vector2(x, y0), Vector2(x + 26, y0), Vector2(x + 34, y1), Vector2(x - 8, y1)]), PackedColorArray([frame.lightened(0.12), frame.lightened(0.12), frame.lightened(0.04), frame.lightened(0.04)]))
				var px := x + 95.0
				if px < r.end.x - 40.0:
					b.draw_circle(Vector2(px, y1 - 190), 22, frame)
					b.draw_circle(Vector2(px, y1 - 190), 16, Color(0.2, 0.42, 0.5))
				x += 190.0
		"fort", "shaft":
			var row := 0
			var by := y0 + 14.0
			while by < y1:
				b.draw_rect(Rect2(x0, by, r.size.x, 2), Color(frame, 0.55))
				var bx := x0 + (30.0 if row % 2 == 0 else 74.0)
				while bx < r.end.x:
					b.draw_rect(Rect2(bx, by, 2, minf(38.0, y1 - by)), Color(frame, 0.45))
					if rng.randf() < 0.1:
						b.draw_rect(Rect2(bx + 2, by + 2, minf(86.0, r.end.x - bx - 2.0), minf(36.0, y1 - by - 2.0)), Color(top.lightened(0.12), 0.35))
					bx += 88.0
				by += 38.0
				row += 1
			var x := x0 + 130.0
			var i := 0
			while x < r.end.x - 100.0:
				if style == "fort":
					if i % 2 == 0:
						var light := Color(1.0, 0.85, 0.55)
						b.glow(Vector2(x, y1 - 230), 130, 150, Color(1.0, 0.8, 0.4, 0.28))
						b.draw_circle(Vector2(x, y1 - 262), 34, frame)
						b.draw_rect(Rect2(x - 34, y1 - 262, 68, 90), frame)
						b.draw_circle(Vector2(x, y1 - 262), 25, light)
						b.grad(Rect2(x - 25, y1 - 262, 50, 84), light, light.darkened(0.2))
						b.draw_rect(Rect2(x - 3, y1 - 288, 6, 112), frame)
					else:
						var red := Color(0.6, 0.17, 0.14) if not warped else Color(0.35, 0.1, 0.5)
						b.draw_polygon(PackedVector2Array([Vector2(x - 30, y1 - 320), Vector2(x + 30, y1 - 320), Vector2(x + 30, y1 - 170), Vector2(x, y1 - 140), Vector2(x - 30, y1 - 170)]), PackedColorArray([red.darkened(0.3), red.darkened(0.3), red, red, red]))
						b.draw_circle(Vector2(x, y1 - 240), 17, Color(0.95, 0.75, 0.35))
				else:
					b.draw_rect(Rect2(x - 16, y0, 8, r.size.y), Color(frame, 0.9))
					b.draw_rect(Rect2(x + 10, y0, 5, r.size.y), Color(frame.lightened(0.15), 0.9))
				x += 240.0
				i += 1
		"temple", "throne":
			var x := x0 + 60.0
			var i := 0
			while x < r.end.x - 40.0:
				var col := top.lightened(0.1)
				b.grad(Rect2(x, y0, 54, r.size.y), col.darkened(0.15), col.darkened(0.4))
				for k in 3:
					b.draw_rect(Rect2(x + 11 + k * 14, y0, 4, r.size.y), Color(frame, 0.6))
				b.draw_rect(Rect2(x - 10, y1 - 26, 74, 26), col.darkened(0.25))
				b.draw_rect(Rect2(x - 10, y0, 74, 22), col.darkened(0.1))
				var mid := x + 160.0
				if mid < r.end.x - 60.0:
					if style == "throne":
						var cloth := Color(0.42, 0.1, 0.2) if i % 2 == 0 else Color(0.18, 0.12, 0.36)
						b.draw_polygon(PackedVector2Array([Vector2(mid - 42, y0 + 20), Vector2(mid + 42, y0 + 20), Vector2(mid + 42, y1 - 190), Vector2(mid, y1 - 150), Vector2(mid - 42, y1 - 190)]), PackedColorArray([cloth.darkened(0.35), cloth.darkened(0.35), cloth, cloth, cloth]))
						b.draw_circle(Vector2(mid, y1 - 260), 20, Color(0.9, 0.7, 0.4))
						b.draw_circle(Vector2(mid, y1 - 260), 13, cloth.darkened(0.3))
					elif i % 2 == 0:
						b.glow(Vector2(mid, y1 - 170), 130, 120, Color(0.55, 1.0, 0.6, 0.22))
						b.draw_arc(Vector2(mid, y1 - 190), 46, 0, TAU, 24, Color(0.6, 0.85, 0.55, 0.7), 6.0)
						b.draw_circle(Vector2(mid, y1 - 190), 11, Color(0.75, 1.0, 0.7))
				x += 260.0
				i += 1
		"mirror":
			var x := x0 + 40.0
			while x < r.end.x - 60.0:
				b.draw_rect(Rect2(x - 6, y1 - 330, 132, 300), frame.lightened(0.1))
				b.grad(Rect2(x, y1 - 324, 120, 288), Color(0.55, 0.66, 0.82, 0.8), Color(0.25, 0.32, 0.46, 0.8))
				b.draw_colored_polygon(PackedVector2Array([Vector2(x + 18, y1 - 324), Vector2(x + 48, y1 - 324), Vector2(x + 14, y1 - 90), Vector2(x, y1 - 90), Vector2(x, y1 - 200)]), Color(1, 1, 1, 0.16))
				x += 180.0
		"void":
			for i in int(r.get_area() / 9000.0):
				var at := Vector2(rng.randf_range(x0, r.end.x), rng.randf_range(y0, y1))
				b.draw_circle(at, rng.randf_range(1.0, 3.2), Color(0.85, 0.7, 1.0, rng.randf_range(0.2, 0.8)))
			for i in 4:
				b.glow(Vector2(rng.randf_range(x0 + 90, r.end.x - 90), rng.randf_range(y0 + 60, y1 - 60)), 220, 120, Color(0.5, 0.2, 0.85, 0.2))
		_:   # cave
			for i in int(r.get_area() / 16000.0):
				var rx := rng.randf_range(30, 100)
				var ry := rng.randf_range(18, 60)
				if r.size.x < 220.0 or r.size.y < 140.0:
					break
				b.rock(Vector2(rng.randf_range(x0 + rx, r.end.x - rx), rng.randf_range(y0 + ry, y1 - ry)), rx, ry, top.lightened(rng.randf_range(0.0, 0.08)).lerp(low, rng.randf()), rng)
			var x := x0 + 30.0
			while x < r.end.x - 40.0:
				var h := rng.randf_range(24, 110)
				b.draw_colored_polygon(PackedVector2Array([Vector2(x, y0), Vector2(x + 44, y0), Vector2(x + 20, y0 + h)]), frame)
				x += rng.randf_range(60, 190)
	# Hanging lamps and the shadow under the ceiling.
	if style in ["house", "hold", "dojo", "shaft", "temple", "throne"]:
		var x := x0 + 170.0
		var warm := LAMP if style != "temple" else Color(0.7, 1.0, 0.6)
		while x < r.end.x - 80.0:
			b.draw_rect(Rect2(x - 1.5, y0, 3, 60), frame)
			b.glow(Vector2(x, y0 + 74), 170, 150, Color(warm, 0.26))
			b.draw_circle(Vector2(x, y0 + 74), 12, warm)
			b.draw_rect(Rect2(x - 9, y0 + 60, 18, 5), frame)
			x += 430.0
	b.grad(Rect2(x0, y0, r.size.x, 70), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
	b.grad(Rect2(x0, y1 - 60, r.size.x, 60), Color(0, 0, 0, 0), Color(0, 0, 0, 0.3))


## Wall or ceiling between rooms, the part of it between x0 and x1.
static func solid(b: MeshBrush, r: Rect2, look: String, ground: Color, x0: float, x1: float) -> void:
	var a := maxf(r.position.x, x0)
	var e := minf(r.end.x, x1)
	if e <= a:
		return
	if FotoRooms.solid(b, r, look, a, e):
		return
	var c := ground.darkened(0.3)
	match look:
		"wood":
			c = Color(0.17, 0.115, 0.1)
		"stone":
			c = Color(0.25, 0.24, 0.27)
		"brick":
			c = Color(0.36, 0.24, 0.16)
	b.grad(Rect2(a, r.position.y, e - a, r.size.y), c.lightened(0.04), c.darkened(0.25))
	var row := 0
	var y := r.position.y + 6.0
	var rng := _rng(Rect2(a, r.position.y, e - a, 1))
	match look:
		"wood":
			while y < r.end.y - 6.0:
				b.draw_rect(Rect2(a, y, e - a, 3), c.darkened(0.5))
				y += 26.0
		"stone", "brick":
			while y < r.end.y - 6.0:
				b.draw_rect(Rect2(a, y, e - a, 3), c.darkened(0.4))
				var x := ceilf(a / 70.0) * 70.0 + (35.0 if row % 2 == 0 else 0.0)
				while x < e - 3.0:
					b.draw_rect(Rect2(x, y, 3, minf(34.0, r.end.y - y)), c.darkened(0.4))
					x += 70.0
				y += 34.0
				row += 1
		_:
			if e - a > 60.0:
				for i in int((e - a) * r.size.y / 14000.0):
					var rx := minf(rng.randf_range(14, 48), (e - a) * 0.4)
					var ry := minf(rng.randf_range(9, 24), r.size.y * 0.3)
					b.rock(Vector2(rng.randf_range(a + rx, e - rx), rng.randf_range(r.position.y + ry, r.end.y - ry)), rx, ry, c.lightened(rng.randf_range(0.03, 0.12)), rng)
	# Lit rims, so the way through reads clearly.
	if r.position.x >= x0:
		b.draw_rect(Rect2(r.position.x, r.position.y, 4, r.size.y), c.lightened(0.16))
	if r.end.x <= x1:
		b.draw_rect(Rect2(r.end.x - 4, r.position.y, 4, r.size.y), c.lightened(0.1))
	b.draw_rect(Rect2(a, r.end.y - 5, e - a, 5), c.darkened(0.55))
	b.draw_rect(Rect2(a, r.position.y, e - a, 4), c.lightened(0.2))


## A floor that is no earth: "boards", "tiles" (a roof), "stone".
static func floor_slab(b: MeshBrush, a: float, e: float, y: float, h: float, skin: String, warped: bool) -> void:
	if FotoRooms.floor_slab(b, a, e, y, h, skin, warped):
		return
	var c: Color = {"boards": Color(0.35, 0.25, 0.18), "tiles": Color(0.23, 0.155, 0.22), "stone": Color(0.36, 0.35, 0.4), "brick": Color(0.55, 0.39, 0.25)}.get(skin, Color(0.3, 0.25, 0.22))
	if warped:
		c = c.darkened(0.3).lerp(Color(0.25, 0.08, 0.38), 0.4)
	if h > 200.0 and skin == "tiles":
		_front(b, a, e, y + 50.0, h - 50.0, c, warped)
		b.grad(Rect2(a, y, e - a, 50), c, c.darkened(0.5))
	elif h > 200.0:
		b.grad(Rect2(a, y, e - a, 190), c, c.darkened(0.85))
		b.draw_rect(Rect2(a, y + 190, e - a, h - 190), c.darkened(0.85))
	else:
		b.grad(Rect2(a, y, e - a, h), c, c.darkened(0.5))
	match skin:
		"boards":
			var x := ceilf(a / 64.0) * 64.0
			while x < e - 3.0:
				b.draw_rect(Rect2(x, y + 4, 3, minf(20.0, h)), c.darkened(0.45))
				x += 64.0
			b.draw_rect(Rect2(a, y + 22, e - a, 5), c.darkened(0.5))
			x = ceilf(a / 190.0) * 190.0
			while x < e - 20.0:
				b.draw_rect(Rect2(x, y + 27, 20, maxf(h - 27.0, 0.0)), c.darkened(0.35))
				x += 190.0
		"tiles":
			var x := ceilf(a / 26.0) * 26.0
			while x < e - 12.0:
				b.draw_line(Vector2(x + 6, y + 4), Vector2(x + 6, y + 40), c.lightened(0.12), 7.0)
				b.draw_circle(Vector2(x + 6, y + 40), 6, c.lightened(0.22))
				x += 26.0
			b.draw_rect(Rect2(a, y + 48, e - a, 6), c.darkened(0.6))
		_:
			var x := ceilf(a / 92.0) * 92.0
			while x < e - 3.0:
				b.draw_rect(Rect2(x, y, 3, minf(34.0, h)), c.darkened(0.4))
				x += 92.0
			b.draw_rect(Rect2(a, y + 34, e - a, 4), c.darkened(0.45))
	b.draw_rect(Rect2(a, y, e - a, 5), c.lightened(0.35))
	b.draw_rect(Rect2(a, y + h - 5, e - a, 5), c.darkened(0.65))


## The front of a house below its roof: beams, plaster and lit windows.
static func _front(b: MeshBrush, a: float, e: float, y: float, h: float, _c: Color, warped: bool) -> void:
	var plaster := Color(0.3, 0.21, 0.2) if not warped else Color(0.2, 0.1, 0.27)
	var beam := Color(0.12, 0.075, 0.08)
	b.grad(Rect2(a, y, e - a, 390), plaster, plaster.darkened(0.45))
	b.draw_rect(Rect2(a, y + 390, e - a, h - 390), Color(0.05, 0.035, 0.05))
	var x := ceilf(a / 110.0) * 110.0
	while x < e - 12.0:
		b.draw_rect(Rect2(x, y, 11, 390), beam)
		if x + 110.0 < e:
			for k in 2:
				var wy := y + 50.0 + 170.0 * k
				if (int(x / 110.0) + k * 2) % 3 != 0:
					b.glow(Vector2(x + 60, wy + 32), 74, 70, Color(1.0, 0.5, 0.2, 0.3))
					b.grad(Rect2(x + 32, wy, 58, 66), LAMP, LAMP.darkened(0.3))
					b.draw_rect(Rect2(x + 59, wy, 4, 66), beam)
					b.draw_rect(Rect2(x + 32, wy + 30, 58, 4), beam)
				else:
					b.draw_line(Vector2(x + 12, wy + 96), Vector2(x + 110, wy - 10), beam, 7.0)
		x += 110.0
	for k in 3:
		b.draw_rect(Rect2(a, y + 2 + 160 * k, e - a, 10), beam)
