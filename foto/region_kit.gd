class_name FotoRegion
extends RefCounted
## Builds ground, platforms and scenery of a region out of the rendered parts
## of its kit (FotoWorld.Kit). RegionArt asks here first and paints by itself
## only what has no picture.

const PERIOD := 588.0      # 12 m: after that the ground repeats
const MID := 147.0         # 3 m: the middle of a platform
const CAP := 49.0          # how much of an end piece lies within the platform

var b: MeshBrush
var k: FotoWorld.Kit
var sky := ""
var tint := Color.WHITE
var alpha := 1.0
var rng := RandomNumberGenerator.new()


static func make(brush: MeshBrush, skyline: String, warped: bool) -> FotoRegion:
	var kit := FotoWorld.kit(skyline)
	if kit == null or not kit.has("ground"):
		return null
	var r := FotoRegion.new()
	r.b = brush
	r.k = kit
	r.sky = skyline
	r.tint = Color(0.62, 0.44, 0.86) if warped else Color.WHITE
	return r


func _c(v: float, a := 1.0) -> Color:
	return Color(tint.r * v, tint.g * v, tint.b * v, a * alpha)


## A repeating part between x = a and e, lined up with the world. cut: share of its height that is shown.
func strip(n: String, a: float, e: float, y: float, period: float, top: Color, low: Color, cut := Vector2(0, 1), at := NAN) -> void:
	if not k.has(n):
		return
	var box := k.box(n)
	var y0 := (y + box.position.y + box.size.y * cut.x) if is_nan(at) else at
	var h := box.size.y * (cut.y - cut.x)
	var i := floorf(a / period)
	while i * period < e:
		var l := maxf(a, i * period)
		var r := minf(e, (i + 1.0) * period)
		if r > l:
			var u := (l - i * period) / period
			b.part(k, n, Rect2(u, cut.x, (r - l) / period, cut.y - cut.x), Rect2(l, y0, r - l, h), top, low)
		i += 1.0


func ground(a: float, e: float, y: float, deep: float, left: bool, right: bool) -> void:
	var box := k.box("ground")
	var y1 := y + box.end.y
	var y2 := y1 + box.size.y * 0.5
	if deep > y2 - 60.0:
		b.smooth = true
		b.draw_rect(Rect2(a, y2 - 60.0, e - a, deep - y2 + 60.0), {"roofs": Color(0.035, 0.03, 0.03), "masts": Color(0.02, 0.03, 0.036), "towers": Color(0.11, 0.07, 0.04), "pines": Color(0.025, 0.03, 0.02)}.get(sky, Color(0.03, 0.02, 0.05)))
		b.smooth = false
	# The picture goes on below, a second time and darker; every edge fades into what lies under it.
	strip("ground", a, e, y, PERIOD, _c(0.6), _c(0.3), Vector2(0.3, 0.7), y1 - box.size.y * 0.2)
	strip("ground", a, e, y, PERIOD, _c(0.3), Color(_c(0.1), 0.0), Vector2(0.7, 1.0), y1 + box.size.y * 0.2)
	strip("ground", a, e, y, PERIOD, _c(1.0), _c(0.66), Vector2(0.0, 0.78))
	strip("ground", a, e, y, PERIOD, _c(0.66), Color(_c(0.55), 0.0), Vector2(0.78, 1.0), y + box.position.y + box.size.y * 0.78)
	b.smooth = true
	for side: Array in [[left, a, 1.0], [right, e, -1.0]]:
		if side[0]:
			var eb := k.box("end")
			var l: float = side[1] + eb.position.x * side[2]
			var r: float = side[1] + eb.end.x * side[2]
			b.part(k, "end", Rect2(0, 0, 1, 0.6), Rect2(l, y + eb.position.y, r - l, eb.size.y * 0.6), _c(0.95), _c(0.8))
			b.part(k, "end", Rect2(0, 0.6, 1, 0.4), Rect2(l, y + eb.position.y + eb.size.y * 0.6, r - l, eb.size.y * 0.4), _c(0.8), Color(_c(0.5), 0.0))
			b.smooth = true
			b.grad(Rect2(side[1] if side[2] > 0.0 else side[1] - 3.0, y + 14.0, 3, 130), Color(_c(1.0), 0.16), Color(_c(1.0), 0.0))
	b.smooth = false


## A floor with air below it.
func slab(a: float, e: float, y: float, h: float, left: bool, right: bool) -> void:
	var box := k.box("ground")
	strip("hang", a, e, y + h - 4.0, PERIOD, _c(0.7), _c(0.4))
	strip("ground", a, e, y, PERIOD, _c(1.0), _c(0.62), Vector2(0, minf(1.0, (h - box.position.y) / box.size.y)))
	var cut := minf(1.0, (h + 30.0 - k.box("end").position.y) / k.box("end").size.y)
	for side: Array in [[left, a, 1.0], [right, e, -1.0]]:
		if side[0]:
			var eb := k.box("end")
			var x0: float = side[1] + eb.position.x * side[2]
			var x1: float = side[1] + eb.end.x * side[2]
			b.part(k, "end", Rect2(0, 0, 1, cut), Rect2(x0, y + eb.position.y, x1 - x0, eb.size.y * cut), _c(0.95), _c(0.6))


## Only the top, over water.
func boards(a: float, e: float, y: float) -> void:
	strip("topM", a, e, y, MID, _c(1.0), _c(1.0))


func platform(r: Rect2, kind: String, floating: bool) -> void:
	var w := r.size.x
	if kind == "plank":
		strip("plank", r.position.x, r.end.x, r.position.y, MID, _c(1.0), _c(0.9))
		return
	if floating:
		var n := "float0" if w < 130.0 else ("float1" if w < 215.0 else "float2")
		var own := {"float0": 98.0, "float1": 166.6, "float2": 264.6}[n] as float
		b.stamp(k, n, Vector2(r.get_center().x, r.position.y), _c(1.0), Vector2(w / own, clampf(w / own, 0.75, 1.15)))
		return
	var q := minf(1.0, w / (2.0 * CAP))
	if w > 2.0 * CAP:
		# The middle starts right behind the end piece, so the pattern goes on.
		var x := r.position.x + CAP
		var box := k.box("topM")
		while x < r.end.x - CAP:
			var l := minf(MID, r.end.x - CAP - x)
			b.part(k, "topM", Rect2(0, 0, l / MID, 1), Rect2(x, r.position.y + box.position.y, l + 0.3, box.size.y), _c(1.0), _c(1.0))
			x += l
	b.stamp(k, "topL", r.position, _c(1.0), Vector2(q, 1))
	b.stamp(k, "topR", Vector2(r.end.x, r.position.y), _c(1.0), Vector2(q, 1))


## What carries a platform: from `y` down to `base`.
func body(r: Rect2, base: float, seed_v: int, on_ground: bool) -> void:
	var y := r.position.y + (14.0 if sky in ["roofs", "masts"] else 10.0)
	var h := base - y
	if h < 8.0:
		return
	match sky:
		"roofs", "towers":
			var a := r.position.x + (14.0 if sky == "roofs" else 5.0)
			var w := r.end.x - r.position.x - (28.0 if sky == "roofs" else 10.0)
			var n := _fit([[191.0, 131.0], [191.0, 252.0], [274.0, 131.0], [274.0, 252.0], [402.0, 131.0], [402.0, 252.0]], w, h)
			b.stamp(k, "body%d" % n[0], Vector2(a, base), _c(0.92), Vector2(n[1], n[2]))
			b.smooth = true
			b.grad(Rect2(a, y, w, minf(h, 52.0)), Color(0, 0, 0, 0.62), Color(0, 0, 0, 0))
			b.smooth = false
			if sky == "roofs" and h > 60.0:
				for q: float in [r.position.x - 6.0, r.end.x + 6.0]:
					if (seed_v + int(q)) % 3 != 0:
						b.smooth = true
						b.glow(Vector2(q, r.position.y + 62.0), 74, 74, Color(1.0, 0.45, 0.15, 0.34))
						b.smooth = false
						b.stamp(k, "lantern", Vector2(q, r.position.y + 30.0), _c(1.0))
		"masts":
			if r.size.x < 190.0:
				var big := h > 170.0
				b.stamp(k, "mast1" if big else "mast0", Vector2(r.get_center().x, base), _c(0.95), Vector2(1, h / (225.0 if big else 127.0)))
			else:
				var n := _fit([[206.0, 93.0], [206.0, 176.0], [304.0, 93.0], [304.0, 176.0], [441.0, 93.0], [441.0, 176.0]], r.size.x - 10.0, h)
				b.stamp(k, "body%d" % n[0], Vector2(r.position.x + 5.0, base), _c(0.95), Vector2(n[1], n[2]))
		"pines":
			var tx := r.position.x + r.size.x * (0.35 + 0.3 * float(seed_v % 5) / 4.0)
			var i := (1 if h > 165.0 else 0) + (2 if seed_v % 2 == 0 else 0)
			b.stamp(k, "body%d" % i, Vector2(tx, base + 6.0), _c(0.92), Vector2(1.0 if on_ground else 0.7, (h + 6.0) / (233.0 if h > 165.0 else 116.0)))
		_:
			var i := 0 if h < 110.0 else (1 if h < 200.0 else 2)
			for cx: float in [r.position.x + 46.0, r.end.x - 46.0] if r.size.x > 130.0 else [r.get_center().x]:
				b.stamp(k, "body%d" % i, Vector2(cx, base), _c(0.95), Vector2(1.0, h / [78.0, 155.0, 252.0][i]))


## The picture that has to be stretched least: [number, x, y].
func _fit(sizes: Array, w: float, h: float) -> Array:
	var best := 0
	var least := INF
	for i in sizes.size():
		var d := absf(log(w / sizes[i][0])) + 1.2 * absf(log(h / sizes[i][1]))
		if d < least:
			least = d
			best = i
	return [best, w / sizes[best][0], h / sizes[best][1]]


func prop(p: Vector2, r: RandomNumberGenerator) -> void:
	var n := "p%d" % (r.randi() % 7)
	if k.has(n):
		_light(n, p)
		b.stamp(k, n, p, _c(0.9), Vector2(1.0 if n in ["p0", "p5"] or r.randf() < 0.5 else -1.0, 1) * r.randf_range(0.92, 1.1))


func structure(p: Vector2, r: RandomNumberGenerator) -> void:
	var n := "s%d" % (r.randi() % 3)
	if k.has(n):
		b.stamp(k, n, p + Vector2(20, 0), _c(0.72), Vector2.ONE * r.randf_range(0.95, 1.12))


## Lamps and crystals of the props light up the air around them.
func _light(n: String, p: Vector2) -> void:
	var l: Array = {"roofsp0": [30, -93, 70, Color(1.0, 0.5, 0.2)], "roofsp2": [0, -18, 60, Color(1.0, 0.35, 0.1)], "mastsp5": [20, -125, 90, Color(1.0, 0.8, 0.5)], "towersp6": [0, -84, 70, Color(1.0, 0.75, 0.35)], "pinesp0": [0, -58, 64, Color(1.0, 0.75, 0.35)],
		"ruinsp1": [8, -40, 90, Color(0.6, 0.3, 1.0)], "ruinsp4": [8, -70, 80, Color(0.6, 0.3, 1.0)], "ruinsp6": [0, -66, 60, Color(0.6, 0.3, 1.0)], "ruinsp3": [0, -95, 80, Color(0.6, 0.3, 1.0)]}.get(sky + n, [])
	if l:
		b.smooth = true
		b.glow(p + Vector2(l[0], l[1]), l[2], l[2], Color(l[3], 0.36))
		b.smooth = false
