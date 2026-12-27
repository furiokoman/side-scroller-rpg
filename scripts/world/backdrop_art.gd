class_name BackdropArt
## The painted backdrops of the five regions (and the prologue's daylight).
## parallax_background.gd moves them, this file only draws.
##
## Everything is drawn in a virtual picture 720 high whose ground line is at
## GROUND, and PERIOD wide: a layer repeats after that. Each layer is one mesh
## (MeshBrush), drawn once per stage and then only moved.

const GROUND := 590.0
const PERIOD := 2600.0
const DEEP := 1500.0      # layers reach far below the ground line, for pits

## Layers from back to front, per skyline:
##   [name, scroll factor, drift in px per second]
## Behind them lies the sky, which never moves.
const LAYERS := {
	"roofs": [["clouds", 0.02, 5.0], ["ash_mountain", 0.06, 0.0], ["ash_village", 0.15, 0.0], ["ash_streets", 0.33, 0.0]],
	"masts": [["clouds", 0.02, 7.0], ["sea", 0.04, 0.0], ["coast", 0.06, 0.0], ["fleet", 0.14, 0.0], ["piers", 0.33, 0.0], ["mist", 0.42, 14.0]],
	"towers": [["dunes", 0.05, 0.0], ["statues", 0.09, 0.0], ["fortress", 0.19, 0.0], ["columns", 0.36, 0.0], ["haze", 0.4, 10.0]],
	"pines": [["temple", 0.06, 0.0], ["trunks_far", 0.12, 0.0], ["trunks_mid", 0.22, 0.0], ["trunks_near", 0.38, 0.0], ["rays", 0.1, 3.0]],
	"ruins": [["nebula", 0.02, 3.0], ["shards_far", 0.07, 0.0], ["lost_places", 0.16, 0.0], ["rift_columns", 0.33, 0.0], ["void_mist", 0.42, 9.0]],
}

## The colors of every region from the top of the sky down to the horizon.
const SKY := {
	"roofs": [Color(0.05, 0.045, 0.15), Color(0.2, 0.1, 0.27), Color(0.6, 0.23, 0.25), Color(0.93, 0.48, 0.25)],
	"masts": [Color(0.02, 0.05, 0.12), Color(0.06, 0.15, 0.27), Color(0.16, 0.33, 0.44), Color(0.36, 0.55, 0.62)],
	"towers": [Color(0.26, 0.13, 0.24), Color(0.66, 0.27, 0.22), Color(0.94, 0.55, 0.27), Color(1.0, 0.8, 0.47)],
	"pines": [Color(0.05, 0.15, 0.15), Color(0.16, 0.33, 0.27), Color(0.34, 0.52, 0.38), Color(0.6, 0.71, 0.45)],
	"ruins": [Color(0.02, 0.01, 0.06), Color(0.09, 0.03, 0.2), Color(0.24, 0.08, 0.38), Color(0.45, 0.17, 0.55)],
}


static func draw_layer(b: MeshBrush, name: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	match name:
		"clouds": _clouds(b, rng)
		"ash_mountain": _ash_mountain(b, rng)
		"ash_village": _ash_village(b, rng)
		"ash_streets": _ash_streets(b, rng)
		"sea": _sea(b, rng)
		"coast": _coast(b)
		"fleet": _fleet(b)
		"piers": _piers(b, rng)
		"mist": _bands(b, rng, 22, GROUND - 70.0, GROUND + 30.0, Color(0.6, 0.76, 0.82, 0.17))
		"dunes": _dunes(b)
		"statues": _statues(b)
		"fortress": _fortress(b, rng)
		"columns": _columns(b, rng)
		"haze": _bands(b, rng, 16, GROUND - 60.0, GROUND + 20.0, Color(1.0, 0.72, 0.4, 0.16))
		"temple": _temple(b)
		"trunks_far": _trunks(b, rng, 34, 13.0, 24.0, Color(0.25, 0.41, 0.31), 0)
		"trunks_mid": _trunks(b, rng, 21, 26.0, 42.0, Color(0.15, 0.285, 0.22), 1)
		"trunks_near": _trunks(b, rng, 11, 46.0, 72.0, Color(0.08, 0.18, 0.145), 2)
		"rays": _rays(b, rng)
		"nebula": _nebula(b, rng)
		"shards_far": _shards_far(b, rng)
		"lost_places": _lost_places(b)
		"rift_columns": _rift_columns(b, rng)
		"void_mist": _bands(b, rng, 18, GROUND - 40.0, GROUND + 60.0, Color(0.5, 0.2, 0.8, 0.16))


# ---------------------------------------------------------------------------
# Sky: fills the screen, `size` is the real screen size.
# ---------------------------------------------------------------------------

static func draw_sky(b: MeshBrush, skyline: String, size: Vector2, ground_y: float, warped: bool, day: bool) -> void:
	var c: Array = SKY[skyline]
	if day:   # prologue: a clear morning
		c = [Color(0.3, 0.52, 0.76), Color(0.55, 0.74, 0.84), Color(0.86, 0.87, 0.76), Color(0.98, 0.9, 0.7)]
	var h := maxf(ground_y, size.y * 0.5)
	var stops := [0.0, 0.42, 0.75, 1.0]
	for i in 3:
		b.grad(Rect2(0, h * stops[i], size.x, h * (stops[i + 1] - stops[i]) + 1.0), c[i], c[i + 1])
	b.grad(Rect2(0, h, size.x, size.y - h + 1.0), c[3], Color(c[3]).darkened(0.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	if skyline in ["roofs", "ruins"] or (skyline == "masts"):
		for i in 90 if skyline != "masts" else 40:
			var r := rng.randf_range(1.0, 2.4)
			b.draw_rect(Rect2(rng.randf() * size.x, rng.randf() * h * 0.5, r, r), Color(1, 0.96, 0.92, rng.randf_range(0.2, 0.8)))
	var m := Vector2(size.x * 0.75, h * 0.24)
	if warped:
		# Act IV: a black sun with a burning rim.
		b.glow(m, 210, 210, Color(0.8, 0.35, 1.0, 0.5))
		b.draw_circle(m, 56, Color(0.95, 0.7, 1.0))
		b.draw_circle(m, 50, Color(0, 0, 0.01))
		if skyline == "ruins":
			_rift(b, size, h)
		return
	match skyline:
		"roofs":
			b.glow(m, 230, 230, Color(1.0, 0.75, 0.6, 0.4))
			_moon(b, m, 46, Color(1, 0.93, 0.82), Color(0.9, 0.8, 0.7))
			b.glow(Vector2(size.x * 0.4, h), size.x * 0.6, 150, Color(1.0, 0.45, 0.2, 0.4))
		"masts":
			b.glow(m, 260, 260, Color(0.55, 0.78, 0.95, 0.42))
			_moon(b, m, 42, Color(0.88, 0.96, 1.0), Color(0.72, 0.84, 0.92))
		"towers":
			m = Vector2(size.x * 0.7, h * 0.4)
			b.glow(m, 420, 420, Color(1.0, 0.85, 0.5, 0.5))
			b.draw_circle(m, 74, Color(1.0, 0.93, 0.7))
		"pines":
			b.glow(Vector2(size.x * 0.62, h * 0.42), 520, 340, Color(0.95, 1.0, 0.7, 0.4 if not day else 0.6))
		"ruins":
			_rift(b, size, h)


static func _moon(b: MeshBrush, m: Vector2, r: float, c: Color, spot: Color) -> void:
	b.draw_circle(m, r, c)
	for s: Array in [[-0.3, -0.2, 0.22], [0.34, 0.18, 0.3], [-0.12, 0.42, 0.16], [0.36, -0.4, 0.12]]:
		b.draw_circle(m + Vector2(s[0], s[1]) * r, r * float(s[2]), spot)


## The rift: a glowing tear across the whole sky, with cracks running off it.
static func _rift(b: MeshBrush, size: Vector2, h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var top: Array[Vector2] = []
	var low: Array[Vector2] = []
	const N := 16
	for k in N + 1:
		var t := k / float(N)
		var at := Vector2(size.x * lerpf(0.3, 0.98, t), h * (0.12 + 0.34 * t) + rng.randf_range(-16, 16))
		var w := sin(t * PI) * 30.0 + 1.0
		top.append(at - Vector2(0, w * rng.randf_range(0.7, 1.2)))
		low.append(at + Vector2(0, w * rng.randf_range(0.7, 1.2)))
		if k % 3 == 1:
			b.glow(at, 200, 130, Color(0.7, 0.3, 1.0, 0.3))
			var e := at
			var dir := -1.0 if k % 2 == 0 else 1.0
			for j in 4:
				var n := e + Vector2(rng.randf_range(-34, 34), dir * rng.randf_range(18, 40))
				b.draw_line(e, n, Color(0.85, 0.6, 1.0, 0.7 - j * 0.15), 4.0 - j)
				e = n
	for k in N:
		b.draw_polygon(PackedVector2Array([top[k] - Vector2(0, 7), top[k + 1] - Vector2(0, 7), low[k + 1] + Vector2(0, 7), low[k] + Vector2(0, 7)]),
			PackedColorArray([Color(0.75, 0.4, 1.0, 0.9), Color(0.75, 0.4, 1.0, 0.9), Color(0.75, 0.4, 1.0, 0.9), Color(0.75, 0.4, 1.0, 0.9)]))
		var mid_a := (top[k] + low[k]) * 0.5
		var mid_b := (top[k + 1] + low[k + 1]) * 0.5
		var white := Color(1, 0.95, 1)
		var pink := Color(0.95, 0.72, 1.0)
		b.draw_polygon(PackedVector2Array([top[k], top[k + 1], mid_b, mid_a]), PackedColorArray([pink, pink, white, white]))
		b.draw_polygon(PackedVector2Array([mid_a, mid_b, low[k + 1], low[k]]), PackedColorArray([white, white, pink, pink]))


# ---------------------------------------------------------------------------
# Shared pieces
# ---------------------------------------------------------------------------

## Mountains / dunes as a strip. Built from waves that fit the period a whole
## number of times, so the layer repeats without a seam. `rough` adds small
## jagged steps.
static func _ridge(b: MeshBrush, base: float, amp: float, waves: Array, top: Color, low: Color, rough := 0.0, foot := GROUND) -> void:
	var step := 20.0
	var n := int(PERIOD / step)
	var ys := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base * 3.0 + amp)
	for i in n:
		var y := 0.0
		for k in waves.size():
			y += sin(TAU * float(waves[k]) * i / n + k * 1.7) / (k + 1.0)
		ys.append(base - amp * (0.5 + 0.36 * y) - rng.randf() * rough)
	ys.append(ys[0])
	for i in n:
		var x := i * step
		b.draw_polygon(PackedVector2Array([Vector2(x, ys[i]), Vector2(x + step, ys[i + 1]), Vector2(x + step, foot), Vector2(x, foot)]),
			PackedColorArray([top, top, low, low]))
	b.draw_rect(Rect2(0, foot, PERIOD, DEEP), low)


static func _bands(b: MeshBrush, rng: RandomNumberGenerator, n: int, y0: float, y1: float, c: Color) -> void:
	for i in n:
		b.glow(Vector2(rng.randf() * PERIOD, rng.randf_range(y0, y1)), rng.randf_range(180, 420), rng.randf_range(16, 40), c)


static func _clouds(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	for i in 34:
		b.glow(Vector2(rng.randf() * PERIOD, rng.randf_range(60, 330)), rng.randf_range(140, 330), rng.randf_range(8, 24), Color(0.75, 0.62, 0.72, 0.13))


# ---------------------------------------------------------------------------
# Ascheheim: the ash mountain burns above the night village
# ---------------------------------------------------------------------------

static func _ash_mountain(b: MeshBrush, _rng: RandomNumberGenerator) -> void:
	for v: Array in [[440.0, 330.0, 370.0], [1750.0, 210.0, 300.0]]:
		var c: float = v[0]
		var h: float = v[1]
		var w: float = v[2]
		b.glow(Vector2(c, GROUND - 60.0 - h), 190, 150, Color(1.0, 0.4, 0.15, 0.75))
		var step := w / 20.0
		for i in range(-20, 20):
			var ya := _cone(i / 20.0, h)
			var yb := _cone((i + 1) / 20.0, h)
			var t := Color(0.31, 0.13, 0.24)
			var l := Color(0.5, 0.22, 0.26)
			b.draw_polygon(PackedVector2Array([Vector2(c + i * step, ya), Vector2(c + (i + 1) * step, yb), Vector2(c + (i + 1) * step, GROUND), Vector2(c + i * step, GROUND)]),
				PackedColorArray([t, t, l, l]))
		# Lava runs down from the crater.
		for s: Array in [[-0.03, 0.4], [0.035, 0.62], [0.0, 0.25]]:
			var p := Vector2(c + float(s[0]) * w, _cone(float(s[0]), h))
			for k in 7:
				var x: float = float(s[0]) * (1.0 + k * float(s[1]) * 1.3)
				var q := Vector2(c + x * w + sin(k * 2.0) * 4.0, _cone(x, h) + k * 5.0)
				b.draw_line(p, q, Color(1.0, 0.55 - k * 0.05, 0.2, 0.95 - k * 0.12), 5.0 - k * 0.5)
				p = q
		# Smoke from the crater, drifting off.
		for k in 9:
			b.glow(Vector2(c + 10.0 + k * k * 5.0, GROUND - 80.0 - h - k * 17.0), 40.0 + k * 13.0, 24.0 + k * 5.0, Color(0.15, 0.08, 0.15, 0.5 - k * 0.045))
	_ridge(b, GROUND - 30.0, 120.0, [3, 7, 16], Color(0.36, 0.15, 0.24), Color(0.76, 0.35, 0.25), 7.0)


static func _cone(k: float, h: float) -> float:
	var crater := 14.0 if absf(k) < 0.06 else 0.0
	return GROUND - 50.0 - h * pow(maxf(0.0, 1.0 - absf(k)), 1.6) + crater


static func _ash_village(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	var c := Color(0.2, 0.09, 0.17)
	for i in 30:
		var x := (i + rng.randf() * 0.7) * PERIOD / 30.0
		var w := rng.randf_range(44, 88)
		var y := GROUND - rng.randf_range(14, 48)
		b.draw_rect(Rect2(x, y - 26, w, 120), c)
		b.eave(x - 12, x + w + 12, y - 26, 22, c.darkened(0.15))
		if i % 2 == 0:
			b.draw_rect(Rect2(x + w * 0.4, y - 17, 7, 9), Color(1, 0.75, 0.35))
	# Bell towers, five roofs high.
	for t: Array in [[960.0, 5], [2180.0, 4]]:
		var n: int = t[1]
		var cx: float = t[0]
		var d := Color(0.13, 0.055, 0.12)
		for k in n:
			var w := 134.0 - k * 17.0
			var y := GROUND - 24.0 - k * 48.0
			b.draw_rect(Rect2(cx - w * 0.34, y - 42, w * 0.68, 62), d.lightened(0.04))
			b.eave(cx - w * 0.74, cx + w * 0.74, y - 38, 20, d)
			b.draw_rect(Rect2(cx - 6, y - 24, 12, 14), Color(1, 0.62, 0.28, 0.9))
		b.draw_line(Vector2(cx, GROUND - 60.0 - n * 48.0), Vector2(cx, GROUND - 104.0 - n * 48.0 + 48.0), d, 4.0)
	# Burning streets between the houses.
	for q: float in [330.0, 1330.0, 1990.0, 2470.0]:
		b.glow(Vector2(q, GROUND - 40), 120, 70, Color(1.0, 0.45, 0.14, 0.7))
		for k in 12:
			b.glow(Vector2(q + k * k * 1.3 + sin(k * 1.1) * 9.0, GROUND - 60.0 - k * 27.0), 24.0 + k * 7.0, 24.0 + k * 6.0, Color(0.12, 0.07, 0.12, 0.5 - k * 0.036))
	b.grad(Rect2(0, GROUND - 110, PERIOD, 120), Color(0.9, 0.4, 0.22, 0.0), Color(0.75, 0.3, 0.2, 0.5))


static func _ash_streets(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	var c := Color(0.105, 0.055, 0.105)
	for i in 9:
		var x := (i + rng.randf() * 0.45) * PERIOD / 9.0
		var w := rng.randf_range(130, 200)
		var h := rng.randf_range(56, 120)
		b.draw_rect(Rect2(x, GROUND - h, w, h + 120), c)
		b.eave(x - 26, x + w + 26, GROUND - h, 34, c.darkened(0.2))
		if rng.randf() < 0.6:
			var wx := x + w * rng.randf_range(0.2, 0.6)
			b.glow(Vector2(wx + 8, GROUND - h + 32), 40, 34, Color(1, 0.55, 0.25, 0.35))
			b.draw_rect(Rect2(wx, GROUND - h + 22, 16, 20), Color(1, 0.7, 0.36, 0.85))
			b.draw_rect(Rect2(wx + 7, GROUND - h + 22, 2, 20), c)
	b.draw_rect(Rect2(0, GROUND - 4, PERIOD, DEEP), c)


# ---------------------------------------------------------------------------
# Nebelhafen: open sea, the lighthouse and the faceless fleet
# ---------------------------------------------------------------------------

const HORIZON := GROUND - 118.0

static func _sea(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	b.grad(Rect2(0, HORIZON, PERIOD, 220), Color(0.31, 0.49, 0.56), Color(0.05, 0.15, 0.22))
	b.draw_rect(Rect2(0, HORIZON + 220, PERIOD, DEEP), Color(0.05, 0.15, 0.22))
	for i in 170:
		var k := rng.randf()
		var x := rng.randf() * PERIOD
		var w := 10.0 + k * 50.0
		b.draw_rect(Rect2(x, HORIZON + 3 + k * k * 200.0, w, 1.0 + k * 1.6), Color(0.66, 0.84, 0.9, 0.3))


## Position of the lighthouse lamp in the "coast" layer; the turning beam
## (parallax_background.gd) starts there.
const LAMP := Vector2(330.0, GROUND - 382.0)

static func _coast(b: MeshBrush) -> void:
	_ridge(b, HORIZON + 6.0, 92.0, [2, 5, 13], Color(0.17, 0.32, 0.41), Color(0.35, 0.53, 0.59), 4.0, HORIZON + 6.0)
	var x := LAMP.x
	var dark := Color(0.07, 0.15, 0.2)
	b.draw_colored_polygon(PackedVector2Array([Vector2(x - 140, HORIZON + 14), Vector2(x - 74, HORIZON - 26), Vector2(x + 66, HORIZON - 34), Vector2(x + 150, HORIZON + 14)]), dark)
	var top := LAMP.y + 16.0
	var foot := HORIZON - 26.0
	b.draw_polygon(PackedVector2Array([Vector2(x - 16, top), Vector2(x + 16, top), Vector2(x + 29, foot), Vector2(x - 29, foot)]),
		PackedColorArray([Color(0.2, 0.34, 0.4), Color(0.12, 0.22, 0.28), Color(0.1, 0.19, 0.24), Color(0.16, 0.28, 0.34)]))
	for k in 4:
		var y := lerpf(top, foot, 0.12 + k * 0.23)
		var w := lerpf(16, 29, 0.12 + k * 0.23)
		b.draw_rect(Rect2(x - w, y, w * 2.0, 20), Color(0.3, 0.17, 0.18))
	b.draw_rect(Rect2(x - 25, top - 4, 50, 8), dark)
	b.glow(LAMP, 130, 130, Color(1.0, 0.9, 0.62, 0.8))
	b.draw_rect(Rect2(x - 13, LAMP.y - 14, 26, 27), Color(1, 0.96, 0.8))
	b.draw_colored_polygon(PackedVector2Array([Vector2(x - 22, LAMP.y - 14), Vector2(x, LAMP.y - 38), Vector2(x + 22, LAMP.y - 14)]), dark)


static func _fleet(b: MeshBrush) -> void:
	for s: Array in [[650, 20, 0.85], [1060, 44, 1.2], [1420, 14, 0.6], [1840, 36, 1.05], [2300, 22, 0.8], [120, 40, 1.0]]:
		_ship(b, Vector2(s[0], HORIZON + float(s[1])), s[2], Color(0.07, 0.16, 0.22).lerp(Color(0.24, 0.41, 0.48), clampf(1.25 - float(s[2]), 0.0, 1.0)))


static func _ship(b: MeshBrush, o: Vector2, s: float, c: Color) -> void:
	b.draw_colored_polygon(PackedVector2Array([o + Vector2(-92, -30) * s, o + Vector2(108, -38) * s, o + Vector2(72, 5) * s, o + Vector2(-68, 5) * s]), c)
	var sail := c.lightened(0.09)
	for m: Array in [[-46, 150], [8, 192], [58, 140]]:
		b.draw_line(o + Vector2(m[0], -28) * s, o + Vector2(m[0], -float(m[1])) * s, c, 4.0 * s)
		for j in 3:
			var y := -float(m[1]) + 18.0 + j * 36.0
			var w := 20.0 + j * 7.0
			b.draw_polygon(PackedVector2Array([o + Vector2(m[0] - w, y) * s, o + Vector2(m[0] + w, y) * s, o + Vector2(m[0] + w - 4, y + 29) * s, o + Vector2(m[0] - w + 4, y + 29) * s]),
				PackedColorArray([sail, sail, sail.darkened(0.2), sail.darkened(0.2)]))
	b.glow(o + Vector2(96, -44) * s, 26 * s, 26 * s, Color(1.0, 0.75, 0.4, 0.6))
	b.draw_rect(Rect2(o + Vector2(93, -47) * s, Vector2(5, 6) * s), Color(1, 0.85, 0.55))


static func _piers(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	var c := Color(0.045, 0.1, 0.145)
	for i in 7:
		var x := (i + rng.randf() * 0.4) * PERIOD / 7.0
		if i % 3 == 1:
			# Harbor crane
			b.draw_rect(Rect2(x, GROUND - 230, 14, 420), c)
			b.draw_line(Vector2(x - 40, GROUND - 200), Vector2(x + 170, GROUND - 262), c, 11.0)
			b.draw_line(Vector2(x + 7, GROUND - 120), Vector2(x + 80, GROUND - 232), c, 6.0)
			b.draw_line(Vector2(x + 160, GROUND - 258), Vector2(x + 160, GROUND - 130), c, 2.0)
			b.draw_rect(Rect2(x + 140, GROUND - 132, 40, 32), c)
		else:
			b.draw_rect(Rect2(x, GROUND - 42, 190, 240), c)
			b.eave(x - 14, x + 204, GROUND - 42, 40, c.darkened(0.2))
			if i % 2 == 0:
				b.glow(Vector2(x + 60, GROUND - 22), 40, 30, Color(1, 0.75, 0.4, 0.35))
				b.draw_rect(Rect2(x + 52, GROUND - 30, 16, 16), Color(1, 0.8, 0.5, 0.8))
	for i in 26:
		b.draw_rect(Rect2(i * PERIOD / 26.0, GROUND - rng.randf_range(4, 26), 9, 300), c)


# ---------------------------------------------------------------------------
# Sonnenfeste: dunes, giants of stone, the fortress in the heat
# ---------------------------------------------------------------------------

static func _dunes(b: MeshBrush) -> void:
	_ridge(b, GROUND - 60.0, 150.0, [2, 5], Color(0.78, 0.4, 0.26), Color(0.98, 0.68, 0.38))
	_ridge(b, GROUND - 14.0, 90.0, [3, 4, 9], Color(0.66, 0.31, 0.21), Color(0.86, 0.5, 0.28))


## Seated kings carved from the rock, half buried, and broken pyramids.
static func _statues(b: MeshBrush) -> void:
	var lit := Color(0.72, 0.38, 0.25)
	var c := Color(0.53, 0.25, 0.19)
	for p: Array in [[90.0, 250.0], [1480.0, 180.0], [1680.0, 260.0]]:
		var x: float = p[0]
		var h: float = p[1]
		b.draw_polygon(PackedVector2Array([Vector2(x - h * 0.85, GROUND), Vector2(x, GROUND - h), Vector2(x, GROUND)]), PackedColorArray([c, c, c]))
		b.draw_polygon(PackedVector2Array([Vector2(x, GROUND), Vector2(x, GROUND - h), Vector2(x + h * 0.85, GROUND)]), PackedColorArray([lit, lit, lit]))
	for p: Array in [[620.0, 1.0], [880.0, 1.0], [2220.0, 1.15]]:
		var x: float = p[0]
		var s: float = p[1]
		var o := Vector2(x, GROUND + 10.0)
		var d := c.darkened(0.12)
		b.draw_rect(Rect2(o + Vector2(-70, -170) * s, Vector2(140, 170) * s), d)            # throne
		b.draw_rect(Rect2(o + Vector2(-46, -240) * s, Vector2(92, 150) * s), c)             # chest
		b.draw_rect(Rect2(o + Vector2(20, -240) * s, Vector2(26, 150) * s), lit)
		b.draw_rect(Rect2(o + Vector2(-60, -110) * s, Vector2(48, 110) * s), c)             # legs
		b.draw_rect(Rect2(o + Vector2(12, -110) * s, Vector2(48, 110) * s), lit.darkened(0.08))
		b.draw_colored_polygon(PackedVector2Array([o + Vector2(-44, -238) * s, o + Vector2(-34, -312) * s, o + Vector2(34, -312) * s, o + Vector2(44, -238) * s]), d)
		b.draw_rect(Rect2(o + Vector2(-23, -300) * s, Vector2(46, 58) * s), c)              # face
		b.draw_rect(Rect2(o + Vector2(8, -300) * s, Vector2(15, 58) * s), lit)
		b.draw_rect(Rect2(o + Vector2(-16, -282) * s, Vector2(10, 5) * s), d)
		b.draw_rect(Rect2(o + Vector2(6, -282) * s, Vector2(10, 5) * s), d)
		for k in 5:   # sun crown
			var a := -PI * 0.5 + (k - 2) * 0.42
			b.draw_line(o + Vector2(cos(a) * 22, -306 + sin(a) * 6) * s, o + Vector2(cos(a) * 58, -306 + sin(a) * 50) * s, lit, 9.0 * s)
	b.grad(Rect2(0, GROUND - 120, PERIOD, 130), Color(1.0, 0.7, 0.4, 0.0), Color(1.0, 0.72, 0.42, 0.5))


static func _fortress(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	var c := Color(0.36, 0.155, 0.13)
	var lit := Color(0.5, 0.23, 0.16)
	var x := 0.0
	var i := 0
	while x < PERIOD - 60.0:
		var w := rng.randf_range(90, 160)
		var h := rng.randf_range(70, 110)
		if i % 3 == 1:
			h = rng.randf_range(170, 240)
			w = rng.randf_range(76, 104)
		b.grad(Rect2(x, GROUND - h, w, h), c, c.lerp(Color(0.72, 0.38, 0.22), 0.55))
		b.draw_rect(Rect2(x + w - 14, GROUND - h, 14, h), lit)
		if i % 6 == 4:
			b.draw_circle(Vector2(x + w * 0.5, GROUND - h), w * 0.42, c)
			b.draw_line(Vector2(x + w * 0.5, GROUND - h - w * 0.4), Vector2(x + w * 0.5, GROUND - h - w * 0.4 - 34), c, 4.0)
		else:
			var tx := x
			while tx < x + w - 8.0:
				b.draw_rect(Rect2(tx, GROUND - h - 11, 12, 12), c)
				tx += 22.0
		if i % 3 == 1:
			b.draw_rect(Rect2(x + w * 0.5 - 6, GROUND - h + 28, 12, 26), Color(1, 0.78, 0.42, 0.8))
			b.draw_line(Vector2(x + w * 0.5, GROUND - h - 11), Vector2(x + w * 0.5, GROUND - h - 60), c, 3.0)
			b.draw_colored_polygon(PackedVector2Array([Vector2(x + w * 0.5, GROUND - h - 60), Vector2(x + w * 0.5 + 44, GROUND - h - 50), Vector2(x + w * 0.5, GROUND - h - 36)]), Color(0.72, 0.17, 0.13))
		x += w
		i += 1
	b.draw_rect(Rect2(0, GROUND - 1, PERIOD, DEEP), c.lerp(Color(0.72, 0.38, 0.22), 0.4))


static func _columns(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	var c := Color(0.2, 0.085, 0.085)
	for i in 10:
		var x := (i + rng.randf() * 0.5) * PERIOD / 10.0
		if i % 4 == 2:
			# Palms
			for q in 2:
				var px := x + q * 44.0
				var h := rng.randf_range(130, 190)
				var p := Vector2(px, GROUND + 20)
				var e := p
				for k in 6:
					e = p + Vector2(4.0 + k * 3.0, -h / 6.0)
					b.draw_line(p, e, c, 11.0 - k)
					p = e
				for k in 7:
					var a := -PI + k * PI / 6.0
					# A leaf: up, over, and pointed at the end
					var m := e + Vector2(cos(a) * 34.0, sin(a) * 26.0 - 12.0)
					var tip := e + Vector2(cos(a) * 70.0, sin(a) * 18.0 + 20.0)
					b.draw_colored_polygon(PackedVector2Array([e + Vector2(0, -3), m + Vector2(0, -7), tip, m + Vector2(0, 7), e + Vector2(0, 5)]), c)
		else:
			var h := rng.randf_range(70, 210)
			b.draw_rect(Rect2(x, GROUND - h, 36, h + 60), c)
			b.draw_rect(Rect2(x + 28, GROUND - h, 5, h + 60), c.lightened(0.1))
			b.draw_rect(Rect2(x - 8, GROUND - 16, 52, 40), c)
			if i % 2 == 0:
				b.draw_rect(Rect2(x - 9, GROUND - h - 12, 54, 14), c)
			else:
				b.draw_colored_polygon(PackedVector2Array([Vector2(x, GROUND - h), Vector2(x + 12, GROUND - h - 18), Vector2(x + 36, GROUND - h)]), c)
	b.grad(Rect2(0, GROUND - 6, PERIOD, 100), c, c.darkened(0.5))
	b.draw_rect(Rect2(0, GROUND + 94, PERIOD, DEEP), c.darkened(0.5))


# ---------------------------------------------------------------------------
# Waldtempel: deep forest, the temple in the haze
# ---------------------------------------------------------------------------

static func _temple(b: MeshBrush) -> void:
	_ridge(b, GROUND - 130.0, 150.0, [3, 5, 14], Color(0.27, 0.45, 0.35), Color(0.52, 0.65, 0.43), 5.0)
	var c := Color(0.215, 0.36, 0.29)
	for t: Array in [[920.0, 1.0], [2150.0, 0.7]]:
		var x: float = t[0]
		var s: float = t[1]
		for k in 3:
			var w := (300.0 - k * 72.0) * s
			var y := GROUND - (100.0 + k * 66.0) * s
			b.draw_rect(Rect2(x - w * 0.35, y - 54 * s, w * 0.7, 160 * s), c)
			b.eave(x - w * 0.7, x + w * 0.7, y - 50 * s, 38 * s, c.darkened(0.14))
		for i in 5:
			b.draw_rect(Rect2(x + (-80.0 + i * 36.0) * s, GROUND - 128 * s, 9 * s, 34 * s), Color(0.92, 0.86, 0.52, 0.7))
	b.grad(Rect2(0, GROUND - 170, PERIOD, 180), Color(0.62, 0.74, 0.48, 0.0), Color(0.62, 0.74, 0.48, 0.45))


static func _trunks(b: MeshBrush, rng: RandomNumberGenerator, n: int, w0: float, w1: float, c: Color, near: int) -> void:
	for i in n:
		var x := (i + rng.randf() * 0.8) * PERIOD / n
		var w := rng.randf_range(w0, w1)
		b.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.5, -900), Vector2(x + w * 0.5, -900), Vector2(x + w * 0.6, GROUND - 90), Vector2(x - w * 0.6, GROUND - 90)]), c)
		b.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.6, GROUND - 90), Vector2(x + w * 0.6, GROUND - 90), Vector2(x + w * 1.4, GROUND + 40), Vector2(x - w * 1.4, GROUND + 40)]), c)
		for k in 3:
			var y := rng.randf_range(20, GROUND - 230)
			var d := 1.0 if rng.randf() < 0.5 else -1.0
			b.draw_line(Vector2(x, y + 30), Vector2(x + d * w * 2.6, y - 20), c, w * 0.26)
			for m in 6:
				b.draw_circle(Vector2(x + d * w * rng.randf_range(1.5, 3.4), y - 20 + rng.randf_range(-26, 16)), rng.randf_range(12, 24) * (0.7 + near * 0.3), c)
	# Undergrowth
	for i in n * 3:
		b.draw_circle(Vector2(rng.randf() * PERIOD, GROUND + 8), rng.randf_range(16, 34) * (0.7 + near * 0.35), c)
	if near < 2:
		b.grad(Rect2(0, GROUND - 200, PERIOD, 210), Color(0.62, 0.74, 0.48, 0.0), Color(0.62, 0.74, 0.48, 0.3))
	b.draw_rect(Rect2(0, GROUND + 9, PERIOD, DEEP), c.darkened(0.2 * near))


static func _rays(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	for i in 11:
		var x := (i + rng.randf() * 0.6) * PERIOD / 11.0
		var w := rng.randf_range(24, 60)
		var a := Color(1.0, 0.98, 0.7, rng.randf_range(0.07, 0.17))
		var z := Color(a, 0.0)
		b.draw_polygon(PackedVector2Array([Vector2(x, -60), Vector2(x + w, -60), Vector2(x - 170 + w * 1.6, GROUND), Vector2(x - 250, GROUND)]), PackedColorArray([a, a, z, z]))


# ---------------------------------------------------------------------------
# Himmelsriss: pieces of all of Aurem, torn up into the sky
# ---------------------------------------------------------------------------

static func _nebula(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	for i in 26:
		var c := Color(0.5, 0.18, 0.75, 0.16) if i % 3 != 0 else Color(0.2, 0.25, 0.75, 0.16)
		b.glow(Vector2(rng.randf() * PERIOD, rng.randf_range(40, 560)), rng.randf_range(180, 380), rng.randf_range(50, 130), c)


static func _shards_far(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	for i in 24:
		var x := rng.randf() * PERIOD
		var y := rng.randf_range(150, GROUND - 20)
		_isle(b, Vector2(x, y), rng.randf_range(24, 90), Color(0.21, 0.1, 0.33), Color(0.5, 0.26, 0.66), rng)
	b.grad(Rect2(0, GROUND - 160, PERIOD, 400), Color(0.55, 0.22, 0.7, 0.0), Color(0.5, 0.2, 0.68, 0.45))


static func _isle(b: MeshBrush, at: Vector2, w: float, c: Color, edge: Color, rng: RandomNumberGenerator) -> void:
	var tip := at + Vector2(rng.randf_range(-0.2, 0.2) * w, w * rng.randf_range(0.7, 1.1))
	var low := c.darkened(0.45)
	b.draw_polygon(PackedVector2Array([at + Vector2(-w, 0), at + Vector2(w, 0), at + Vector2(w * 0.62, w * 0.36), tip, at + Vector2(-w * 0.55, w * 0.42)]),
		PackedColorArray([c, c, c, low, low]))
	b.draw_rect(Rect2(at.x - w, at.y - 3, w * 2.0, 4), edge)


## Islands that carry what the rift tore out of the other four regions.
static func _lost_places(b: MeshBrush) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var c := Color(0.13, 0.065, 0.225)
	var e := Color(0.62, 0.36, 0.9)
	for i in 8:
		var o := Vector2(130.0 + i * PERIOD / 8.0, GROUND - [150.0, 260.0, 90.0, 210.0][i % 4])
		_isle(b, o, 104, c, e, rng)
		b.glow(o + Vector2(0, 60), 90, 60, Color(0.7, 0.35, 1.0, 0.25))
		match i % 4:
			0:   # a roof from Ascheheim
				b.draw_rect(Rect2(o.x - 44, o.y - 56, 88, 56), c)
				b.eave(o.x - 64, o.x + 64, o.y - 54, 30, c.lightened(0.05))
				b.draw_rect(Rect2(o.x - 10, o.y - 40, 16, 18), Color(1, 0.7, 0.4, 0.8))
			1:   # a ship from the Nebelhafen, on its side
				_ship(b, o + Vector2(0, 2), 0.72, c.lightened(0.04))
			2:   # a tower of the Sonnenfeste
				b.draw_rect(Rect2(o.x - 30, o.y - 130, 60, 130), c)
				for k in 3:
					b.draw_rect(Rect2(o.x - 34 + k * 26, o.y - 144, 16, 16), c)
				b.draw_circle(Vector2(o.x + 52, o.y - 6), 18, c)
			3:   # a tree from the Waldtempel
				b.draw_line(o, o + Vector2(6, -86), c, 14.0)
				for k in 8:
					b.draw_circle(o + Vector2(6 + cos(k * 0.8) * 40, -100 + sin(k * 0.8) * 24), 26, c.lightened(0.03))
		for k in 3:
			b.draw_rect(Rect2(o + Vector2(rng.randf_range(-150, 150), rng.randf_range(-90, 90)), Vector2(8, 7)), c.lightened(0.1))


static func _rift_columns(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	var c := Color(0.065, 0.035, 0.125)
	for i in 8:
		var o := Vector2((i + rng.randf() * 0.35) * PERIOD / 8.0 + 60.0, GROUND - rng.randf_range(-10, 70))
		_isle(b, o, 110, c, Color(0.42, 0.22, 0.66), rng)
		for k in 3:
			var h := rng.randf_range(50, 170)
			var x := o.x - 74.0 + k * 62.0
			b.draw_rect(Rect2(x, o.y - h, 20, h), c)
			b.draw_rect(Rect2(x + 15, o.y - h, 3, h), Color(0.4, 0.2, 0.62, 0.7))
			if k != 1:
				b.draw_rect(Rect2(x - 6, o.y - h - 9, 32, 10), c)
