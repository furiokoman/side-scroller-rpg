class_name ObjectData
## Things on the map that answer to a hit: what they do (numbers) and where
## they stand. The map generator calls furnish() on every finished map, which
## adds
##   objects  [{kind, look, x, y, ...}] built by stage.gd (scripts/world/objects)
## and digs the cellars into the ground:
##   ground[i].lid  height of the cracked slab over a cellar. ground_at() and
##                  everything that asks for "the ground" gets the slab.
## The index in `objects` is the id used in co-op, where every client builds
## the same list from the same stage number.
##
## Objects never hurt a player. Damage is a share of the enemy's full life,
## so an object is worth the same in stage 2 and in stage 30.

const SHARE := {"log": 0.34, "fruit": 0.42, "crane": 0.6, "mirror": 0.08, "crystal": 0.3}
## Bosses take only this part of it, elites a bit more.
const BOSS_PART := 0.06
const ELITE_PART := 0.6

const LOG_ROPE := 300.0
const BELL_RADIUS := 430.0
const BELL_STUN := 1.7
const FRUIT_RADIUS := 150.0
const CRANE_HEIGHT := 340.0
const MIRROR_LENGTH := 640.0
const CRYSTAL_RADIUS := 330.0
const VINE_ROPE := 290.0
const CELLAR_W := 250.0
const CELLAR_DEPTH := 172.0
## Treasure room next to a tunnel (MapGen._fork).
const ROOM_W := 340.0

## Free room an object needs: half width, height above the ground.
const ROOM := {
	"log": Vector2(170, 380), "crane": Vector2(80, 360), "bell": Vector2(66, 205),
	"mirror": Vector2(46, 125), "crystal": Vector2(46, 125), "fruit": Vector2(26, 60),
}
## Per region: the big object, what steps in where it has no room, the look of
## the blast fruit and what hangs over pits ("" = nothing).
const REGIONS := [
	{"main": "bell", "other": "log", "fruit": "pot", "rope": "rope", "rope_share": 0.4},
	{"main": "crane", "other": "bell", "fruit": "barrel", "rope": "rope", "rope_share": 0.5},
	{"main": "mirror", "other": "bell", "fruit": "pot", "rope": "", "rope_share": 0.0},
	{"main": "log", "other": "bell", "fruit": "fruit", "rope": "vine", "rope_share": 0.8},
	{"main": "crystal", "other": "mirror", "fruit": "shard", "rope": "", "rope_share": 0.0},
]


static func furnish(m: Dictionary, stage: int, seed_value: int) -> void:
	# Its own dice: the map itself stays what it was before.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 5
	var kit: Dictionary = REGIONS[(maxi(stage, 1) - 1) % REGIONS.size()]
	# What the ideas put there themselves comes first.
	var objects: Array = m.get("objects", [])
	m["objects"] = objects
	for i in m.arenas.size():
		var c := float(m.arenas[i].x)
		var ay := float(m.arenas[i].y)
		var reach := float(m.arenas[i].half) - 140.0
		if m.arenas[i].has("bare"):
			continue   # its own rule is enough
		if m.places.any(func(p: Dictionary) -> bool: return p.kind == "mirror_hall" and c > p.x0 and c < p.x1):
			continue   # its mirrors are enough
		# Always something, and every other arena the region's big object.
		if i % 2 == 1 or rng.randf() < 0.45:
			var kind := String(kit.main if rng.randf() < 0.75 else kit.other)
			if not _put(m, kind, kit, c, ay, reach, rng):
				_put(m, String(kit.other if kind == kit.main else kit.main), kit, c, ay, reach, rng)
		if i % 2 == 0 or rng.randf() < 0.45:
			_fruits(m, kit, c, ay, reach, rng)
	# Two of them for the boss, one on each side.
	for side: float in [-1.0, 1.0]:
		if not _put(m, String(kit.main), kit, float(m.boss_at) + side * 560.0, 0.0, 200.0, rng):
			_fruits(m, kit, float(m.boss_at) + side * 560.0, 0.0, 200.0, rng)
	for p: Dictionary in m.places:
		for v: Vector2 in p.get("mirrors", []):
			objects.append({"kind": "hall_mirror", "look": "", "x": v.x, "y": v.y})
	var spots: Array = []
	for pc: Dictionary in m.pieces:
		if pc.kind in ["pit", "bridge"] and kit.rope != "" and rng.randf() < float(kit.rope_share):
			var w: float = pc.x1 - pc.x0
			if w < 900.0:   # within a jump of the edge one comes from
				objects.append({"kind": "vine", "look": kit.rope, "x": float(pc.x0) + minf(w * 0.5, 235.0), "y": float(pc.y)})
		elif pc.kind in ["walk", "tower"] and pc.x1 - pc.x0 >= CELLAR_W + 40.0 and pc.x0 > 900.0:
			spots.append(pc)
	for n in 2:
		if spots.is_empty():
			break
		_cellar(m, spots.pop_at(rng.randi() % spots.size()))
	for f: Dictionary in m.forks:
		# The wall stands in the door, on the side of the shaft next to it.
		objects.append({"kind": "secret_wall", "look": "left" if f.room_left else "right",
			"x": float(f.room) + (ROOM_W if f.room_left else 0.0), "y": float(f.y) + MapGen.DEEP})


## Ids of the objects that hide a treasure. Their order is what the save
## counts found secrets by (GameState.find_secret).
static func secrets(m: Dictionary) -> Array:
	return range(m.objects.size()).filter(func(i: int) -> bool: return m.objects[i].kind in ["cellar", "secret_wall", "stash"])


## Somewhere around c where the object has room. false = nowhere.
static func _put(m: Dictionary, kind: String, kit: Dictionary, c: float, ay: float, reach: float, rng: RandomNumberGenerator) -> bool:
	var room: Vector2 = ROOM[kind]
	for attempt in 24:
		var x := c + rng.randf_range(-reach, reach)
		var gy := _level(m, x, ay, room.x)
		if is_finite(gy) and _free(m, x, gy, room):
			m.objects.append({"kind": kind, "look": kit.fruit if kind == "fruit" else "", "x": roundf(x), "y": gy})
			return true
	return false


## One to three blast fruits close enough to set each other off.
static func _fruits(m: Dictionary, kit: Dictionary, c: float, ay: float, reach: float, rng: RandomNumberGenerator) -> void:
	if not _put(m, "fruit", kit, c, ay, reach, rng):
		return
	var x: float = m.objects[-1].x
	for i in rng.randi_range(0, 2):
		x += rng.randf_range(80.0, 125.0)
		var y := _level(m, x, ay, 26.0)
		if is_finite(y) and absf(x - c) <= reach and _free(m, x, y, ROOM.fruit):
			m.objects.append({"kind": "fruit", "look": kit.fruit, "x": roundf(x), "y": y})


## Height of the ground under something of this half width, INF where it is
## not level.
static func _level(m: Dictionary, x: float, ay: float, half: float) -> float:
	for g: Dictionary in m.ground:
		if x - half >= g.x0 and x + half <= g.x1 and absf(float(g.y) - ay) < 140.0 and not g.has("look"):
			return g.y
	return INF


static func _free(m: Dictionary, x: float, y: float, room: Vector2) -> bool:
	var r := Rect2(x - room.x, y - room.y, room.x * 2.0, room.y - 4.0)
	for p: Rect2 in m.platforms + m.get("solids", []):
		if p.intersects(r):
			return false
	for o: Dictionary in m.objects:
		if absf(float(o.y) - y) < 420.0 and absf(float(o.x) - x) < room.x + ROOM.get(o.kind, room).x + 10.0:
			return false
	return true


## A room under the path: a pocket in the ground with a cracked slab over it.
static func _cellar(m: Dictionary, pc: Dictionary) -> void:
	var x0 := roundf((float(pc.x0) + float(pc.x1) - CELLAR_W) * 0.5)
	var y := float(pc.y)
	for i in m.ground.size():
		var g: Dictionary = m.ground[i]
		if g.x0 <= x0 and g.x1 >= x0 + CELLAR_W and not g.has("lid") and not g.has("thick") and not g.has("look") and is_equal_approx(g.y, y):
			var end: float = g.x1
			g.x1 = x0
			m.ground.insert(i + 1, {"x0": x0, "x1": x0 + CELLAR_W, "y": y + CELLAR_DEPTH, "lid": y})
			m.ground.insert(i + 2, {"x0": x0 + CELLAR_W, "x1": end, "y": y})
			# A step for the way out.
			m.platforms.append(Rect2(x0, y + CELLAR_DEPTH * 0.5, 70.0, 20.0))
			m.kinds.append("ledge")
			m.objects.append({"kind": "cellar", "look": "", "x": x0, "y": y})
			return
