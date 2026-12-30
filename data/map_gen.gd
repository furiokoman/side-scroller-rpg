class_name MapGen
## Map generator. Every story stage has an IDEA of its own (data/ideas): a
## tower to climb, ships to jump between, a hall that changes. From stage 21
## on and in the daily stage three different ideas are mixed, each with a
## share of the waves, joined by tears in the air. The stage number is the
## seed, so host and guests of a co-op game build the same map.
##
## An idea extends MapBuilder and lays its stretch with lay(); compose() joins
## the stretches and puts the boss at the end. The result is plain data;
## stage.gd turns it into collision and art, enemy_groups.gd sets the groups of
## enemies (the "waves" of StageData) down on it. See docs/MAPS.md for how to write an idea.
##   ideas       numbers of the ideas it is made of (from 1)
##   length      total width; bottom: where every fall ends at the latest
##   ground      [{x0, x1, y}] solid ground, several floors above each other.
##               thick: height of the slab, skin: floor of a room, look: painted
##               by its place, own: collision by its place, too, gone: not
##               there right now, lid: a tunnel below
##   platforms   [Rect2] one-way platforms (jump up through, stand on)
##   kinds       [String] one per platform, for the art; "crumble..." breaks
##               away under load
##   groups      {platform: group} platforms that come and go together
##               (platform_group.gd)
##   pieces      [{kind, x0, x1, y}] what was built where (art, small life)
##   arenas      [{x, y, half}] where every group of enemies stands: center,
##               floor, half width; bare: no extra objects in it, must: the
##               way on needs this group beaten, late: it only comes once group
##               number `late` is beaten, tight: nobody waits on the way to it
##   free        [[from, to]] `must` groups that can be beaten in any order
##   path        [Vector2] the way through, point by point: hint arrows, the
##               rescue after a fall, the test walker (tests/walker.gd)
##   boss_at     center of the boss arena (its ground is always at y = 0)
##   start       where the players begin
##   rooms, blocks, solids   far walls, painted rock, all solid boxes
##   views       [Rect2] the camera stays inside while the player is
##   areas       [{x0, x1, region}] stretches that look like another region
##   pools       [{x0, x1, y, look, fall}] water or void; a fall ends at `fall`
##   shards      [Vector2] Leerenkristalle
##   movers      [{rect, travel, period, phase}] moving platforms
##   mechanic    "tide" or "wind" over the whole map, "" = none
##   zones       [{kind, x0, x1, y}] "sand", "sun", "dark" (map_zone.gd)
##   objects     [{kind, look, x, y}] things that answer to a hit (object_data.gd)
##   places      [{kind, x0, x1, y, ...}] everything with a script of its own
##               (scripts/world/places): gates, doors, ships, rules
##   forks       [{x0, x1, y, ...}] stretches with three ways (_fork, fork.gd)
##
## Heights: y grows downward.

## Half width of the flat ground of a wave arena / the boss arena.
const ARENA_HALF := 700.0
const BOSS_HALF := 950.0
## Ground never leaves this band (relative to the boss arena).
const Y_MIN := -260.0
const Y_MAX := 260.0
## How far below the lowest ground a pit goes (the fall ends there).
const PIT_DEPTH := 700.0
## A step up must stay well below the single-jump height (~150 px).
const STEP := [112.0, 126.0]
## Tunnels: from the path down to their floor, and how thick the path over
## them is.
const DEEP := 270.0
const SLAB := 56.0

## What each region builds with (index = region, see StageData.THEMES).
##   templates : arena structures and how often they come up
##   w / up_w  : width of a structure's base / of the levels above it
const KITS := [
	# Ascheheim: village streets, house roofs in two floors, collapsed bridges.
	{"templates": {"storey": 3, "scatter": 2, "stack": 1, "open": 1},
	 "w": [220.0, 320.0], "up_w": [150.0, 220.0],
	 "mechanic": "crumble"},
	# Nebelhafen: ships with water between them, gangways, masts.
	{"templates": {"storey": 3, "stack": 2, "open": 2, "scatter": 1},
	 "w": [320.0, 440.0], "up_w": [110.0, 160.0],
	 "mechanic": "tide"},
	# Sonnenfeste: walls, big stairs and terraces.
	{"templates": {"stairs": 3, "stack": 2, "storey": 1, "open": 1},
	 "w": [180.0, 240.0], "up_w": [170.0, 220.0],
	 "mechanic": "sun"},
	# Waldtempel: branches, rope bridges, ravines.
	{"templates": {"scatter": 4, "stairs": 1, "stack": 1},
	 "w": [130.0, 180.0], "up_w": [120.0, 160.0],
	 "mechanic": "dark"},
	# Himmelsriss: floating islands over the abyss.
	{"templates": {"scatter": 3, "stack": 2, "stairs": 2},
	 "w": [160.0, 240.0], "up_w": [150.0, 220.0],
	 "mechanic": "wind"},
]

## One idea per story stage (data/ideas). From stage 21 on and in the daily
## stage three of them are mixed.
const IDEAS := ["village", "fleet", "ascent", "doors", "plunge", "chase", "flood", "sands", "lanterns", "hall",
	"trials", "lift", "helix", "memories", "two_worlds", "upside_down", "voyage", "black_sun", "vanishing", "last_climb"]

static var _cache := {}
## Map of the stage that is running (stage.gd sets it). ground_at / floor_at
## answer for this map.
static var current := {}


static func region(stage: int) -> int:
	return (maxi(stage, 1) - 1) % KITS.size()


static func wave_count(stage: int) -> int:
	return 4 + mini((maxi(stage, 1) - 1) / 2, 5)


## The story map of a stage: its own idea and the boss.
static func build(stage: int) -> Dictionary:
	if _cache.has(stage):
		return _cache[stage]
	var m: Dictionary
	if stage <= IDEAS.size():
		m = compose(stage, [stage], -1, wave_count(stage))
	else:
		m = compose(stage, mix(stage * 7919 + 13), stage * 7919 + 13, wave_count(stage))
	_cache[stage] = m
	return m


## A map in the style of `stage` from any seed (daily random stage).
static func build_random(stage: int, seed_value: int, waves: int) -> Dictionary:
	return compose(stage, mix(seed_value), seed_value, waves)


## Three different ideas out of the twenty.
static func mix(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 13 + 101
	var all := range(1, IDEAS.size() + 1)
	var out := []
	for i in 3:
		out.append(all.pop_at(rng.randi() % all.size()))
	return out


## Room between two stretches that are joined by a rift.
const APART := 2200.0

## Lays the ideas (numbers of IDEAS) one after the other, joins them and puts
## the boss at the end, on ground at height 0.
static func compose(stage: int, ideas: Array, seed_value: int, waves: int) -> Dictionary:
	var m := {"layered": true, "ideas": ideas, "kinds": [], "mechanic": "", "free": [], "groups": {}}
	for key: String in MapBuilder.LISTS:
		m[key] = []
	var story := seed_value < 0
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 31 + 7
	var done := 0
	var before := 0
	var at := 0.0
	var last: MapBuilder = null
	for i in ideas.size():
		var b: MapBuilder = (load("res://data/ideas/%s.gd" % IDEAS[int(ideas[i]) - 1]) as GDScript).new()
		b.opening = i == 0
		b.closing = i == ideas.size() - 1
		b.story = story
		var n: int = (waves - done) / (ideas.size() - i)
		b.setup(stage, seed_value if story else seed_value + i * 977, n, Vector2.ZERO)
		b.lay()
		if (b.path[-1] as Vector2).distance_to(b.leave) > 30.0:
			b.path.append(b.leave)
		if not story and b.turns and dice.randf() < 0.5:
			b.mirror()
		b.finish()
		assert(b.arenas.size() == n)
		# The boss code thinks in heights around 0.
		var box := b.bounds()
		b.shift(Vector2(at - box.position.x, -b.leave.y))
		at += box.size.x + APART
		for p: Dictionary in b.places:
			for key in ["after", "until"]:
				if p.has(key):
					p[key] = int(p[key]) + done
			p["base"] = done
			if p.has("groups"):
				p.groups = p.groups.map(func(g: int) -> int: return g + i * 100)
		for a: Dictionary in b.arenas:
			a["must"] = b.must
			if a.has("late"):
				a.late = int(a.late) + done
		if b.free_order:
			m.free.append([done, done + n])
		if b.weather != "":
			m.mechanic = b.weather
		if last:
			m.places.append(_rift(last.leave, b.enter, before if last.must else done, done))
		else:
			m["start"] = b.enter + Vector2(140.0 if b.start_dir > 0 else -140.0, 0.0)
		before = done
		done += n
		if b.closing:
			_boss_end(b, m, before if b.must else done, done)
		for key: String in MapBuilder.LISTS:
			(m[key] as Array).append_array(b.get(key))
		m.kinds.append_array(b.kinds)
		for k: int in b.groups:
			m.groups[k + m.platforms.size() - b.platforms.size()] = b.groups[k] + i * 100
		last = b
	# From x = 0 on, with rock on both sides.
	var left := INF
	var right := -INF
	var low := -INF
	for g: Dictionary in m.ground:
		left = minf(left, g.x0)
		right = maxf(right, g.x1)
		low = maxf(low, g.y)
	for r: Rect2 in m.solids:
		left = minf(left, r.position.x)
		right = maxf(right, r.end.x)
	for p: Dictionary in m.pools:
		low = maxf(low, p.fall)
	for key: String in MapBuilder.LISTS + ["start"]:
		m[key] = moved(m[key], key, Vector2(-left, 0.0), false)
	m.boss_at = float(m.boss_at) - left
	m.length = right - left
	m.bottom = low + PIT_DEPTH
	ObjectData.furnish(m, stage, stage if story else seed_value)
	return m


## The way on and the ground of the boss.
static func _boss_end(b: MapBuilder, m: Dictionary, first: int, last: int) -> void:
	if is_finite(b.boss_here):
		m["boss_at"] = b.boss_here
		return
	var dir := float(b.out_dir)
	var from := b.leave.x
	if b.door_out:
		var box := b.bounds()
		from = box.end.x + 700.0 if dir > 0.0 else box.position.x - 700.0
		m.places.append(_rift(b.leave, Vector2(from + dir * 130.0, 0.0), first, last))
		b.block(minf(from, from - dir * 200.0), -1500.0, maxf(from, from - dir * 200.0), 700.0)
	var whole := 260.0 + BOSS_HALF * 2.0
	b.ground.append({"x0": minf(from, from + dir * whole), "x1": maxf(from, from + dir * whole), "y": 0.0})
	b.mark(from + dir * 60.0, 0.0)
	var c := from + dir * (260.0 + BOSS_HALF)
	b.mark(c, 0.0)
	b.pieces.append({"kind": "boss", "x0": c - BOSS_HALF, "x1": c + BOSS_HALF, "y": 0.0})
	b._boss_arena(c)
	m["boss_at"] = c


## A tear in the air that leads from one place to another, open once the groups
## first..last (without last) are beaten.
static func _rift(from: Vector2, to: Vector2, first: int, last: int) -> Dictionary:
	return {"kind": "portal", "x0": from.x - 45.0, "x1": from.x + 45.0, "y": from.y, "to": to, "all": [first, last], "look": "rift", "extra": 0.0}


const _X := ["x", "x0", "x1", "hole", "tunnel", "out", "room", "vents"]
const _Y := ["y", "lid", "fall", "top", "low"]
const _KEEP := ["travel", "size"]

## Moves plain data by d; `flip`: turns it round at x = d.x / 2 as well. The
## key says what a number stands for, vectors and boxes are places on the map.
static func moved(v: Variant, key: String, d: Vector2, flip: bool) -> Variant:
	match typeof(v):
		TYPE_FLOAT, TYPE_INT:
			if key in _X:
				return d.x - float(v) if flip else float(v) + d.x
			if key in _Y:
				return float(v) + d.y
			if key == "dir":
				return -v if flip else v
			return v
		TYPE_VECTOR2:
			if key in _KEEP:
				return Vector2(-v.x, v.y) if flip else v
			if key == "slabs":
				return Vector2(d.x - v.y, d.x - v.x) if flip else v + Vector2(d.x, d.x)
			return Vector2(d.x - v.x if flip else v.x + d.x, v.y + d.y)
		TYPE_VECTOR3:
			return Vector3(d.x - v.x if flip else v.x + d.x, v.y + d.y, v.z)
		TYPE_RECT2:
			return Rect2(d.x - v.end.x if flip else v.position.x + d.x, v.position.y + d.y, v.size.x, v.size.y)
		TYPE_ARRAY:
			return (v as Array).map(func(e: Variant) -> Variant: return moved(e, key, d, flip))
		TYPE_DICTIONARY:
			var out := {}
			for k: String in v:
				out[k] = moved(v[k], k, d, flip)
			if flip and out.has("x0"):
				var a: float = out.x0
				out.x0 = out.x1
				out.x1 = a
			return out
	return v


# -- asking the running map ------------------------------------------------------

## Height the question "where is the floor?" is asked from when the caller
## doesn't say: the locked arena, or the player here (stage_director.gd), and
## every enemy for its own turn (enemy_body.gd). Maps have floors above each
## other.
static var eye_y := 0.0
## Groups of enemies beaten in this run of the stage (host and guests): how
## many, and which.
static var cleared := 0
static var won := {}
## Ids of the platform groups that are away right now.
static var hidden := {}
## The trial that is running: {rule, place} (places/trial.gd), {} = none.
static var trial := {}
## The stretch that stands on its head (places/upside.gd), null = none.
static var upside: Node = null
## How far the backdrop has rushed past a sailing ship (places/voyage.gd).
static var drift := 0.0
## How far above the asking height a floor may lie and still be "the floor".
const REACH := 130.0


static func piece_at(x: float, y := NAN) -> Dictionary:
	var layered: bool = current.has("layered")
	if is_nan(y):
		y = eye_y
	var best := {}
	var top := INF
	for g: Dictionary in current.get("ground", []):
		if x < g.x0 or x >= g.x1 or g.has("gone"):
			continue
		if not layered:
			return g
		var t: float = g.get("lid", g.y)
		if t >= y - REACH and t < top:
			top = t
			best = g
	return best


## Is what a place waits for done: the group before number `after`? Its first
## group (`base`) waits for nothing.
static func reached(p: Dictionary) -> bool:
	return int(p.after) <= int(p.get("base", 0)) or won.has(int(p.after) - 1)


## Is this portal open (one without a lock)?
static func leads_on(p: Dictionary) -> bool:
	if p.has("all"):
		return won_of(p.all[0], p.all[1]) == int(p.all[1]) - int(p.all[0])
	return reached(p) and not (p.has("until") and won.has(int(p.until) - 1))


## How many of the groups from..to (without to) are beaten.
static func won_of(from: int, to: int) -> int:
	return range(from, to).filter(func(i: int) -> bool: return won.has(i)).size()


## Top of the solid ground at x (below height y) in the running map; INF over a pit.
static func ground_at(x: float, y := NAN) -> float:
	var g := piece_at(x, y)
	return INF if g.is_empty() else float(g.get("lid", g.y))


## Like ground_at, but over a pit (or outside the map) the height of the
## nearest ground. For everything that needs "the ground around here".
static func floor_at(x: float, y := NAN) -> float:
	var here := ground_at(x, y)
	if is_finite(here):
		return here
	var layered: bool = current.has("layered")
	if is_nan(y):
		y = eye_y
	var best := 0.0
	var best_d := INF
	for g: Dictionary in current.get("ground", []):
		if g.has("gone"):
			continue
		var t: float = g.get("lid", g.y)
		var d := minf(absf(x - g.x0), absf(x - g.x1))
		if layered:
			d += absf(t - y) * (0.6 if t > y - REACH else 3.0)
		if d < best_d:
			best_d = d
			best = t
	return best


## Is there a cellar (ObjectData) or a tunnel under the ground at x?
static func hollow_at(x: float, y := NAN) -> bool:
	return piece_at(x, y).has("lid")


## The big place at x ({} = none).
static func place_at(x: float, margin := 0.0) -> Dictionary:
	for p: Dictionary in current.get("places", []):
		if x > p.x0 - margin and x < p.x1 + margin:
			return p
	return {}


## Free fall through the rift: no ground, but no pit either.
static func shaft_at(x: float) -> bool:
	for p: Dictionary in current.get("places", []):
		if p.kind == "rift_fall" and x > p.x0 and x < p.x1:
			return true
	return false


## Half width of the arena around x.
static func arena_half(x: float) -> float:
	for a: Dictionary in current.get("arenas", []):
		if absf(float(a.x) - x) < 2.0:
			return a.get("half", ARENA_HALF)
	return ARENA_HALF


## Has a fall ended here (the player is put back on the map)?
static func fallen(at: Vector2) -> bool:
	for p: Dictionary in current.get("pools", []):
		if at.x > p.x0 - 80.0 and at.x < p.x1 + 80.0 and at.y > p.fall and at.y < p.fall + 700.0:
			return true
	return at.y >= float(current.get("bottom", PIT_DEPTH)) - 120.0


# -- ways for enemies (scripts/enemies/enemy_roaming.gd) --------------------------

## Ground at x as built, also where it isn't yet (a ship that is still to come).
static func built_at(x: float, y: float) -> Dictionary:
	var best := {}
	var top := INF
	for g: Dictionary in current.get("ground", []):
		if x < g.x0 or x >= g.x1:
			continue
		var t: float = g.get("lid", g.y)
		if t >= y - REACH and t < top:
			top = t
			best = g
	return best


## What one can walk to from `at` without a jump over a gap or a climb:
## {lo, hi, pieces, plat}. On a platform with nothing below it, the platform.
static func stretch(at: Vector2) -> Dictionary:
	var g := piece_at(at.x, at.y - 40.0)
	if g.is_empty() or float(g.get("lid", g.y)) > at.y + 450.0:
		var away: Dictionary = current.get("groups", {})
		for i in current.platforms.size():
			var r: Rect2 = current.platforms[i]
			if at.x >= r.position.x and at.x <= r.end.x and absf(r.position.y - at.y) < 30.0 and not hidden.has(away.get(i, -1)):
				return {"lo": r.position.x, "hi": r.end.x, "pieces": [], "plat": true}
		return {"lo": -INF, "hi": INF, "pieces": [], "plat": false}
	var out := {"lo": at.x, "hi": at.x, "pieces": [g], "plat": false}
	for dir: float in [-1.0, 1.0]:
		var x := at.x
		var p := g
		for guard in 60:
			var top: float = p.get("lid", p.y)
			var edge: float = p.x1 if dir > 0.0 else p.x0
			var wall := _wall(x, edge, top)
			if is_finite(wall):
				x = wall
				break
			x = edge
			if absf(x - at.x) > 1500.0:
				break
			var next := piece_at(edge + dir * 2.0, top)
			if next.is_empty() or absf(float(next.get("lid", next.y)) - top) > REACH + 5.0:
				break
			p = next
			out.pieces.append(p)
		out["hi" if dir > 0.0 else "lo"] = x
	return out


## The first rock or shut gate between a and b that stands in the way on
## ground of height `top`, INF = none.
static func _wall(a: float, b: float, top: float) -> float:
	var best := INF
	var from := minf(a, b)
	var to := maxf(a, b)
	for r: Rect2 in current.get("solids", []):
		if r.position.y < top - 8.0 and r.end.y > top - 60.0 and r.end.x > from and r.position.x < to:
			best = _nearer(a, b, r.position.x, r.end.x, best)
	for p: Dictionary in current.get("places", []):
		if p.kind == "gate" and not p.has("open") and absf(float(p.y) - top) < 150.0 and p.x1 > from and p.x0 < to:
			best = _nearer(a, b, p.x0, p.x1, best)
	return best


static func _nearer(a: float, b: float, x0: float, x1: float, best: float) -> float:
	var x := x0 if b >= a else x1
	if (b >= a and x1 <= a) or (b < a and x0 >= a):
		return best
	return x if not is_finite(best) or absf(x - a) < absf(best - a) else best


## Is there rock or a floor between two places in the air?
static func covered(a: Vector2, b: Vector2) -> bool:
	for r: Rect2 in current.get("solids", []):
		if r.intersects(Rect2(a, Vector2.ZERO).expand(b)):
			for i in 9:
				if r.has_point(a.lerp(b, i / 8.0)):
					return true
	for g: Dictionary in current.get("ground", []):
		var t: float = g.get("lid", g.y)
		if g.has("gone") or (a.y - t) * (b.y - t) >= 0.0:
			continue
		var x := lerpf(a.x, b.x, (t - a.y) / (b.y - a.y))
		if x >= g.x0 and x < g.x1:
			return true
	return false


## Can one run straight from a to b (small steps are fine)?
static func runs(a: Vector2, b: Vector2) -> bool:
	var n := int(ceilf(absf(b.x - a.x) / 45.0))
	if n > 40:
		return false
	var y := a.y
	for i in n + 1:
		var t := ground_at(lerpf(a.x, b.x, i / maxf(n, 1.0)), y - 40.0)
		if absf(t - y) > 72.0:
			return false
		y = t
	return absf(y - b.y) < 12.0 and not is_finite(_wall(a.x, b.x, a.y))


static var _net: AStar2D
static var _net_of := []

## Numbers of the points of the way from point a to point b. The way is a net:
## where it passes the same place twice one may turn off.
static func route(a: int, b: int) -> Array:
	var way: Array = current.get("path", [])
	if a < 0 or b < 0:
		return []
	if _net == null or not is_same(_net_of, way):
		_net_of = way
		_net = AStar2D.new()
		for i in way.size():
			_net.add_point(i, way[i])
			if i > 0:
				_net.connect_points(i - 1, i)
			for j in i - 1:
				if (way[j] as Vector2).distance_squared_to(way[i]) < 25.0:
					_net.connect_points(j, i)
	return Array(_net.get_id_path(a, b))


## The portal the way takes from a to b, {} = none.
static func portal_between(a: Vector2, b: Vector2) -> Dictionary:
	for p: Dictionary in current.get("places", []):
		if p.kind == "portal" and absf(p.y - a.y) < 10.0 and a.x > p.x0 - 80.0 and a.x < p.x1 + 80.0 and (p.to as Vector2).distance_to(b) < 150.0:
			return p
	return {}


## A place to stand near `at`, from the points along the way.
static func rescue(at: Vector2) -> Vector2:
	var best := Vector2(current.get("start", at))
	var best_d := INF
	for p: Vector2 in current.get("path", []):
		var gy := ground_at(p.x, p.y - 40.0)
		var d := p.distance_squared_to(at)
		if d < best_d and absf(gy - p.y) < 3.0:
			best_d = d
			best = p
	return best


## Number of the point on the way that is closest to `at`. Halls with several
## doors are passed more than once: then the one nearest to number `to`.
static func way_index(at: Vector2, to := -1) -> int:
	var best := -1
	var best_d := INF
	var way: Array = current.get("path", [])
	for i in way.size():
		var d := (way[i] as Vector2).distance_to(at)
		if d < best_d - 1.0 or (d < best_d + 1.0 and to >= 0 and absi(i - to) < absi(best - to)):
			best_d = d
			best = i
	return best


## Does the way from a to b lead through a door?
static func leads_away(a: Vector2, b: Vector2) -> bool:
	return not portal_between(a, b).is_empty()


## The next point on the way from `at` to `goal`.
static func next_step(at: Vector2, goal: Vector2) -> Vector2:
	var way: Array = current.get("path", [])
	var j := way_index(goal)
	var i := way_index(at, j)
	if i < 0 or i == j:
		return goal
	var next: Vector2 = way[i + signi(j - i)]
	var door := portal_between(way[i], next)
	if not door.is_empty():
		return Vector2((door.x0 + door.x1) * 0.5, door.y)   # one has to stop at it
	# In the air over the point, and the next is no higher: already there.
	if absf(at.x - way[i].x) < 95.0 and at.y < way[i].y and at.y > way[i].y - 220.0 and next.y > way[i].y - 110.0:
		return next
	# Between two points the way goes on, not back.
	if at.distance_to(way[i]) < 70.0 or at.distance_to(next) < (way[i] as Vector2).distance_to(next):
		return next
	return way[i]


## Writing in the world stays readable: height factor for its transform.
static func text_y() -> float:
	return -1.0 if upside != null else 1.0


## Up and down on the controls follow the screen, also when it is turned over.
static func down_key(inp: Object) -> String:
	return "fly_up" if upside != null and inp == Input else "fly_down"


static func up_key(inp: Object) -> String:
	return "fly_down" if upside != null and inp == Input else "fly_up"


## The room at a place the camera stays in, an empty box = none.
static func view_at(at: Vector2) -> Rect2:
	for r: Rect2 in current.get("views", []):
		if r.has_point(at - Vector2(0, 20)):
			return r
	return Rect2()


static func indoors(at: Vector2) -> bool:
	return current.get("rooms", []).any(func(r: Dictionary) -> bool: return r.rect.has_point(at))


## The region at a place (areas may differ from the region of the stage).
static func region_at(at: Vector2, normal: int) -> int:
	for a: Dictionary in current.get("areas", []):
		if at.x >= a.x0 and at.x < a.x1 and at.y >= a.get("top", -INF) and at.y < a.get("low", INF):
			return a.region
	return normal
