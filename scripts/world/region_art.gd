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
const WOOD := Color(0.27, 0.21, 0.18)
const BARK := Color(0.25, 0.18, 0.13)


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


## The rendered parts of the region in use.
func _kit() -> FotoRegion:
	if not _kit_of.has(_sky):
		_kit_of[_sky] = FotoKit.make(_ci, _sky, _warped)
	_kit_of[_sky].b = _ci
	return _kit_of[_sky]


# ---------------------------------------------------------------------------
# The two layers of a chunk
# ---------------------------------------------------------------------------

## Structures and props far and near, then the bodies under the platforms.
func draw_back(b: MeshBrush, idx: int, x0: float, x1: float) -> void:
	_ci = b
	var rng := _rng(idx, 5)
	if _layered:
		for s: Dictionary in _spots:
			if s.x >= x0 and s.x < x1:
				_use(s.x, s.y)
				rng.seed = s.seed
				if s.big:
					_kit().structure(Vector2(s.x, s.y), rng)
				else:
					_kit().prop(Vector2(s.x, s.y), rng)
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
				_kit().structure(sp, rng)
				b.draw_set_transform(Vector2.ZERO)
			else:
				_kit().structure(sp, rng)
	var x := maxf(x0, 120.0) + rng.randf_range(0.0, 200.0)
	while x < minf(x1, _length - 100.0):
		# Props stand on real ground, never over a pit or across a step.
		var gy := MapGen.ground_at(x)
		if is_finite(gy) and is_equal_approx(gy, MapGen.floor_at(x + 80.0)) and is_equal_approx(gy, MapGen.floor_at(x - 40.0)) \
				and not MapGen.hollow_at(x + 40.0) and not MapGen.hollow_at(x) and MapGen.place_at(x, 90.0).is_empty():
			_kit().prop(Vector2(x, gy), rng)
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
			_platform(i, pr)
		else:
			_platform_body(i, pr)


func draw_front(b: MeshBrush, idx: int, x0: float, x1: float) -> void:
	_ci = b
	if _layered:
		for p: Dictionary in MapGen.current.pools:
			if p.x1 > x0 and p.x0 < x1:
				_use(p.x0, p.y)
				_pool(p, maxf(p.x0, x0), minf(p.x1, x1))
		for o: Dictionary in MapGen.current.blocks:
			_use(o.rect.position.x, o.rect.get_center().y)
			FotoRooms.solid(_ci, o.rect, o.look, x0, x1)
	else:
		_pits(x0, x1)
	for g: Dictionary in _ground:
		if g.x1 > x0 and g.x0 < x1:
			_use(maxf(g.x0, x0), g.y)
			_ground_piece(g, x0, x1)
	for f: Dictionary in MapGen.current.get("forks", []):
		for s: Vector2 in f.slabs:
			if s.y > x0 and s.x < x1:
				_kit().slab(maxf(s.x, x0), minf(s.y, x1), f.y, MapGen.SLAB, false, false)
	for i in platforms.size():
		var pr: Rect2 = platforms[i]
		if pr.position.x >= x0 and pr.position.x < x1 and not _groups.has(i):
			_use(pr.position.x, pr.position.y)
			_platform(i, pr)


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


func _ground_piece(g: Dictionary, x0: float, x1: float) -> void:
	if g.has("look"):
		return   # painted by its place
	if g.has("skin"):
		FotoRooms.floor_slab(_ci, maxf(g.x0, x0), minf(g.x1, x1), g.y, float(g.get("thick", 900.0)), g.skin, _warped)
		return
	if g.has("thick"):
		_slab_of_earth(g, maxf(g.x0, x0), minf(g.x1, x1))
		return
	var a := maxf(g.x0, x0)
	var b := minf(g.x1, x1)
	var y: float = g.y
	var deep := y + 900.0 if _layered else _bottom + 400.0
	if _sky == "masts" and not _warped and float(g.x1) - float(g.x0) > 420.0 and not g.has("lid"):
		_jetty(g, a, b, deep)
	else:
		# (Does the piece begin / end in this chunk?)
		_kit().ground(a, b, y, deep, g.x0 >= x0 and g.x0 < x1, g.x1 > x0 and g.x1 <= x1)


## A floor with another one below it: a piece of rock that hangs in the air.
func _slab_of_earth(g: Dictionary, a: float, b: float) -> void:
	_kit().slab(a, b, g.y, g.thick, a > float(g.x0) - 1.0 and a < float(g.x0) + 1.0, b > float(g.x1) - 1.0 and b < float(g.x1) + 1.0)


## Nebelhafen: planks on posts over the water, held by a stone pier at each end.
func _jetty(g: Dictionary, a: float, b: float, deep: float) -> void:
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
	_kit().boards(a, b, y)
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
	_kit().body(r, base, seed_v, is_equal_approx(base, MapGen.floor_at(r.get_center().x, base - 10.0)))


## The part one stands on.
func _platform(i: int, r: Rect2) -> void:
	var kind: String = _kinds[i] if i < _kinds.size() else "plat"
	if kind.begins_with("crumble"):
		return   # draws itself (crumble_platform.gd)
	if kind == "shade":
		_shade(r, _support_y(i, r))
		return
	_kit().platform(r, kind, kind in ["island", "stone"] or (kind not in ["plank", "branch", "deck"] and not is_finite(_support_y(i, r))))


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
