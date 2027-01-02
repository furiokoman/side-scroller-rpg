class_name RegionArt
extends RefCounted
## Paints the world of a region: ground, pits, what the platforms are made of
## (houses, ships, walls, trees, columns), props and big structures. stage.gd
## owns the map and the collision and asks for one chunk at a time; every
## chunk is drawn once, into a MeshBrush.
##
## The top edge of everything one can stand on is where the collision is.
## Decoration may hang below or behind it, never above it by more than grass.

var _ci: MeshBrush
var _theme: Dictionary
var _sky := "roofs"
var _warped := false
var _length := 0.0
var _bottom := 700.0
var _ground: Array
var platforms: Array
var _kinds: Array
## Maps with several floors: props are set out once, floor by floor.
var _layered := false
var _spots: Array = []     # {x, y, big, seed}
var _groups := {}
var _home := {}            # the stage's own theme

const FotoKit := preload("res://foto/region_kit.gd")
var _kit_of := {}
var _ends := Vector2i.ZERO      # does the piece of ground begin / end in this chunk?
const RoomArt := preload("res://scripts/world/room_art.gd")

const WOOD := Color(0.27, 0.21, 0.18)
const BEAM := Color(0.12, 0.075, 0.08)
const BARK := Color(0.25, 0.18, 0.13)
const LAMP_LIGHT := Color(1.0, 0.68, 0.32)


func _init(stage: Node2D) -> void:
	_theme = stage._theme
	_warped = stage._warped
	_length = stage.length
	_bottom = stage._bottom
	_ground = stage._ground
	platforms = stage.platforms
	_kinds = stage._kinds
	_sky = String(_theme.get("skyline", "roofs"))
	_home = _theme
	_layered = MapGen.current.has("layered")
	_groups = MapGen.current.get("groups", {})
	if _layered:
		_set_out()


## Takes the look of the region at this place (`areas`).
func _use(x: float, y: float) -> void:
	if (MapGen.current.get("areas", []) as Array).is_empty():
		return
	var normal := MapGen.region(GameState.stage)
	var r := MapGen.region_at(Vector2(x, y), normal)
	_theme = _home if r == normal else StageData.THEMES[r]
	_sky = String(_theme.skyline)


func _set_out() -> void:
	for i in _ground.size():
		var g: Dictionary = _ground[i]
		if g.has("look") or g.has("own") or g.has("bare") or g.has("skin"):
			continue
		var y: float = g.y
		var rng := _rng(i, 5)
		var x := float(g.x0) + rng.randf_range(90.0, 260.0)
		var n := 0
		while x < float(g.x1) - 90.0:
			var free := func(half: float) -> bool:
				var box := Rect2(x - half, y - 150.0, half * 2.0, 140.0)
				return not MapGen.current.rooms.any(func(o: Dictionary) -> bool: return o.rect.intersects(box)) \
					and not MapGen.current.solids.any(func(o: Rect2) -> bool: return o.intersects(box)) \
					and not MapGen.current.places.any(func(o: Dictionary) -> bool: return absf(float(o.y) - y) < 300.0 and o.x1 > x - half and o.x0 < x + half and o.kind != "blaze")
			if n % 4 == 1 and x < float(g.x1) - 280.0 and free.call(260.0):
				_spots.append({"x": x, "y": y, "big": true, "seed": rng.randi()})
			elif free.call(70.0):
				_spots.append({"x": x, "y": y, "big": false, "seed": rng.randi()})
			n += 1
			x += rng.randf_range(200.0, 460.0)


func _rng(idx: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = GameState.stage * 7919 + idx * 31 + salt
	return rng


## The rendered parts of the region in use, null where there are none.
func _kit() -> RefCounted:
	if not _kit_of.has(_sky):
		_kit_of[_sky] = FotoKit.make(_ci, _sky, _warped)
	if _kit_of[_sky]:
		_kit_of[_sky].b = _ci
	return _kit_of[_sky]


# ---------------------------------------------------------------------------
# The two layers of a chunk
# ---------------------------------------------------------------------------

## Structures and props far and near, then the bodies under the platforms.
func draw_back(b: MeshBrush, idx: int, x0: float, x1: float) -> void:
	_ci = b
	var ground: Color = _theme.ground
	var edge: Color = _theme.edge
	var rng := _rng(idx, 5)
	if _layered:
		for s: Dictionary in _spots:
			if s.x >= x0 and s.x < x1:
				_use(s.x, s.y)
				rng.seed = s.seed
				if s.big:
					_structure(_sky, Vector2(s.x, s.y), rng, _theme.ground, _theme.edge)
				else:
					_prop(_sky, Vector2(s.x, s.y), rng, _theme.ground, _theme.edge)
		_bodies(x0, x1)
		return
	if idx % 2 == 0 and x0 > 0.0 and x0 < _length - 300.0:
		var sx := x0 + rng.randf_range(80.0, 400.0)
		var sg := MapGen.ground_at(sx + 100.0)
		if is_finite(sg) and is_equal_approx(sg, MapGen.floor_at(sx)) and is_equal_approx(sg, MapGen.floor_at(sx + 230.0)) \
				and MapGen.place_at(sx, 260.0).is_empty():
			var sp := Vector2(sx, sg)
			if _warped and idx % 4 == 0:
				# Hangs upside down in the sky: mirrored around a line above the ground.
				var pivot := sg - rng.randf_range(250.0, 330.0)
				b.draw_set_transform(Vector2(0, 2.0 * pivot), 0.0, Vector2(1, -1))
				_structure(_sky, sp, rng, ground, edge)
				b.draw_set_transform(Vector2.ZERO)
			else:
				_structure(_sky, sp, rng, ground, edge)
	var x := maxf(x0, 120.0) + rng.randf_range(0.0, 200.0)
	while x < minf(x1, _length - 100.0):
		# Props stand on real ground, never over a pit or across a step.
		var gy := MapGen.ground_at(x)
		if is_finite(gy) and is_equal_approx(gy, MapGen.floor_at(x + 80.0)) and is_equal_approx(gy, MapGen.floor_at(x - 40.0)) \
				and not MapGen.hollow_at(x + 40.0) and not MapGen.hollow_at(x) and MapGen.place_at(x, 90.0).is_empty():
			_prop(_sky, Vector2(x, gy), rng, ground, edge)
		x += rng.randf_range(200.0, 460.0)
	_bodies(x0, x1)


## The bodies belong to the back layer, so the fighters stay in front.
func _bodies(x0: float, x1: float) -> void:
	for i in platforms.size():
		var pr: Rect2 = platforms[i]
		if pr.position.x >= x0 and pr.position.x < x1 and not _groups.has(i):
			_use(pr.position.x, pr.position.y)
			_platform_body(i, pr)


## Platforms that come and go together (platform_group.gd).
func draw_group(b: MeshBrush, members: Array, front: bool) -> void:
	_ci = b
	for i: int in members:
		var pr: Rect2 = platforms[i]
		_use(pr.position.x, pr.position.y)
		if front:
			_platform(i, pr, _rng(i, 7))
		else:
			_platform_body(i, pr)


func draw_front(b: MeshBrush, idx: int, x0: float, x1: float) -> void:
	_ci = b
	var rng := _rng(idx, 6)
	if _layered:
		for p: Dictionary in MapGen.current.pools:
			if p.x1 > x0 and p.x0 < x1:
				_use(p.x0, p.y)
				_pool(p, maxf(p.x0, x0), minf(p.x1, x1))
		for o: Dictionary in MapGen.current.blocks:
			_use(o.rect.position.x, o.rect.get_center().y)
			RoomArt.solid(_ci, o.rect, o.look, _theme.ground, x0, x1)
	else:
		_pits(x0, x1)
	for g: Dictionary in _ground:
		if g.x1 > x0 and g.x0 < x1:
			_use(maxf(g.x0, x0), g.y)
			_ground_piece(g, x0, x1, rng)
	for f: Dictionary in MapGen.current.get("forks", []):
		for s: Vector2 in f.slabs:
			if s.y > x0 and s.x < x1:
				_tunnel_roof(maxf(s.x, x0), minf(s.y, x1), f.y, rng)
	for i in platforms.size():
		var pr: Rect2 = platforms[i]
		if pr.position.x >= x0 and pr.position.x < x1 and not _groups.has(i):
			_use(pr.position.x, pr.position.y)
			_platform(i, pr, rng)


# ---------------------------------------------------------------------------
# Ground
# ---------------------------------------------------------------------------

## What fills the pits: water in the harbor, the void in the rift, dark elsewhere.
func _pits(x0: float, x1: float) -> void:
	var deep := _bottom + 400.0
	var top_c := Color(0.03, 0.02, 0.05, 0.0)
	var low_c := Color(0.03, 0.02, 0.05, 0.95)
	var void_pit := _sky == "ruins" or _warped
	if void_pit:
		top_c = Color(0.3, 0.1, 0.5, 0.0)
		low_c = Color(0.45, 0.16, 0.75, 0.7)
	for i in _ground.size() - 1:
		var a: float = _ground[i].x1
		var b: float = _ground[i + 1].x0
		if b <= a + 1.0 or b <= x0 or a >= x1:
			continue
		a = maxf(a, x0)
		b = minf(b, x1)
		var low := maxf(_ground[i].y, _ground[i + 1].y)
		if _sky == "masts" and not _warped:
			_water(a, b, low + 36.0, deep)
		else:
			_ci.grad(Rect2(a, low + 60.0, b - a, 420.0), top_c, low_c)
			_ci.draw_rect(Rect2(a, low + 480.0, b - a, deep - low - 480.0), low_c)


## What one falls into: water, the void, darkness.
func _pool(p: Dictionary, a: float, b: float) -> void:
	var y: float = p.y
	var deep := float(p.fall) + 500.0
	var look: String = p.look
	if look == "":
		look = "void" if _sky == "ruins" or _warped else ("water" if _sky == "masts" else "dark")
	match look:
		"water":
			_water(a, b, y - 24.0, deep)
		"none":
			pass
		"void":
			_ci.grad(Rect2(a, y, b - a, 420), Color(0.3, 0.1, 0.5, 0.0), Color(0.45, 0.16, 0.75, 0.7))
			_ci.draw_rect(Rect2(a, y + 420, b - a, maxf(deep - y - 420, 0)), Color(0.45, 0.16, 0.75, 0.7))
		_:
			_ci.grad(Rect2(a, y, b - a, 420), Color(0.03, 0.02, 0.05, 0.0), Color(0.03, 0.02, 0.05, 0.95))
			_ci.draw_rect(Rect2(a, y + 420, b - a, maxf(deep - y - 420, 0)), Color(0.03, 0.02, 0.05, 0.95))


func _water(a: float, b: float, top: float, deep: float) -> void:
	_ci.smooth = true
	_ci.grad(Rect2(a, top, b - a, 170), Color(0.13, 0.35, 0.43, 0.82), Color(0.03, 0.1, 0.16, 0.97))
	_ci.draw_rect(Rect2(a, top + 170, b - a, deep - top - 170), Color(0.03, 0.1, 0.16, 0.97))
	var x := floorf(a / 16.0) * 16.0
	while x < b:
		var l := maxf(x, a)
		var r := minf(x + 16.0, b)
		if r > l:
			_ci.draw_line(Vector2(l, top + sin(l * 0.045) * 2.5), Vector2(r, top + sin(r * 0.045) * 2.5), Color(0.72, 0.92, 0.97, 0.75), 2.5)
		if int(x / 16.0) % 5 == 0:
			var y := top + 14.0 + float(int(x * 7.3) % 70)
			_ci.draw_rect(Rect2(l, y, minf(r - l + 24.0, b - l), 2), Color(0.55, 0.8, 0.86, 0.25))
		x += 16.0
	_ci.smooth = false


func _ground_piece(g: Dictionary, x0: float, x1: float, rng: RandomNumberGenerator) -> void:
	if g.has("look"):
		return   # painted by its place
	if g.has("skin"):
		RoomArt.floor_slab(_ci, maxf(g.x0, x0), minf(g.x1, x1), g.y, float(g.get("thick", 900.0)), g.skin, _warped)
		return
	if g.has("thick"):
		_slab_of_earth(g, maxf(g.x0, x0), minf(g.x1, x1), rng)
		return
	var ground: Color = _theme.ground
	var edge: Color = _theme.edge
	var a := maxf(g.x0, x0)
	var b := minf(g.x1, x1)
	var y: float = g.y
	var deep := y + 900.0 if _layered else _bottom + 400.0
	if _sky == "masts" and not _warped and float(g.x1) - float(g.x0) > 420.0 and not g.has("lid"):
		_jetty(g, a, b, deep, rng)
	else:
		_ends = Vector2i(int(g.x0 >= x0 and g.x0 < x1), int(g.x1 > x0 and g.x1 <= x1))
		_soil(a, b, y, deep, ground, edge, rng)
		if _kit():
			return
		# Walls of steps and pit edges get a lit rim, so heights read clearly.
		if g.x0 >= x0 and g.x0 < x1:
			_ci.grad(Rect2(g.x0, y, 6, 320), ground.lightened(0.28), ground.darkened(0.3))
		if g.x1 > x0 and g.x1 <= x1:
			_ci.grad(Rect2(g.x1 - 6, y, 6, 320), ground.lightened(0.12), ground.darkened(0.5))
	_tufts(Vector2(a, y), b - a, rng)


## Earth with stones in it under a crust of rounded slabs.
func _soil(a: float, b: float, y: float, deep: float, ground: Color, edge: Color, rng: RandomNumberGenerator) -> void:
	if _kit():
		_kit().ground(a, b, y, deep, _ends.x == 1, _ends.y == 1)
		return
	var top := ground.darkened(0.05)
	var low := ground.darkened(0.72)
	_ci.grad(Rect2(a, y, b - a, 260), top, low)
	_ci.draw_rect(Rect2(a, y + 260, b - a, deep - y - 260), low)
	var n := int((b - a) / 34.0)
	for i in n:
		var ry := rng.randf_range(8, 19)
		var rx := minf(rng.randf_range(10, 42), (b - a) * 0.4)
		var ly := rng.randf_range(38, 230)
		_ci.rock(Vector2(rng.randf_range(a + rx, b - rx), y + ly), rx, ry, ground.lightened(0.13).lerp(low, ly / 240.0), rng)
	if _sky == "ruins" or _warped:
		# Veins of the void in the rock.
		for i in int((b - a) / 170.0):
			var p := Vector2(rng.randf_range(a + 20, b - 20), y + 26)
			for k in 4:
				var q := Vector2(clampf(p.x + rng.randf_range(-24, 24), a, b), p.y + rng.randf_range(12, 34))
				_ci.draw_line(p, q, Color(0.72, 0.4, 1.0, 0.8 - k * 0.18), 3.5 - k * 0.7)
				p = q
	elif _sky == "pines":
		for i in int((b - a) / 130.0):
			var p := Vector2(rng.randf_range(a + 20, b - 20), y + 18)
			for k in 6:
				var q := Vector2(clampf(p.x + rng.randf_range(-19, 19), a, b), p.y + rng.randf_range(9, 21))
				_ci.draw_line(p, q, Color(0.24, 0.17, 0.11), 6.5 - k)
				p = q
	_crust(a, b, y, edge, rng)


func _crust(a: float, b: float, y: float, edge: Color, rng: RandomNumberGenerator) -> void:
	var x := a
	while x < b - 1.0:
		var w := minf(rng.randf_range(34, 72), b - x)
		if b - x - w < 18.0:
			w = b - x
		var c := edge.darkened(rng.randf_range(0.36, 0.5))
		var h := rng.randf_range(20, 29)
		_ci.draw_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w - 1, y), Vector2(x + w - 3, y + h), Vector2(x + 2, y + h - 2)]),
			PackedColorArray([c.lightened(0.07), c.lightened(0.07), c.darkened(0.2), c.darkened(0.2)]))
		x += w
	_ci.draw_rect(Rect2(a, y, b - a, 4), edge.lightened(0.14))
	_ci.draw_rect(Rect2(a, y + 4, b - a, 2), edge.darkened(0.15))


## A floor with another one below it: a piece of rock that hangs in the air.
func _slab_of_earth(g: Dictionary, a: float, b: float, rng: RandomNumberGenerator) -> void:
	var ground: Color = _theme.ground
	var y: float = g.y
	var h: float = g.thick
	if _kit():
		_kit().slab(a, b, y, h, a > float(g.x0) - 1.0 and a < float(g.x0) + 1.0, b > float(g.x1) - 1.0 and b < float(g.x1) + 1.0)
		return
	var c := ground.lightened(0.06)
	var low := ground.darkened(0.5)
	_ci.grad(Rect2(a, y, b - a, h), c, low)
	for i in int((b - a) / 60.0):
		var rx := minf(rng.randf_range(10, 34), (b - a) * 0.4)
		_ci.rock(Vector2(rng.randf_range(a + rx, b - rx), y + rng.randf_range(h * 0.4, h * 0.8)), rx, rng.randf_range(7, 14), ground.lightened(0.12), rng)
	var x := a
	while x < b - 1.0:
		var w := minf(rng.randf_range(30, 90), b - x)
		_ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y + h - 1), Vector2(x + w, y + h - 1), Vector2(x + w * rng.randf_range(0.3, 0.7), y + h + rng.randf_range(8, 40))]), low)
		x += w
	_crust(a, b, y, _theme.edge, rng)
	_tufts(Vector2(a, y), b - a, rng)


## The path over a tunnel, with earth hanging from its underside.
func _tunnel_roof(a: float, b: float, y: float, rng: RandomNumberGenerator) -> void:
	var ground: Color = _theme.ground
	var low := y + MapGen.SLAB
	if _kit():
		_kit().slab(a, b, y, MapGen.SLAB, false, false)
		return
	_ci.grad(Rect2(a, y, b - a, MapGen.SLAB), ground.darkened(0.05), ground.darkened(0.45))
	var x := a
	while x < b - 1.0:
		var w := minf(rng.randf_range(26, 70), b - x)
		_ci.draw_colored_polygon(PackedVector2Array([Vector2(x, low - 1), Vector2(x + w, low - 1), Vector2(x + w * rng.randf_range(0.3, 0.7), low + rng.randf_range(4, 17))]), ground.darkened(0.45))
		x += w
	_crust(a, b, y, _theme.edge, rng)
	_tufts(Vector2(a, y), b - a, rng)


## Nebelhafen: planks on posts over the water, held by a stone pier at each end.
func _jetty(g: Dictionary, a: float, b: float, deep: float, rng: RandomNumberGenerator) -> void:
	var y: float = g.y
	var wy := y + 78.0
	_ci.grad(Rect2(a, y + 14, b - a, 110), Color(0.05, 0.12, 0.17), Color(0.03, 0.08, 0.12))
	var x := ceilf(a / 160.0) * 160.0
	while x < b - 20.0:
		_ci.draw_rect(Rect2(x, y + 10, 20, 230), WOOD.darkened(0.42))
		_ci.draw_rect(Rect2(x, y + 10, 5, 230), WOOD.darkened(0.1))
		_ci.draw_line(Vector2(x + 18, y + 22), Vector2(minf(x + 130, b), wy), WOOD.darkened(0.55), 7.0)
		x += 160.0
	_water(a, b, wy, deep)
	if _kit():
		_kit().strip("topM", a, b, y, 147.0, _kit()._c(1.0), _kit()._c(1.0))
	else:
		x = a
		while x < b - 1.0:
			var w := minf(rng.randf_range(36, 60), b - x)
			var c := WOOD.lightened(rng.randf_range(0.0, 0.12))
			_ci.draw_rect(Rect2(x, y, w - 2, 17), c)
			_ci.draw_rect(Rect2(x + 5, y + 8, 2, 2), WOOD.darkened(0.6))
			x += w
		_ci.draw_rect(Rect2(a, y, b - a, 3), Color(0.52, 0.6, 0.62))
		_ci.draw_rect(Rect2(a, y + 17, b - a, 8), WOOD.darkened(0.55))
	for px: float in [g.x0, float(g.x1) - 54.0]:
		var pa := maxf(px, a)
		var pb := minf(px + 54.0, b)
		if pb <= pa:
			continue
		var stone := Color(0.24, 0.29, 0.33)
		_ci.grad(Rect2(pa, y, pb - pa, 240), stone, stone.darkened(0.7))
		_ci.draw_rect(Rect2(pa, y + 240, pb - pa, deep - y - 240), stone.darkened(0.7))
		for k in 7:
			_ci.draw_rect(Rect2(pa, y + 26 + k * 30, pb - pa, 2), stone.darkened(0.55))
		_ci.draw_rect(Rect2(pa, y, pb - pa, 5), Color(0.52, 0.6, 0.62))


func _tufts(at: Vector2, width: float, rng: RandomNumberGenerator) -> void:
	var x := at.x + rng.randf_range(2.0, 14.0)
	var end := at.x + width - 6.0
	match _sky:
		"pines":   # meadow
			var col := Color(0.4, 0.6, 0.28)
			while x < end:
				var h := rng.randf_range(7, 20)
				_ci.draw_line(Vector2(x, at.y + 2), Vector2(x + rng.randf_range(-6, 6), at.y - h), col.darkened(rng.randf() * 0.35), 2.2)
				x += rng.randf_range(5, 11)
		"ruins":   # void crystals
			while x < end:
				var h := rng.randf_range(5, 15)
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 3, at.y), Vector2(x + 3, at.y), Vector2(x + 1, at.y - h)]), Color(0.72, 0.5, 1.0, 0.85))
				x += rng.randf_range(20, 66)
		"masts":   # wet boards don't grow anything
			pass
		_:   # dry blades
			var col: Color = Color(0.75, 0.6, 0.35) if _sky == "towers" else Color(_theme.edge).lightened(0.15)
			while x < end:
				var h := rng.randf_range(5, 12)
				_ci.draw_line(Vector2(x, at.y), Vector2(x - 3, at.y - h), col, 2.0)
				_ci.draw_line(Vector2(x + 3, at.y), Vector2(x + 5, at.y - h * 0.8), col, 2.0)
				x += rng.randf_range(22, 80)


# ---------------------------------------------------------------------------
# Platforms
# ---------------------------------------------------------------------------

## What a platform rests on: the top of the platform right below it (when
## they overlap enough), otherwise the ground. INF when there is neither
## within reach, i.e. it floats.
func _support_y(i: int, r: Rect2) -> float:
	var best := INF
	for k in platforms.size():
		if k == i or _groups.get(k, 0) != _groups.get(i, 0) and _groups.has(k):
			continue
		var o: Rect2 = platforms[k]
		if o.position.y <= r.position.y + 30.0:
			continue
		var overlap := minf(o.end.x, r.end.x) - maxf(o.position.x, r.position.x)
		if overlap >= r.size.x * 0.5:
			best = minf(best, o.position.y)
	var gy := MapGen.ground_at(r.get_center().x, r.position.y + 60.0)
	if is_finite(gy) and gy > r.position.y:
		best = minf(best, gy)
	if best - r.end.y > 300.0:
		return INF
	return best


## The body under a platform, in the look of the region. This is what
## makes a platform a roof, a deck, a battlement or a branch.
func _platform_body(i: int, r: Rect2) -> void:
	var kind: String = _kinds[i] if i < _kinds.size() else "plat"
	if kind in ["plank", "crumble_plank", "crumble_island", "stone", "island", "branch", "deck", "shade"]:
		return
	var base := _support_y(i, r)
	if not is_finite(base):
		return
	var seed_v := absi(int(r.position.x * 7.0 + r.position.y * 3.0))
	if _kit():
		_kit().body(r, base, seed_v, is_equal_approx(base, MapGen.floor_at(r.get_center().x, base - 10.0)))
		return
	match _sky:
		"roofs": _house(r, base, seed_v)
		"masts":
			if r.size.x < 190.0:
				_mast(r, base)
			else:
				_hull(r, base, seed_v)
		"towers": _wall(r, base, seed_v)
		"pines": _tree(r, base, seed_v)
		_: _pillars(r, base, seed_v)


## Colors of the act IV copy: everything a shade closer to the void.
func _void(c: Color) -> Color:
	return Color(c.darkened(0.35).lerp(Color(0.2, 0.06, 0.3), 0.45), c.a) if _warped else c


func _house(r: Rect2, base: float, seed_v: int) -> void:
	var a := r.position.x + 14.0
	var w := r.size.x - 28.0
	var y := r.end.y
	var h := base - y
	var beam := _void(BEAM)
	_ci.grad(Rect2(a, y, w, h), _void(Color(0.33, 0.23, 0.22)), _void(Color(0.2, 0.14, 0.16)))
	_ci.draw_rect(Rect2(a, base - 12, w, 12), beam.lightened(0.06))
	var n := maxi(2, int(w / 62.0))
	var bay := (w - 7.0) / n
	for i in n + 1:
		_ci.draw_rect(Rect2(a + i * bay, y, 7, h), beam)
	_ci.draw_rect(Rect2(a, y + h * 0.5 + 10, w, 5), beam)
	for i in n:
		var bx := a + i * bay + 13.0
		var bw := bay - 19.0
		if h > 90.0 and i == seed_v % n:
			# Door
			_ci.grad(Rect2(bx, base - 66, bw, 66), beam.lightened(0.1), beam)
			_ci.draw_rect(Rect2(bx + bw - 8, base - 34, 3, 5), Color(0.8, 0.6, 0.3))
		elif (seed_v + i) % 3 != 0 and h > 62.0:
			var lit := (seed_v / 7 + i) % 4 != 0
			var glass := LAMP_LIGHT if lit else beam.lightened(0.05)
			if lit:
				_ci.glow(Vector2(bx + bw * 0.5, y + 38), bw * 1.4, 50, Color(1.0, 0.5, 0.2, 0.3))
			_ci.grad(Rect2(bx, y + 20, bw, 34), glass, glass.darkened(0.16))
			for k in 3:
				_ci.draw_rect(Rect2(bx + bw * (k + 1) / 4.0 - 1, y + 20, 2, 34), beam)
			_ci.draw_rect(Rect2(bx, y + 36, bw, 2), beam)
		else:
			_ci.draw_line(Vector2(bx, y + h * 0.5 + 8), Vector2(bx + bw, y + 4), beam, 4.0)
	# Shadow of the roof
	_ci.grad(Rect2(a, y, w, 30), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0))
	# Lanterns under the eaves
	for q: float in [r.position.x - 24.0, r.end.x + 24.0]:
		if (seed_v + int(q)) % 3 == 0:
			continue
		var ly := r.position.y + 50.0
		_ci.glow(Vector2(q, ly), 84, 84, Color(1.0, 0.45, 0.15, 0.4))
		_ci.draw_rect(Rect2(q - 1, ly - 24, 2, 16), beam)
		_ci.draw_circle(Vector2(q, ly), 9, Color(1.0, 0.56, 0.24))
		_ci.draw_rect(Rect2(q - 5, ly - 10, 10, 3), beam)
		_ci.draw_rect(Rect2(q - 5, ly + 7, 10, 3), beam)


func _mast(r: Rect2, base: float) -> void:
	var cx := r.get_center().x
	var y := r.end.y
	var wood := _void(Color(0.33, 0.25, 0.2))
	_ci.grad(Rect2(cx - 6, y, 12, base - y), wood, wood.darkened(0.35))
	var rope := Color(0.6, 0.55, 0.45, 0.6)
	_ci.draw_line(Vector2(cx, y + 10), Vector2(r.position.x - 30, base), rope, 2.0)
	_ci.draw_line(Vector2(cx, y + 10), Vector2(r.end.x + 30, base), rope, 2.0)
	# A torn sail
	if base - y > 80.0:
		var l := r.position.x - 22.0
		var e := r.end.x + 22.0
		var sail := _void(Color(0.5, 0.58, 0.6))
		_ci.draw_rect(Rect2(l - 6, y + 18, e - l + 12, 6), wood.darkened(0.2))
		_ci.draw_polygon(PackedVector2Array([Vector2(l, y + 24), Vector2(e, y + 24), Vector2(e - 12, y + 70), Vector2(cx + 18, y + 60), Vector2(cx - 6, y + 76), Vector2(l + 16, y + 62)]),
			PackedColorArray([sail, sail, sail.darkened(0.25), sail.darkened(0.3), sail.darkened(0.25), sail.darkened(0.25)]))


func _hull(r: Rect2, base: float, seed_v: int) -> void:
	var a := r.position.x
	var e := r.end.x
	var y := r.position.y + 6.0
	var c := _void(Color(0.23, 0.185, 0.18))
	var d := c.darkened(0.4)
	_ci.draw_polygon(PackedVector2Array([Vector2(a - 22, y), Vector2(e + 34, y), Vector2(e + 18, y + 42), Vector2(e - 30, base), Vector2(a + 26, base), Vector2(a - 8, y + 56)]),
		PackedColorArray([c, c, c, d, d, c]))
	for k in range(1, 6):
		var t := k / 6.0
		_ci.draw_line(Vector2(lerpf(a - 18, a + 24, t), lerpf(y + 8, base, t)), Vector2(lerpf(e + 26, e - 28, t), lerpf(y + 8, base, t)), d, 2.0)
	_ci.draw_line(Vector2(a - 18, y + 20), Vector2(e + 26, y + 20), _void(Color(0.62, 0.45, 0.25)), 4.0)
	var q := a + 34.0
	var i := 0
	while q < e - 30.0:
		var lit := (seed_v + i) % 3 != 0
		if lit:
			_ci.glow(Vector2(q, y + 46), 34, 34, Color(1.0, 0.65, 0.3, 0.35))
		_ci.draw_circle(Vector2(q, y + 46), 10, d.darkened(0.4))
		_ci.draw_circle(Vector2(q, y + 46), 7, Color(1, 0.8, 0.45) if lit else Color(0.1, 0.16, 0.2))
		q += 62.0
		i += 1
	# Rail behind the deck
	q = a - 12.0
	var rail := _void(Color(0.32, 0.25, 0.21))
	while q < e + 20.0:
		_ci.draw_rect(Rect2(q, y - 28, 4, 24), rail)
		q += 38.0
	_ci.draw_rect(Rect2(a - 18, y - 30, r.size.x + 42, 4), rail.lightened(0.1))


func _wall(r: Rect2, base: float, seed_v: int) -> void:
	var a := r.position.x + 6.0
	var w := r.size.x - 12.0
	var y := r.end.y
	var h := base - y
	var lit := _void(Color(0.56, 0.39, 0.24))
	var low := _void(Color(0.36, 0.23, 0.15))
	_ci.grad(Rect2(a, y, w, h), lit, low)
	# Courses of blocks, every second row shifted
	var row := 0
	var by := y + 24.0
	while by < base - 6.0:
		_ci.draw_rect(Rect2(a, by, w, 2), low.darkened(0.25))
		var bx := a + (24.0 if row % 2 == 0 else 50.0)
		while bx < a + w - 8.0:
			_ci.draw_rect(Rect2(bx, by - 22, 2, 22), low.darkened(0.2))
			bx += 52.0
		by += 24.0
		row += 1
	var cx := r.get_center().x
	if h > 90.0 and r.size.x > 150.0:
		var dark := low.darkened(0.65)
		_ci.draw_circle(Vector2(cx, base - 68), 34, lit.lightened(0.1))
		_ci.draw_rect(Rect2(cx - 34, base - 68, 68, 68), lit.lightened(0.1))
		_ci.draw_circle(Vector2(cx, base - 68), 26, dark)
		_ci.grad(Rect2(cx - 26, base - 68, 52, 68), dark, low.darkened(0.35))
		_ci.draw_circle(Vector2(cx, base - 106), 7, Color(0.98, 0.78, 0.35))
	# Cloth banner with the sun
	if w > 170.0 and h > 80.0:
		var bx2 := a + 18.0 if seed_v % 2 == 0 else a + w - 50.0
		var red := _void(Color(0.74, 0.2, 0.15))
		_ci.draw_polygon(PackedVector2Array([Vector2(bx2, y + 6), Vector2(bx2 + 32, y + 6), Vector2(bx2 + 32, y + 66), Vector2(bx2 + 16, y + 78), Vector2(bx2, y + 66)]),
			PackedColorArray([red.darkened(0.25), red.darkened(0.25), red, red, red]))
		_ci.draw_circle(Vector2(bx2 + 16, y + 34), 8, Color(0.98, 0.78, 0.35))
	_ci.grad(Rect2(a, y, w, 26), Color(0.1, 0.03, 0, 0.45), Color(0.1, 0.03, 0, 0))


func _tree(r: Rect2, base: float, seed_v: int) -> void:
	var tx := r.position.x + r.size.x * (0.35 + 0.3 * float(seed_v % 5) / 4.0)
	var y := r.position.y + 8.0
	var bark := _void(BARK)
	var d := bark.darkened(0.3)
	var root := 34.0 if is_equal_approx(base, MapGen.floor_at(tx, base - 10.0)) else 6.0
	var knee := maxf(base - 30.0, y + 20.0)
	_ci.draw_polygon(PackedVector2Array([Vector2(tx - 24, y), Vector2(tx + 24, y), Vector2(tx + 27, knee), Vector2(tx - 27, knee)]), PackedColorArray([d, d, bark, bark]))
	_ci.draw_polygon(PackedVector2Array([Vector2(tx - 27, knee), Vector2(tx + 27, knee), Vector2(tx + 27 + root, base + 2), Vector2(tx - 27 - root, base + 2)]), PackedColorArray([bark, bark, d, d]))
	for k in 5:
		_ci.draw_line(Vector2(tx - 18 + k * 9, y + 26), Vector2(tx - 22 + k * 11, base - 6), d if k % 2 == 0 else bark.lightened(0.09), 2.5)
	if seed_v % 3 == 0 and base - y > 80.0:
		_ci.draw_circle(Vector2(tx, y + 62), 10, d.darkened(0.4))
		_ci.draw_circle(Vector2(tx, y + 62), 6, Color(0.03, 0.03, 0.03))
	# The branch swells toward the trunk
	var l := r.position.x
	var e := r.end.x
	_ci.draw_colored_polygon(PackedVector2Array([Vector2(l + 4, y), Vector2(e - 4, y), Vector2(e - 10, y + 12), Vector2(tx + 24, y + 36), Vector2(tx - 24, y + 36), Vector2(l + 10, y + 12)]), bark.lightened(0.05))


func _pillars(r: Rect2, base: float, seed_v: int) -> void:
	var y := r.end.y
	var h := base - y
	var cw := minf(58.0, r.size.x * 0.36)
	var c := Color(0.3, 0.25, 0.42)
	var d := Color(0.13, 0.1, 0.22)
	for cx: float in [r.position.x + 24.0, r.end.x - 24.0 - cw]:
		_ci.grad(Rect2(cx, y, cw, h), c, d)
		for k in 3:
			_ci.draw_rect(Rect2(cx + cw * (k + 1) / 4.0, y + 12, 3, h - 26), d.lightened(0.05))
		_ci.grad(Rect2(cx + cw - 5, y, 5, h), Color(0.62, 0.42, 0.95, 0.75), Color(0.4, 0.2, 0.7, 0.2))
		_ci.draw_rect(Rect2(cx - 7, y, cw + 14, 12), c.lightened(0.1))
		_ci.draw_rect(Rect2(cx - 7, base - 14, cw + 14, 14), d.lightened(0.12))
	# A sign of the first order burns on the wall between them
	if r.size.x > 170.0 and h > 80.0 and seed_v % 2 == 0:
		var m := Vector2(r.get_center().x, y + h * 0.5)
		_ci.glow(m, 60, 60, Color(0.7, 0.4, 1.0, 0.4))
		_ci.draw_arc(m, 15, 0, TAU, 13, Color(0.85, 0.65, 1.0, 0.9), 3.0)
		_ci.draw_line(m + Vector2(0, -23), m + Vector2(0, 23), Color(0.85, 0.65, 1.0, 0.9), 3.0)


## The part one stands on.
func _platform(i: int, r: Rect2, rng: RandomNumberGenerator) -> void:
	var kind: String = _kinds[i] if i < _kinds.size() else "plat"
	if kind.begins_with("crumble"):
		return   # draws itself (crumble_platform.gd)
	var ground: Color = _theme.ground
	var edge: Color = _theme.edge
	if _kit() and kind != "shade":
		_kit().platform(r, kind, kind in ["island", "stone"] or (kind not in ["plank", "branch", "deck"] and not is_finite(_support_y(i, r))))
		return
	match kind:
		"plank":
			_plank(r)
			return
		"branch":
			_moss(r, rng)
			return
		"deck":
			_deck(r)
			return
		"shade":
			_shade(r, _support_y(i, r))
			return
	if kind in ["island", "stone"] or not is_finite(_support_y(i, r)):
		_floating(r, ground, edge, rng)
		return
	match _sky:
		"roofs": _roof(r)
		"masts": _deck(r)
		"towers": _battlement(r)
		"pines": _moss(r, rng)
		_: _slab(r, ground, edge, rng)


## A cloth on poles (places/black_sun.gd: shade).
func _shade(r: Rect2, base: float) -> void:
	var wood := Color(0.4, 0.28, 0.2)
	if is_finite(base):
		for px: float in [r.position.x + 12.0, r.end.x - 20.0]:
			_ci.grad(Rect2(px, r.position.y, 8, base - r.position.y), wood, wood.darkened(0.4))
	var n := maxi(3, int(r.size.x / 42.0))
	var w := r.size.x / n
	for k in n:
		var c := Color(0.72, 0.3, 0.26) if k % 2 == 0 else Color(0.86, 0.7, 0.48)
		_ci.grad(Rect2(r.position.x + k * w, r.position.y, w + 0.5, 20), c, c.darkened(0.25))
		_ci.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + k * w, r.position.y + 20), Vector2(r.position.x + (k + 1) * w, r.position.y + 20), Vector2(r.position.x + (k + 0.5) * w, r.position.y + 36)]), c.darkened(0.3))
	_ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(1.0, 0.9, 0.7))


func _plank(r: Rect2) -> void:
	var wood := Color(0.36, 0.26, 0.17)
	_ci.grad(r, wood.lightened(0.06), wood.darkened(0.25))
	_ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), wood.lightened(0.3))
	var x := r.position.x + 22.0
	while x < r.end.x - 6.0:
		_ci.draw_rect(Rect2(x, r.position.y + 4, 2, r.size.y - 4), wood.darkened(0.45))
		x += 22.0
	for ex: float in [r.position.x + 4.0, r.end.x - 4.0]:
		_ci.draw_rect(Rect2(ex - 2, r.position.y - 26, 3, 26), Color(0.55, 0.5, 0.4))


func _floating(r: Rect2, ground: Color, edge: Color, rng: RandomNumberGenerator) -> void:
	var c := ground.lightened(0.2)
	var low := ground.darkened(0.45)
	var a := r.position.x
	var y := r.position.y
	var w := r.size.x
	_ci.draw_polygon(PackedVector2Array([Vector2(a, y), Vector2(r.end.x, y), Vector2(r.end.x - w * 0.08, y + 24), Vector2(r.end.x - w * 0.3, y + 50 + w * 0.12),
		Vector2(a + w * 0.42, y + 66 + w * 0.16), Vector2(a + w * 0.15, y + 40)]), PackedColorArray([c, c, c.darkened(0.2), low, low, c.darkened(0.3)]))
	for k in int(w / 40.0):
		_ci.rock(Vector2(a + w * rng.randf_range(0.2, 0.8), y + rng.randf_range(20, 44)), rng.randf_range(8, 18), rng.randf_range(5, 9), c.darkened(0.12), rng)
	if _sky == "ruins" or _warped:
		_ci.glow(Vector2(a + w * 0.45, y + 70 + w * 0.12), 60, 44, Color(0.7, 0.4, 1.0, 0.45))
	_ci.draw_rect(Rect2(a, y, w, 9), edge.darkened(0.25))
	_ci.draw_rect(Rect2(a, y, w, 4), edge.lightened(0.2))
	if _sky == "pines":
		_hanging_moss(r, rng)
	_tufts(r.position, w, rng)


func _roof(r: Rect2) -> void:
	var l := r.position.x - 20.0
	var e := r.end.x + 20.0
	var y := r.position.y
	var c := _void(Color(0.21, 0.145, 0.21))
	_ci.draw_colored_polygon(PackedVector2Array([Vector2(l + 14, y), Vector2(e - 14, y), Vector2(e + 6, y + 22), Vector2(e + 13, y + 17), Vector2(e + 2, y + 31),
		Vector2(l - 2, y + 31), Vector2(l - 13, y + 17), Vector2(l - 6, y + 22)]), c)
	var mid := (l + e) * 0.5
	var x := l + 18.0
	while x < e - 14.0:
		var fx := x + (x - mid) * 0.05
		_ci.draw_line(Vector2(x, y + 4), Vector2(fx, y + 28), c.lightened(0.13), 5.0)
		_ci.draw_circle(Vector2(fx, y + 28), 4, c.lightened(0.22))
		x += 13.0
	_ci.draw_rect(Rect2(l + 14, y, e - l - 28, 5), _void(Color(0.62, 0.44, 0.42)) if not _warped else Color(_theme.edge))


func _deck(r: Rect2) -> void:
	var wood := _void(Color(0.4, 0.31, 0.24))
	var ship := r.size.x >= 190.0
	var l := r.position.x - (20.0 if ship else 4.0)
	var w := r.size.x + (50.0 if ship else 8.0)
	_ci.grad(Rect2(l, r.position.y, w, 13), wood, wood.darkened(0.3))
	_ci.draw_rect(Rect2(l, r.position.y, w, 3), Color(0.76, 0.69, 0.56) if not _warped else Color(_theme.edge))
	var x := l + 26.0
	while x < l + w - 8.0:
		_ci.draw_rect(Rect2(x, r.position.y + 3, 2, 10), wood.darkened(0.5))
		x += 34.0
	if not ship:
		# Basket of the crow's nest
		_ci.draw_polygon(PackedVector2Array([Vector2(l + 6, r.position.y + 13), Vector2(l + w - 6, r.position.y + 13), Vector2(l + w - 18, r.end.y + 10), Vector2(l + 18, r.end.y + 10)]),
			PackedColorArray([wood.darkened(0.2), wood.darkened(0.2), wood.darkened(0.45), wood.darkened(0.45)]))


func _battlement(r: Rect2) -> void:
	var c := _void(Color(0.62, 0.44, 0.27))
	_ci.grad(r, c, c.darkened(0.3))
	_ci.draw_rect(Rect2(r.position.x - 5, r.end.y - 7, r.size.x + 10, 9), c.darkened(0.12))
	_ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), c.lightened(0.35) if not _warped else Color(_theme.edge))
	var x := r.position.x
	while x < r.end.x - 20.0:
		_ci.grad(Rect2(x, r.position.y - 13, 22, 13), c.lightened(0.12), c.darkened(0.08))
		x += 44.0


func _moss(r: Rect2, rng: RandomNumberGenerator) -> void:
	var y := r.position.y
	var g := _void(Color(0.27, 0.45, 0.2))
	var x := r.position.x - 4.0
	while x < r.end.x + 4.0:
		_ci.draw_circle(Vector2(x, y + 6), rng.randf_range(5, 9), g)
		x += 9.0
	_hanging_moss(r, rng)
	_ci.draw_rect(Rect2(r.position.x - 6, y, r.size.x + 12, 4), _void(Color(0.6, 0.76, 0.36)) if not _warped else Color(_theme.edge))


func _hanging_moss(r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := r.position.x + 4.0
	while x < r.end.x - 2.0:
		_ci.draw_line(Vector2(x, r.position.y + 8), Vector2(x + 2, r.position.y + rng.randf_range(22, 54)), Color(0.26, 0.43, 0.2), 2.5)
		x += rng.randf_range(12, 26)


func _slab(r: Rect2, ground: Color, edge: Color, rng: RandomNumberGenerator) -> void:
	var c := ground.lightened(0.24)
	_ci.grad(Rect2(r.position, r.size + Vector2(0, 6)), c, c.darkened(0.45))
	_ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), edge.lightened(0.22))
	var x := r.position.x + 50.0
	while x < r.end.x - 20.0:
		_ci.draw_rect(Rect2(x, r.position.y + 4, 2, r.size.y), c.darkened(0.5))
		x += 56.0
	_tufts(r.position, r.size.x, rng)


## One background prop per theme, standing at `p` on the ground.
func _prop(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, edge: Color) -> void:
	if _kit():
		_kit().prop(p, rng)
		return
	var dark := ground.darkened(0.35)
	var pick := rng.randi() % 6
	if pick >= 3:
		_prop_extra(sky, p, rng, ground, edge, pick)
		return
	match sky:
		"roofs":   # Ascheheim: lanterns, broken fences, ash piles
			if pick == 0:
				_ci.draw_rect(Rect2(p.x - 3, p.y - 120, 6, 120), dark)
				_ci.draw_rect(Rect2(p.x - 3, p.y - 120, 34, 5), dark)
				_ci.glow(Vector2(p.x + 28, p.y - 96), 68.0, 68.0, Color(1.0, 0.55, 0.25, 0.4))
				_ci.draw_rect(Rect2(p.x + 19, p.y - 110, 18, 24), Color(0.95, 0.45, 0.2))
				_ci.draw_rect(Rect2(p.x + 19, p.y - 112, 18, 4), dark)
			elif pick == 1:
				for i in 5:
					var h := rng.randf_range(30.0, 50.0)
					_ci.draw_rect(Rect2(p.x + i * 16, p.y - h, 8, h), dark)
				_ci.draw_line(Vector2(p.x - 4, p.y - 30), Vector2(p.x + 76, p.y - 24), dark, 4.0)
			else:
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 40, p.y), Vector2(p.x, p.y - 22), Vector2(p.x + 40, p.y)]), Color(0.3, 0.27, 0.27))
				_ci.draw_circle(Vector2(p.x + 6, p.y - 8), 3.0, Color(1.0, 0.5, 0.2, 0.8))
		"masts":   # Nebelhafen: crates, barrels, bollards with rope
			if pick == 0:
				_ci.draw_rect(Rect2(p.x, p.y - 44, 44, 44), Color(0.35, 0.25, 0.16))
				_ci.draw_rect(Rect2(p.x + 4, p.y - 40, 36, 36), Color(0.42, 0.3, 0.19))
				_ci.draw_line(Vector2(p.x + 4, p.y - 40), Vector2(p.x + 40, p.y - 4), Color(0.3, 0.2, 0.12), 3.0)
				if rng.randf() < 0.5:
					_ci.draw_rect(Rect2(p.x + 10, p.y - 74, 30, 30), Color(0.38, 0.27, 0.17))
			elif pick == 1:
				for i in 2:
					var bx := p.x + i * 34
					_ci.draw_rect(Rect2(bx, p.y - 40, 28, 40), Color(0.3, 0.2, 0.14))
					_ci.draw_rect(Rect2(bx, p.y - 32, 28, 4), Color(0.2, 0.2, 0.22))
					_ci.draw_rect(Rect2(bx, p.y - 12, 28, 4), Color(0.2, 0.2, 0.22))
			else:
				_ci.draw_rect(Rect2(p.x - 8, p.y - 30, 16, 30), Color(0.2, 0.22, 0.25))
				_ci.draw_rect(Rect2(p.x - 11, p.y - 34, 22, 6), Color(0.25, 0.27, 0.3))
				_ci.draw_arc(Vector2(p.x + 50, p.y - 26), 50.0, PI * 0.15, PI * 0.85, 10, Color(0.55, 0.5, 0.4), 2.0)
		"towers":   # Sonnenfeste: urns, banners, sandstone blocks
			if pick == 0:
				_ci.draw_circle(Vector2(p.x, p.y - 22), 20.0, Color(0.6, 0.35, 0.2))
				_ci.draw_rect(Rect2(p.x - 8, p.y - 52, 16, 14), Color(0.55, 0.32, 0.18))
				_ci.draw_line(Vector2(p.x - 18, p.y - 24), Vector2(p.x + 18, p.y - 24), Color(0.85, 0.65, 0.3), 3.0)
			elif pick == 1:
				_ci.draw_rect(Rect2(p.x - 3, p.y - 150, 6, 150), Color(0.4, 0.28, 0.18))
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x + 3, p.y - 148), Vector2(p.x + 43, p.y - 148), Vector2(p.x + 43, p.y - 80), Vector2(p.x + 23, p.y - 92), Vector2(p.x + 3, p.y - 80)]), Color(0.75, 0.2, 0.15))
				_ci.draw_circle(Vector2(p.x + 23, p.y - 122), 8.0, Color(0.95, 0.75, 0.3))
			else:
				_ci.draw_rect(Rect2(p.x, p.y - 36, 70, 36), Color(0.55, 0.4, 0.25))
				_ci.draw_rect(Rect2(p.x + 14, p.y - 62, 44, 26), Color(0.6, 0.45, 0.28))
				_ci.draw_line(Vector2(p.x + 35, p.y - 36), Vector2(p.x + 35, p.y), Color(0.45, 0.32, 0.2), 2.0)
		"pines":   # Waldtempel: stone lanterns, bamboo, ferns
			if pick == 0:
				var st := Color(0.4, 0.42, 0.38)
				_ci.draw_rect(Rect2(p.x - 6, p.y - 40, 12, 40), st)
				_ci.draw_rect(Rect2(p.x - 16, p.y - 50, 32, 10), st)
				_ci.draw_rect(Rect2(p.x - 12, p.y - 70, 24, 20), st.darkened(0.2))
				_ci.draw_rect(Rect2(p.x - 6, p.y - 66, 12, 12), Color(1.0, 0.8, 0.4))
				_ci.glow(Vector2(p.x, p.y - 60), 57.0, 57.0, Color(1.0, 0.8, 0.4, 0.4))
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 22, p.y - 70), Vector2(p.x, p.y - 88), Vector2(p.x + 22, p.y - 70)]), st)
			elif pick == 1:
				for i in 3:
					var bx := p.x + i * 14.0
					var h := rng.randf_range(120.0, 190.0)
					_ci.draw_line(Vector2(bx, p.y), Vector2(bx + 6, p.y - h), Color(0.3, 0.5, 0.28), 5.0)
					for k in range(30, int(h), 36):
						_ci.draw_line(Vector2(bx + k * 0.05 - 3, p.y - k), Vector2(bx + k * 0.05 + 4, p.y - k), Color(0.2, 0.35, 0.2), 2.0)
					_ci.draw_line(Vector2(bx + 6, p.y - h), Vector2(bx + 22, p.y - h + 10), Color(0.35, 0.6, 0.3), 3.0)
			else:
				for i in 5:
					var ang := -PI * 0.5 + (i - 2) * 0.35
					_ci.draw_line(Vector2(p.x, p.y), Vector2(p.x, p.y) + Vector2(cos(ang), sin(ang)) * 34.0, Color(0.25, 0.45, 0.25), 3.0)
		_:   # Himmelsriss: floating rubble, broken columns, void crystals
			if pick == 0:
				var st := Color(0.28, 0.24, 0.36)
				_ci.draw_rect(Rect2(p.x - 14, p.y - 90, 28, 90), st)
				_ci.draw_rect(Rect2(p.x - 20, p.y - 8, 40, 8), st.lightened(0.1))
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 14, p.y - 90), Vector2(p.x + 14, p.y - 90), Vector2(p.x + 14, p.y - 104), Vector2(p.x - 2, p.y - 96)]), st)
				_ci.draw_rect(Rect2(p.x + 26, p.y - 140 - rng.randf_range(0, 40), 22, 16), st)
			elif pick == 1:
				for i in 3:
					var h := rng.randf_range(24.0, 60.0)
					var cx := p.x + i * 18.0
					_ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - 8, p.y), Vector2(cx + 8, p.y), Vector2(cx + 2, p.y - h)]), Color(0.6, 0.35, 0.95, 0.85))
				_ci.glow(Vector2(p.x + 18, p.y - 20), 78.0, 78.0, Color(0.6, 0.3, 1.0, 0.4))
			else:
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 30, p.y), Vector2(p.x - 10, p.y - 18), Vector2(p.x + 22, p.y - 12), Vector2(p.x + 34, p.y)]), Color(0.22, 0.18, 0.3))


## More props per region (variants 3-5).
func _prop_extra(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, edge: Color, pick: int) -> void:
	var dark := ground.darkened(0.35)
	match sky:
		"roofs":   # cart wheel, well, hanging laundry line
			if pick == 3:
				_ci.draw_arc(Vector2(p.x, p.y - 26), 24.0, 0, TAU, 14, dark, 4.0)
				for i in 4:
					var a := i * PI / 4.0
					_ci.draw_line(Vector2(p.x, p.y - 26) - Vector2(cos(a), sin(a)) * 22.0, Vector2(p.x, p.y - 26) + Vector2(cos(a), sin(a)) * 22.0, dark, 2.0)
			elif pick == 4:
				_ci.draw_rect(Rect2(p.x - 24, p.y - 30, 48, 30), Color(0.3, 0.27, 0.28))
				_ci.draw_rect(Rect2(p.x - 28, p.y - 34, 56, 6), Color(0.36, 0.32, 0.33))
				_ci.draw_rect(Rect2(p.x - 22, p.y - 84, 4, 50), dark)
				_ci.draw_rect(Rect2(p.x + 18, p.y - 84, 4, 50), dark)
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 32, p.y - 82), Vector2(p.x, p.y - 104), Vector2(p.x + 32, p.y - 82)]), dark)
			else:
				_ci.draw_rect(Rect2(p.x, p.y - 110, 4, 110), dark)
				_ci.draw_rect(Rect2(p.x + 120, p.y - 110, 4, 110), dark)
				_ci.draw_line(Vector2(p.x + 2, p.y - 104), Vector2(p.x + 122, p.y - 104), dark, 2.0)
				for i in 3:
					var cx := p.x + 20 + i * 34
					_ci.draw_rect(Rect2(cx, p.y - 104, 22, 30 + rng.randf_range(0, 12)), [Color(0.55, 0.25, 0.22), Color(0.4, 0.38, 0.5), Color(0.6, 0.55, 0.42)][i])
		"masts":   # anchor, fishing net, lamp post
			if pick == 3:
				var c := Color(0.25, 0.27, 0.3)
				_ci.draw_rect(Rect2(p.x - 3, p.y - 60, 6, 56), c)
				_ci.draw_rect(Rect2(p.x - 16, p.y - 56, 32, 5), c)
				_ci.draw_arc(Vector2(p.x, p.y - 22), 20.0, 0.2, PI - 0.2, 10, c, 5.0)
			elif pick == 4:
				for i in 6:
					_ci.draw_line(Vector2(p.x + i * 14, p.y - 70), Vector2(p.x + i * 14 + 10, p.y), Color(0.5, 0.48, 0.4, 0.7), 1.5)
				for j in 4:
					_ci.draw_line(Vector2(p.x, p.y - 70 + j * 18), Vector2(p.x + 80, p.y - 64 + j * 18), Color(0.5, 0.48, 0.4, 0.7), 1.5)
				_ci.draw_rect(Rect2(p.x - 3, p.y - 76, 6, 76), Color(0.35, 0.25, 0.16))
			else:
				_ci.draw_rect(Rect2(p.x - 3, p.y - 140, 6, 140), Color(0.2, 0.22, 0.25))
				_ci.draw_rect(Rect2(p.x - 10, p.y - 156, 20, 18), Color(0.95, 0.85, 0.55))
				_ci.glow(Vector2(p.x, p.y - 147), 88.0, 88.0, Color(1.0, 0.9, 0.6, 0.4))
		"towers":   # cactus-like palm, weapon rack, sand dune
			if pick == 3:
				_ci.draw_rect(Rect2(p.x - 5, p.y - 130, 10, 130), Color(0.45, 0.32, 0.2))
				for i in 5:
					var a := -PI + i * PI / 4.0
					_ci.draw_line(Vector2(p.x, p.y - 130), Vector2(p.x, p.y - 130) + Vector2(cos(a), sin(a) * 0.5 + 0.35) * 46.0, Color(0.35, 0.5, 0.25), 6.0)
			elif pick == 4:
				_ci.draw_rect(Rect2(p.x, p.y - 60, 70, 6), Color(0.4, 0.28, 0.18))
				_ci.draw_rect(Rect2(p.x, p.y - 60, 6, 60), Color(0.4, 0.28, 0.18))
				_ci.draw_rect(Rect2(p.x + 64, p.y - 60, 6, 60), Color(0.4, 0.28, 0.18))
				for i in 3:
					_ci.draw_line(Vector2(p.x + 16 + i * 18, p.y - 2), Vector2(p.x + 20 + i * 18, p.y - 86), Color(0.7, 0.7, 0.72), 3.0)
			else:
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 90, p.y), Vector2(p.x - 20, p.y - 26), Vector2(p.x + 40, p.y - 18), Vector2(p.x + 100, p.y)]), Color(0.62, 0.45, 0.25))
		"pines":   # torii gate, mushrooms, prayer flags
			if pick == 3:
				var red := Color(0.7, 0.18, 0.14)
				_ci.draw_rect(Rect2(p.x, p.y - 140, 10, 140), red)
				_ci.draw_rect(Rect2(p.x + 90, p.y - 140, 10, 140), red)
				_ci.draw_rect(Rect2(p.x - 14, p.y - 150, 128, 12), red)
				_ci.draw_rect(Rect2(p.x - 4, p.y - 118, 108, 8), red)
				_ci.draw_rect(Rect2(p.x - 18, p.y - 156, 136, 6), Color(0.15, 0.12, 0.12))
			elif pick == 4:
				for i in 3:
					var mx := p.x + i * 16
					var h := 10.0 + i * 6.0
					_ci.draw_rect(Rect2(mx - 2, p.y - h, 4, h), Color(0.85, 0.82, 0.7))
					_ci.draw_circle(Vector2(mx, p.y - h), 8.0 + i * 2.0, Color(0.75, 0.25, 0.2))
			else:
				_ci.draw_line(Vector2(p.x, p.y - 90), Vector2(p.x + 150, p.y - 70), Color(0.3, 0.25, 0.2), 1.5)
				for i in 6:
					var fx := p.x + 10 + i * 23
					var fy := p.y - 89 + i * 3.2
					_ci.draw_colored_polygon(PackedVector2Array([Vector2(fx, fy), Vector2(fx + 14, fy), Vector2(fx + 7, fy + 18)]), [Color(0.8, 0.2, 0.2), Color(0.9, 0.8, 0.3), Color(0.3, 0.6, 0.4), Color(0.3, 0.4, 0.8), Color(0.95, 0.95, 0.9), Color(0.8, 0.2, 0.2)][i])
		_:   # rift: floating rock, void-crack, chained stone
			if pick == 3:
				var y := p.y - 120.0 - rng.randf_range(0, 80)
				_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 40, y), Vector2(p.x + 40, y), Vector2(p.x + 20, y + 30), Vector2(p.x - 6, y + 46), Vector2(p.x - 30, y + 24)]), Color(0.24, 0.2, 0.32))
				_ci.draw_rect(Rect2(p.x - 40, y - 4, 80, 6), edge.darkened(0.2))
			elif pick == 4:
				_ci.draw_line(Vector2(p.x, p.y), Vector2(p.x + 14, p.y - 60), Color(0.75, 0.45, 1.0, 0.8), 3.0)
				_ci.draw_line(Vector2(p.x + 14, p.y - 60), Vector2(p.x + 4, p.y - 110), Color(0.75, 0.45, 1.0, 0.6), 2.0)
				_ci.glow(Vector2(p.x + 8, p.y - 60), 68.0, 68.0, Color(0.6, 0.3, 1.0, 0.4))
			else:
				_ci.draw_rect(Rect2(p.x - 18, p.y - 36, 36, 36), Color(0.26, 0.22, 0.34))
				for i in 2:
					_ci.draw_line(Vector2(p.x - 14 + i * 28, p.y - 36), Vector2(p.x - 30 + i * 60, p.y - 160), Color(0.45, 0.42, 0.5), 2.0)


## Large background structure per region, darker than the props.
func _structure(sky: String, p: Vector2, rng: RandomNumberGenerator, ground: Color, _edge: Color) -> void:
	if _kit():
		_kit().structure(p, rng)
		return
	var c := ground.lightened(0.06)
	var c2 := ground.darkened(0.15)
	match sky:
		"roofs":   # burnt house facade
			_ci.draw_rect(Rect2(p.x, p.y - 150, 170, 150), c)
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 20, p.y - 150), Vector2(p.x + 85, p.y - 215), Vector2(p.x + 190, p.y - 150)]), c2)
			_ci.draw_rect(Rect2(p.x + 22, p.y - 120, 30, 34), Color(1.0, 0.6, 0.25, 0.55))
			_ci.draw_rect(Rect2(p.x + 112, p.y - 120, 30, 34), c2)
			_ci.draw_rect(Rect2(p.x + 66, p.y - 62, 36, 62), c2)
		"masts":   # beached boat hull
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x, p.y - 70), Vector2(p.x + 260, p.y - 70), Vector2(p.x + 220, p.y), Vector2(p.x + 30, p.y)]), c)
			_ci.draw_rect(Rect2(p.x + 120, p.y - 230, 8, 160), c2)
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x + 128, p.y - 225), Vector2(p.x + 210, p.y - 110), Vector2(p.x + 128, p.y - 100)]), Color(0.75, 0.75, 0.7, 0.35))
			for i in 5:
				_ci.draw_rect(Rect2(p.x + 30 + i * 44, p.y - 60, 4, 50), c2)
		"towers":   # sandstone wall with arch
			_ci.draw_rect(Rect2(p.x, p.y - 170, 230, 170), c)
			for i in 5:
				_ci.draw_rect(Rect2(p.x + i * 48, p.y - 190, 30, 20), c)
			_ci.draw_rect(Rect2(p.x + 85, p.y - 110, 60, 110), c2)
			_ci.draw_circle(Vector2(p.x + 115, p.y - 110), 30.0, c2)
		"pines":   # small shrine
			_ci.draw_rect(Rect2(p.x + 20, p.y - 110, 150, 110), c)
			_ci.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 10, p.y - 105), Vector2(p.x + 95, p.y - 165), Vector2(p.x + 200, p.y - 105)]), c2)
			_ci.draw_rect(Rect2(p.x + 75, p.y - 70, 40, 70), Color(0.9, 0.7, 0.35, 0.35))
		_:   # broken arch of the sky temple
			_ci.draw_rect(Rect2(p.x, p.y - 200, 34, 200), c)
			_ci.draw_rect(Rect2(p.x + 170, p.y - 140, 34, 140), c)
			_ci.draw_arc(Vector2(p.x + 102, p.y - 200), 85.0, PI, PI * 1.65, 12, c, 30.0)
			_ci.draw_rect(Rect2(p.x + 190, p.y - 260 - rng.randf_range(0, 40), 40, 26), c2)
