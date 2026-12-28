extends Node2D
## Builds the level geometry from data and draws it procedurally.
## Every stage has its own layout and look (see StageData.layout / THEMES).

## The map comes from MapGen (through StageData.layout): ground pieces at
## changing heights with pits between them, and one-way platforms. The
## platforms are drawn as what they are in this region: house roofs, ship
## decks, battlements, branches, floating rock.
var length := 5600.0
var platforms: Array = []
var _kinds: Array = []
var _ground: Array = []
var _bottom := 700.0
var _theme: Dictionary


const SkyShard := preload("res://scripts/world/sky_shard.gd")
const Ambient := preload("res://scripts/world/ambient.gd")
const Watchfire := preload("res://scripts/world/watchfire.gd")
const CrumblePlatform := preload("res://scripts/world/crumble_platform.gd")
const MovingPlatform := preload("res://scripts/world/moving_platform.gd")
const Tide := preload("res://scripts/world/tide.gd")
const MapZone := preload("res://scripts/world/map_zone.gd")
const RiftWind := preload("res://scripts/world/rift_wind.gd")
const Foreground := preload("res://scripts/world/foreground.gd")
const SmallLife := preload("res://scripts/world/small_life.gd")
const PlatformGroup := preload("res://scripts/world/platform_group.gd")
## Kinds of ObjectData.
const OBJECTS := {
	"log": preload("res://scripts/world/objects/swing_log.gd"),
	"fruit": preload("res://scripts/world/objects/blast_fruit.gd"),
	"bell": preload("res://scripts/world/objects/temple_bell.gd"),
	"mirror": preload("res://scripts/world/objects/sun_mirror.gd"),
	"crane": preload("res://scripts/world/objects/crane_load.gd"),
	"crystal": preload("res://scripts/world/objects/rift_crystal.gd"),
	"vine": preload("res://scripts/world/objects/vine.gd"),
	"hall_mirror": preload("res://scripts/world/objects/hall_mirror.gd"),
	"cellar": preload("res://scripts/world/objects/cellar.gd"),
	"secret_wall": preload("res://scripts/world/objects/secret_wall.gd"),
	"stash": preload("res://scripts/world/objects/stash.gd"),
	"sand_block": preload("res://scripts/world/objects/sand_block.gd"),
	"lamp": preload("res://scripts/world/objects/lamp.gd"),
	"prism": preload("res://scripts/world/objects/prism.gd"),
	"turn_gate": preload("res://scripts/world/objects/turn_gate.gd"),
	"shift": preload("res://scripts/world/objects/shift.gd"),
}

## The big places (MapGen `places`).
const PLACES := {
	"fire_tower": preload("res://scripts/world/places/fire_tower.gd"),
	"storm_ship": preload("res://scripts/world/places/storm_ship.gd"),
	"mirror_hall": preload("res://scripts/world/places/mirror_hall.gd"),
	"giant_tree": preload("res://scripts/world/places/giant_tree.gd"),
	"rift_fall": preload("res://scripts/world/places/rift_fall.gd"),
	"fork": preload("res://scripts/world/places/fork.gd"),
	"gate": preload("res://scripts/world/places/gate.gd"),
	"portal": preload("res://scripts/world/places/portal.gd"),
	"blaze": preload("res://scripts/world/places/blaze.gd"),
	"ship": preload("res://scripts/world/places/ship.gd"),
	"boulders": preload("res://scripts/world/places/boulders.gd"),
	"seals": preload("res://scripts/world/places/seals.gd"),
	"shatter": preload("res://scripts/world/places/shatter.gd"),
	"chaser": preload("res://scripts/world/places/chaser.gd"),
	"rising_water": preload("res://scripts/world/places/rising_water.gd"),
	"worm": preload("res://scripts/world/places/worm.gd"),
	"morph": preload("res://scripts/world/places/morph.gd"),
	"pagoda": preload("res://scripts/world/places/pagoda.gd"),
	"trial": preload("res://scripts/world/places/trial.gd"),
	"lift": preload("res://scripts/world/places/lift.gd"),
	"tower_wall": preload("res://scripts/world/places/tower_wall.gd"),
	"sun_lock": preload("res://scripts/world/places/sun_lock.gd"),
	"flicker": preload("res://scripts/world/places/flicker.gd"),
	"two_worlds": preload("res://scripts/world/places/two_worlds.gd"),
	"upside": preload("res://scripts/world/places/upside.gd"),
	"voyage": preload("res://scripts/world/places/voyage.gd"),
	"airship": preload("res://scripts/world/places/airship.gd"),
	"black_sun": preload("res://scripts/world/places/black_sun.gd"),
	"vanishing": preload("res://scripts/world/places/vanishing.gd"),
	"beacon": preload("res://scripts/world/places/beacon.gd"),
}

var _layered := false

## Act IV look (StoryData.is_warped): wrong colors, buildings hang upside down.
var _warped := false


func _ready() -> void:
	var lay := StageData.layout(GameState.stage)
	# A copy: the ground of some stages changes while one plays.
	lay = lay.duplicate(true)
	MapGen.current = lay
	length = lay.length
	platforms = lay.platforms
	_kinds = lay.kinds
	_ground = lay.ground
	_bottom = float(lay.bottom)
	_theme = StageData.theme(GameState.stage)
	_layered = lay.has("layered")
	for g: Dictionary in _ground:
		if g.has("own"):
			continue   # its place brings the collision itself
		var h: float = g.get("thick", 900.0 if _layered else _bottom + 400.0 - float(g.y))
		_add_solid(Rect2(g.x0, g.y, g.x1 - g.x0, h))
	var top := -3000.0
	for g: Dictionary in _ground:
		top = minf(top, float(g.y) - 3000.0)
	_add_solid(Rect2(-200, top, 200, _bottom + 400.0 - top))    # left wall
	_add_solid(Rect2(length, top, 200, _bottom + 400.0 - top))  # right wall
	var edge_c: Color = _theme.edge
	var ground_c: Color = _theme.ground
	for i in platforms.size():
		var r: Rect2 = platforms[i]
		var kind: String = _kinds[i]
		if lay.get("groups", {}).has(i):
			continue   # platform_group.gd
		if kind.begins_with("crumble"):
			var cp := CrumblePlatform.new()
			cp.rect = r
			cp.body_color = Color(0.36, 0.26, 0.17) if kind == "crumble_plank" else ground_c.lightened(0.15)
			cp.island = kind == "crumble_island"
			cp.roof = kind == "crumble"
			cp.edge_color = edge_c.lightened(0.2)
			add_child(cp)
		else:
			_add_solid(r, true)
	for m: Dictionary in lay.get("movers", []):
		var mp := MovingPlatform.new()
		mp.rect = m.rect
		mp.travel = m.travel
		mp.period = float(m.period)
		mp.phase = float(m.phase)
		mp.look = String(m.get("look", "crane"))
		mp.body_color = ground_c
		mp.edge_color = edge_c
		add_child(mp)
	match String(lay.get("mechanic", "")):
		"tide":
			add_child(Tide.new())
		"wind":
			add_child(RiftWind.new())
	if String(_theme.get("skyline", "")) == "pines":
		# Waldtempel: the planks of a bridge hang on ropes.
		for pc: Dictionary in lay.get("pieces", []):
			if pc.kind == "bridge":
				var rope := Node2D.new()
				rope.z_index = -1
				rope.draw.connect(_draw_ropes.bind(rope, float(pc.x0), float(pc.x1), float(pc.y)))
				add_child(rope)
	for z: Dictionary in lay.get("zones", []):
		var mz := MapZone.new()
		mz.kind = z.kind
		mz.x0 = z.x0
		mz.x1 = z.x1
		mz.ground_y = z.y
		mz.top = float(z.get("top", float(z.y) - 1600.0))
		mz.period = float(z.get("period", 10.0))
		mz.phase = float(z.get("phase", 0.0))
		mz.platforms = platforms
		add_child(mz)
	_warped = StoryData.is_warped(GameState.stage) and not VersusData.on()
	if _warped:
		# Act IV: the void's bad copy of the region. Dark ground, sick edge.
		_theme = _theme.duplicate()
		_theme.ground = Color(_theme.ground).darkened(0.45).lerp(Color(0.1, 0.02, 0.16), 0.5)
		_theme.edge = Color(_theme.edge).lerp(Color(0.75, 0.3, 1.0), 0.65)
	for v: Vector2 in lay.get("shards", []):
		var shard := SkyShard.new()
		shard.position = v
		add_child(shard)
	var fire := StoryData.watchfire(GameState.stage) if not VersusData.on() else ""
	if fire != "":
		var wf := Watchfire.new()
		wf.position = Vector2(float(lay.boss_at), 0.0)
		wf.lit = fire == "lit"
		wf.keeper = StoryData.keeper(GameState.stage)
		add_child(wf)
	_build_chunks()
	MapGen.hidden.clear()
	MapGen.trial = {}
	MapGen.upside = null
	var sets := {}
	for i: int in lay.get("groups", {}):
		sets.get_or_add(lay.groups[i], []).append(i)
	for id: int in sets:
		var g := PlatformGroup.new()
		g.id = id
		g.members = sets[id]
		g.art = _art
		add_child(g)
	for r: Rect2 in lay.get("solids", []):
		_add_solid(r)
	for pl: Dictionary in lay.get("places", []) + lay.get("forks", []):
		var place: Node2D = PLACES[pl.kind].new()
		place.place = pl
		place.ground = _theme.ground
		place.edge = _theme.edge
		add_child(place)
	var objects: Array = lay.get("objects", [])
	for i in objects.size():
		var o: Node2D = OBJECTS[objects[i].kind].new()
		o.id = i
		o.look = String(objects[i].look)
		o.ground = _theme.ground
		o.edge = _theme.edge
		o.position = Vector2(float(objects[i].x), float(objects[i].y))
		add_child(o)
	add_child(SmallLife.new())
	var amb := Ambient.new()
	amb.style = String(_theme.get("skyline", "roofs"))
	add_child(amb)
	add_child(Foreground.new())


func _add_solid(r: Rect2, one_way := false) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.get_center()
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_child(body)


func _draw_ropes(ci: Node2D, x0: float, x1: float, y: float) -> void:
	var w := x1 - x0
	var rope := Color(0.55, 0.43, 0.26)
	for post_x in [x0 - 6.0, x1 + 6.0]:
		ci.draw_rect(Rect2(post_x - 5.0, y - 78.0, 10.0, 78.0), rope.darkened(0.45))
	for lift in [70.0, 0.0]:
		var pts := PackedVector2Array()
		for i in 25:
			var k := i / 24.0
			pts.append(Vector2(x0 + w * k, y - lift + sin(k * PI) * (26.0 + lift * 0.25)))
		ci.draw_polyline(pts, rope if lift == 0.0 else rope.darkened(0.2), 3.0)
	var hx := x0 + 40.0
	while hx < x1 - 20.0:
		var k2 := (hx - x0) / w
		ci.draw_line(Vector2(hx, y - 70.0 + sin(k2 * PI) * 43.5), Vector2(hx, y + sin(k2 * PI) * 26.0), rope.darkened(0.3), 2.0)
		hx += 44.0


## The level art is split into chunks, each its own canvas item: Godot culls
## a canvas item as a whole, so only the visible chunks go to the GPU. Every
## chunk is one mesh (MeshBrush), so it costs one draw call however detailed
## the scenery is.
const CHUNK := 640.0
var _art: RegionArt
const RoomArt := preload("res://scripts/world/room_art.gd")


func _build_chunks() -> void:
	_art = RegionArt.new(self)
	var x0 := -200.0
	var i := 0
	for r: Dictionary in MapGen.current.get("rooms", []):
		# A room is one picture, behind everything else.
		var c := Node2D.new()
		c.z_index = -3
		c.draw.connect(func() -> void:
			var b := MeshBrush.new()
			RoomArt.wall(b, r.rect, r.style, _warped)
			b.commit(c))
		add_child(c)
	while x0 < length + 200.0:
		# Back layer (structures, props) and front layer (ground, platforms),
		# so a prop of one chunk never covers a platform of the next.
		for front in [false, true]:
			var c := Node2D.new()
			c.z_index = -1 if front else -2
			c.draw.connect(_draw_chunk.bind(c, i, x0, minf(x0 + CHUNK, length + 200.0), front))
			add_child(c)
		x0 += CHUNK
		i += 1


func _draw_chunk(c: CanvasItem, idx: int, x0: float, x1: float, front: bool) -> void:
	var b := MeshBrush.new()
	if front:
		_art.draw_front(b, idx, x0, x1)
	else:
		_art.draw_back(b, idx, x0, x1)
	b.commit(c)
