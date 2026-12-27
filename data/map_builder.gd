class_name MapBuilder
## The pieces a map is made of: arenas, stairs, bridges, towers, big places.
## The builder keeps the cursor (x, y) and the lists while a map is made.
## An idea for a stage (data/ideas) extends it and fills in lay().

var rng := RandomNumberGenerator.new()
var kit: Dictionary
var stage := 1
var x := 0.0
var y := 0.0
var ground := []
var platforms := []
var kinds := []
var pieces := []
var arenas := []
var shards := []
var movers := []
var zones := []
var places := []
var solids := []
var forks := []
var _last_dark := true
var mechanic := ""
## Never two brittle planks in a row.
var _last_plank_sound := true
var warped := false
var act := 1

## What this map is built from: the region's kit, bent by the act.
var trans := {}
var templates := {}
## Act II: the bridges have lost planks.
var gap_add := 0.0

## The same region is a different place in every act:
##   II  Die Echos: ruined. More pits and broken bridges, wider gaps.
##   III Die Erste Wächterin: the masters' test grounds. Orderly, built
##       stairs and towers, hardly a pit.
##   IV  Das Namenlose: the ground is torn apart, islands everywhere.
##   Ewige Wacht: every map borrows pieces from a second region.
func _act_variant() -> void:
	trans = (kit.trans as Dictionary).duplicate()
	templates = (kit.templates as Dictionary).duplicate()
	if StoryData.is_eternal(stage):
		var other: Dictionary = MapGen.KITS[(MapGen.region(stage) + 1 + rng.randi() % 4) % 5]
		for k: String in other.trans:
			trans[k] = float(trans.get(k, 0)) + float(other.trans[k]) * 0.6
		for k: String in other.templates:
			templates[k] = float(templates.get(k, 0)) + float(other.templates[k]) * 0.6
		return
	match act:
		2:
			for k in ["pit", "bridge"]:
				trans[k] = float(trans.get(k, 0)) * 1.5 + 1.5
			trans["walk"] = float(trans.get("walk", 0)) * 0.5
			templates["scatter"] = float(templates.get("scatter", 0)) + 2.0
			gap_add = 30.0
		3:
			for k in ["pit", "bridge", "islands", "cliff"]:
				if trans.has(k):
					trans[k] = float(trans[k]) * 0.4
			trans["stairs"] = float(trans.get("stairs", 0)) + 3.0
			trans["walk"] = float(trans.get("walk", 0)) + 2.0
			templates["stack"] = float(templates.get("stack", 0)) + 3.0
			templates["stairs"] = float(templates.get("stairs", 0)) + 2.0
			templates["scatter"] = float(templates.get("scatter", 0)) * 0.4
		4:
			trans["islands"] = float(trans.get("islands", 0)) + 4.0
			trans["walk"] = float(trans.get("walk", 0)) * 0.4

## _pick works with whole weights.
func _whole(table: Dictionary) -> void:
	for k: String in table:
		table[k] = maxi(int(roundf(float(table[k]) * 2.0)), 1 if float(table[k]) > 0.0 else 0)

## -- what an idea says about its stretch of the map ---------------------------

## Waves that are fought in it.
var n := 1
## Where one comes in and where one leaves (standing on the ground).
var enter := Vector2.ZERO
var leave := Vector2.ZERO
## 1 = one leaves it to the right, -1 = to the left (the boss waits there).
var out_dir := 1
## Center of the boss arena if it is part of the idea itself (its floor is `leave.y`).
var boss_here := NAN
## One leaves it through a door instead of walking on.
var door_out := false
## The rule of the whole map it brings along: "tide" or "wind" ("" = none).
var weather := ""
## Can the generator turn it round?
var turns := true
## Arenas may be played in any order.
var free_order := false
## Points along the way, dense enough to walk from one to the next: the hint
## arrow, the rescue of a fallen player and the test walker follow them.
var path := []
var rooms := []
var blocks := []
var pools := []
var views := []
var areas := []
var objects := []
## Platform -> group, for those that come and go (platform_group.gd).
var groups := {}
## Is it the first stretch of the map?
var opening := true
## Is it the one before the boss?
var closing := true
## Story stage, not a mix.
var story := true
## Which way one walks at the start.
var start_dir := 1


## seed_value < 0: the dice that belong to the stage number.
func setup(st: int, seed_value: int, waves: int, origin: Vector2) -> void:
	stage = st
	n = waves
	x = origin.x
	y = origin.y
	enter = origin
	rng.seed = st * 7919 + 13 if seed_value < 0 else seed_value
	_fork_rng.seed = rng.seed * 17 + 3
	kit = MapGen.KITS[MapGen.region(st)]
	mechanic = String(kit.mechanic)
	act = StoryData.act(st)
	warped = StoryData.is_warped(st)
	_act_variant()
	if act != 1:
		_whole(trans)
		_whole(templates)


## The idea: lays its stretch from (x, y) on, with `n` waves, and sets `leave`.
func lay() -> void:
	pass


func mark(px: float, py: float) -> void:
	path.append(Vector2(px, py))


## Solid ground. Without `thick` it goes down to the next thing below it.
func ground_at(a: float, b: float, gy: float, more := {}) -> void:
	var g := {"x0": a, "x1": b, "y": gy}
	g.merge(more)
	ground.append(g)


## Every platform from number `from` on belongs to this group (> 0).
func bundle(id: int, from: int) -> void:
	for i in range(from, platforms.size()):
		groups[i] = id
		if String(kinds[i]).begins_with("crumble"):
			kinds[i] = "plat"


func plat(px: float, py: float, w: float, kind := "ledge") -> void:
	platforms.append(Rect2(px, py, w, 24.0))
	kinds.append(kind)


## Wall or ceiling, painted as the stone of the region.
func block(a: float, top: float, b: float, low: float, look := "") -> void:
	solids.append(Rect2(a, top, b - a, low - top))
	blocks.append({"rect": Rect2(a, top, b - a, low - top), "look": look})


## The far wall of a room (RoomArt styles).
func room(a: float, top: float, b: float, low: float, style: String) -> void:
	rooms.append({"rect": Rect2(a, top, b - a, low - top), "style": style})


func view(a: float, top: float, b: float, low: float) -> void:
	views.append(Rect2(a, top, b - a, low - top))


func arena(cx: float, ay: float, half: float, more := {}) -> void:
	var a := {"x": cx, "y": ay, "half": half}
	a.merge(more)
	arenas.append(a)


## Something with its own script (stage.gd PLACES).
func place(kind: String, a: float, b: float, py: float, more := {}) -> void:
	var p := {"kind": kind, "x0": a, "x1": b, "y": py, "extra": 0.0}
	p.merge(more, true)
	places.append(p)


## A barrier from the floor up that opens after `after` waves of this idea.
func gate(gx: float, gy: float, h: float, after: int, more := {}) -> void:
	more["h"] = h
	more["after"] = after
	place("gate", gx, gx + 36.0, gy, more)


## A door one walks into and comes out somewhere else.
func portal(from: Vector2, to: Vector2, after := 0, more := {}) -> void:
	more["to"] = to
	more["after"] = after
	place("portal", from.x - 45.0, from.x + 45.0, from.y, more)


func shard(px: float, py: float) -> void:
	shards.append(Vector2(px, py))


## Hidden chest behind cracked stone (a secret of the stage).
func stash(px: float, py: float) -> void:
	objects.append({"kind": "stash", "look": "", "x": px, "y": py})


func object(kind: String, px: float, py: float, look := "") -> void:
	objects.append({"kind": kind, "look": look, "x": px, "y": py})


func pool(a: float, b: float, py: float, look := "", deep := 260.0) -> void:
	pools.append({"x0": a, "x1": b, "y": py, "look": look, "fall": py + deep})


## Structures of the region on the floor of a room or arena.
func fill(template: String, a: float, b: float, gy: float) -> void:
	var keep := y
	y = gy
	match template:
		"storey":
			_storey(a, b, 0.0)
		"stack":
			_stack((a + b) * 0.5, a, b)
		"stairs":
			_flight(a, b)
		"scatter":
			_scatter(a, b, 0.6)
		"open":
			_scatter(a + 80.0, b - 80.0, 0.3, 420.0)
	y = keep


## One of the structures, never the same twice in a row.
var _last_fill := ""

func fill_any(a: float, b: float, gy: float) -> void:
	_last_fill = _pick(templates.merged({"terrace": 0}, true), _last_fill)
	fill(_last_fill, a, b, gy)


## Start of the stretch, with rock behind one's back.
func begin(w := 420.0, kind := "start") -> void:
	cap(x - 260.0, x, y)
	_flat(w, kind)


## End of the stretch on the cursor: to the boss, or to a rift.
func end_right() -> void:
	if closing:
		leave = Vector2(x, y)
		return
	_flat(360.0, "end")
	leave = Vector2(x - 180.0, y)
	cap(x, x + 260.0, y)


## Which share (0 to 1) of the waves lies behind wave i.
func part(i: int) -> float:
	return float(i) / maxf(1.0, n - 1.0)


## A plain arena on the cursor with structures on it.
func field(half: float, template := "", more := {}) -> void:
	var a := x
	_flat(half * 2.0, "arena")
	arena(a + half, y, half, more)
	if template == "":
		fill_any(a + 130.0, x - 130.0, y)
	elif template != "none":
		fill(template, a + 130.0, x - 130.0, y)


## The world ends here: rock up to far above the ground.
func cap(a: float, b: float, gy: float) -> void:
	block(a, gy - 1500.0, b, gy + 600.0)


## Ledges in zigzag from gy up to a floor at top_y, inside a..b.
func climb_ledges(a: float, b: float, gy: float, top_y: float, kind := "ledge") -> void:
	var steps := int(ceilf((gy - top_y) / 126.0))
	var rise := (gy - top_y) / float(steps)
	var w := minf(150.0, (b - a) * 0.55)
	for i in range(1, steps):
		var left := i % 2 == 1
		var px := a if left else b - w
		plat(px, gy - rise * i, w, kind)
		mark(px + w * 0.5, gy - rise * i)


## Fills in what follows from the rest. Called once, after lay().
func finish() -> void:
	for pc: Dictionary in pieces:
		if pc.kind in ["pit", "bridge"]:
			pool(pc.x0, pc.x1, float(pc.y) + 60.0, "", 460.0)
	ground = _merged()
	for g: Dictionary in ground:
		if g.has("thick"):
			continue
		for o: Dictionary in ground:
			if o != g and not g.has("look") and o.x1 > g.x0 + 1.0 and o.x0 < g.x1 - 1.0 and o.y > g.y + 150.0:
				g["thick"] = 90.0
				break


func bounds() -> Rect2:
	var r := Rect2(enter, Vector2.ZERO)
	for g: Dictionary in ground:
		r = r.expand(Vector2(g.x0, g.y)).expand(Vector2(g.x1, g.y))
	for s: Rect2 in solids + platforms:
		r = r.merge(s)
	for p: Dictionary in pools:
		r = r.expand(Vector2(p.x0, p.y)).expand(Vector2(p.x1, p.y))
	return r


## The same stretch the other way round.
func mirror() -> void:
	_change(func(v: Variant, key: String) -> Variant: return MapGen.moved(v, key, Vector2(enter.x * 2.0, 0.0), true))
	ground.reverse()
	out_dir = -out_dir
	start_dir = -start_dir


func shift(d: Vector2) -> void:
	_change(func(v: Variant, key: String) -> Variant: return MapGen.moved(v, key, d, false))


const LISTS := ["ground", "platforms", "pieces", "arenas", "shards", "movers", "zones", "places", "solids", "forks",
	"path", "rooms", "blocks", "pools", "views", "areas", "objects"]


func _change(f: Callable) -> void:
	for key: String in LISTS:
		set(key, f.call(get(key), key))
	enter = f.call(enter, "")
	leave = f.call(leave, "")
	boss_here = f.call(boss_here, "x")


## Every master fights on his own ground: [dx from the center, height
## above the ground, width]. Always sound footing, always symmetric
## enough that neither side is a trap.
const BOSS_ARENAS := [
	# Ascheheim: the village square, a roof on each side, the bell house.
	[[-620.0, 140.0, 300.0], [320.0, 140.0, 300.0], [-130.0, 264.0, 260.0]],
	# Nebelhafen: the admiral's deck with two mast tops.
	[[-330.0, 140.0, 660.0], [-520.0, 266.0, 150.0], [370.0, 266.0, 150.0]],
	# Sonnenfeste: terraces up to the throne gallery.
	[[-760.0, 120.0, 200.0], [-540.0, 240.0, 220.0], [560.0, 120.0, 200.0], [320.0, 240.0, 220.0], [-150.0, 360.0, 300.0]],
	# Waldtempel: branches at two heights, nothing to hide behind.
	[[-700.0, 140.0, 160.0], [-430.0, 260.0, 150.0], [-150.0, 150.0, 170.0], [120.0, 270.0, 150.0], [400.0, 145.0, 160.0], [640.0, 262.0, 150.0]],
	# Himmelsriss: islands around the rift.
	[[-640.0, 150.0, 190.0], [-300.0, 270.0, 180.0], [110.0, 270.0, 180.0], [450.0, 150.0, 190.0], [-90.0, 400.0, 180.0]],
]

## The masters' platforms around c, on ground at height 0 (or gy).
func _boss_arena(c: float, gy := 0.0) -> void:
	var region := MapGen.region(stage)
	var keep := mechanic
	mechanic = ""   # nothing brittle under a boss
	for p: Array in BOSS_ARENAS[region]:
		_plat(Rect2(c + float(p[0]), gy - float(p[1]), float(p[2]), 24), "island" if region == 4 else "plat")
	mechanic = keep

# -- helpers -----------------------------------------------------------

## Weighted pick from {name: weight}, never the same twice in a row.
func _pick(table: Dictionary, last: String) -> String:
	var total := 0
	for k: String in table:
		if k != last:
			total += int(table[k])
	var roll := rng.randi() % maxi(total, 1)
	for k: String in table:
		if k == last:
			continue
		roll -= int(table[k])
		if roll < 0:
			return k
	return String(table.keys()[0])

func _flat(w: float, kind: String) -> void:
	ground.append({"x0": x, "x1": x + w, "y": y})
	pieces.append({"kind": kind, "x0": x, "x1": x + w, "y": y})
	mark(x + 40.0, y)
	if w > 700.0:
		mark(x + w * 0.5, y)
	x += w
	mark(x - 40.0, y)

func _plat(r: Rect2, kind: String) -> void:
	# Never two platforms in (almost) the same place.
	for o: Rect2 in platforms:
		if o.grow_individual(30.0, 70.0, 30.0, 70.0).intersects(r):
			return
	if mechanic == "crumble" and stage > 1:
		# Brittle roofs: upper floors (never the first one above the
		# ground, so there is always sound footing) and bridge planks.
		var share := 0.3 + (0.15 if act == 2 else 0.0)
		if kind == "plat" and r.position.y < y - 180.0 and rng.randf() < share:
			kind = "crumble"
		elif kind == "plank" and _last_plank_sound and rng.randf() < share + 0.1:
			kind = "crumble_plank"
		if kind == "plank" or kind == "crumble_plank":
			_last_plank_sound = kind == "plank"
	elif mechanic == "wind" and kind == "island":
		# Rift islands: some give way, never two in a row.
		if _last_plank_sound and rng.randf() < 0.28:
			kind = "crumble_island"
		_last_plank_sound = kind == "island"
	platforms.append(r)
	kinds.append(kind)

## Direction for a height change that keeps the ground inside its band:
## -1 = up, 1 = down.
func _dir(amount: float) -> float:
	if y - amount < MapGen.Y_MIN:
		return 1.0
	if y + amount > MapGen.Y_MAX:
		return -1.0
	return -1.0 if rng.randf() < 0.5 else 1.0

## Neighboring ground of the same height becomes one piece of collision.
func _merged() -> Array:
	var out := []
	for g: Dictionary in ground:
		if not out.is_empty() and g.size() == 3 and out[-1].size() == 3 and is_equal_approx(out[-1].x1, g.x0) and is_equal_approx(out[-1].y, g.y):
			out[-1].x1 = g.x1
		else:
			out.append(g.duplicate())
	return out

# -- transitions -------------------------------------------------------

func _transition(kind: String) -> void:
	match kind:
		"stairs":
			_stairs(rng.randi_range(2, 4), _dir(256.0))
		"cliff":
			_cliff()
		"pit":
			_pit()
		"bridge":
			_bridge()
		"islands":
			_islands()
		_:
			_flat(rng.randf_range(280.0, 440.0), "walk")

func _stairs(n: int, dir: float) -> void:
	var x0 := x
	for i in n:
		y += dir * 64.0
		ground.append({"x0": x, "x1": x + 150.0, "y": y})
		mark(x + 90.0, y)
		x += 150.0
	pieces.append({"kind": "stairs", "x0": x0, "x1": x, "y": y})

## A wall of 170-250 px. Upward there are ledges to climb it; downward
## it is a drop.
func _cliff() -> void:
	var h := rng.randf_range(170.0, 250.0)
	var dir := _dir(h)
	var x0 := x
	_flat(240.0, "walk")
	if dir < 0.0:
		var steps := 2 if h > 200.0 else 1
		for i in steps:
			var ly := y - h * float(i + 1) / float(steps + 1)
			_plat(Rect2(x - 170.0 - (steps - 1 - i) * 150.0, ly, 140.0, 24), "ledge")
			mark(x - 100.0 - (steps - 1 - i) * 150.0, ly)
	y += dir * h
	ground.append({"x0": x, "x1": x + 220.0, "y": y})
	if dir > 0.0:
		# Ledges on the high side's wall, for the way back up.
		_plat(Rect2(x + 30.0, y - h * 0.5, 140.0, 24), "ledge")
	mark(x + 120.0, y)
	x += 220.0
	pieces.append({"kind": "cliff", "x0": x0, "x1": x, "y": y})

## A gap in the ground. Wide ones have a stepping stone.
func _pit() -> void:
	var w := rng.randf_range(220.0, 380.0)
	var x0 := x
	if mechanic == "tide" and stage > 2 and rng.randf() < 0.6:
		# A wide stretch of water, crossed on a crane platform.
		w = rng.randf_range(460.0, 620.0)
		movers.append({"rect": Rect2(x + 40.0, y, 140.0, 22), "travel": Vector2(w - 220.0, 0.0),
			"period": rng.randf_range(5.0, 7.0), "phase": rng.randf()})
	elif w > 270.0:
		_plat(Rect2(x + w * 0.5 - 55.0, y + rng.randf_range(-20.0, 30.0), 110.0, 24), "stone")
	x += w
	pieces.append({"kind": "pit", "x0": x0, "x1": x, "y": y})
	var dy: float = [0.0, 0.0, -64.0, 64.0][rng.randi() % 4]
	if y + dy >= MapGen.Y_MIN and y + dy <= MapGen.Y_MAX:
		y += dy
	_flat(180.0, "walk")

## A long pit with a broken bridge: planks with gaps between them.
func _bridge() -> void:
	var w := rng.randf_range(520.0, 780.0)
	var x0 := x
	var px := x + rng.randf_range(10.0, 50.0)
	while px < x + w - 60.0:
		var pw := rng.randf_range(110.0, 170.0)
		pw = minf(pw, x + w - px)
		var sag := sin((px + pw * 0.5 - x) / w * PI) * 26.0
		_plat(Rect2(px, y + sag, pw, 20), "plank")
		mark(px + pw * 0.5, y + sag)
		px += pw + rng.randf_range(60.0, 115.0) + gap_add
	x += w
	pieces.append({"kind": "bridge", "x0": x0, "x1": x, "y": y})
	_flat(160.0, "walk")

## No ground at all for a long way, only islands at changing heights.
func _islands() -> void:
	var w := rng.randf_range(720.0, 1050.0)
	var x0 := x
	var px := x + rng.randf_range(70.0, 110.0)
	var iy := y
	var lift := false
	while px < x + w - 120.0:
		var pw := rng.randf_range(130.0, 200.0)
		iy = clampf(iy + rng.randf_range(-80.0, 80.0), y - 150.0, y + 60.0)
		if mechanic == "wind" and not lift and px > x + w * 0.3 and rng.randf() < 0.5:
			# One island of the stretch drifts up and down.
			lift = true
			movers.append({"rect": Rect2(px, iy, pw, 24), "travel": Vector2(0.0, -80.0),
				"period": rng.randf_range(4.0, 6.0), "phase": rng.randf(), "look": "island"})
		else:
			_plat(Rect2(px, iy, pw, 24), "island")
		mark(px + pw * 0.5, iy)
		px += pw + rng.randf_range(90.0, 150.0)
	x += w
	pieces.append({"kind": "pit", "x0": x0, "x1": x, "y": y})
	_flat(180.0, "walk")

## Stairs back to height 0 for the boss.
func _level_out() -> void:
	if absf(y) < 1.0:
		return
	var n := int(ceilf(absf(y) / 64.0))
	var step := -y / float(n)
	var x0 := x
	for i in n:
		y = 0.0 if i == n - 1 else y + step
		ground.append({"x0": x, "x1": x + 150.0, "y": y})
		mark(x + 90.0, y)
		x += 150.0
	pieces.append({"kind": "stairs", "x0": x0, "x1": x, "y": y})

## Sky tower: zigzag stairs of platforms far above the ground, a
## Leerenkristall on top.
func _tower_piece() -> void:
	var x0 := x
	_flat(620.0, "tower")
	var tiers := 6 + mini(stage / 3, 2) + int(kit.tiers) + (1 if warped else 0)
	var ty := y - rng.randf_range(130.0, 146.0)
	var side := 1.0
	var px := x0 + 200.0
	for i in tiers:
		var w := rng.randf_range(kit.tower_w[0], kit.tower_w[1])
		_plat(Rect2(px, ty, w, 24), "tower")
		if i == tiers - 1 or ty - MapGen.TOWER_STEP < MapGen.TOWER_TOP_LIMIT:
			shards.append(Vector2(px + w * 0.5, ty - 40.0))
			break
		px += side * rng.randf_range(150.0, 190.0)
		side = -side
		ty -= MapGen.TOWER_STEP + rng.randf_range(-8.0, 6.0)

# -- three ways to go ----------------------------------------------------

## The forks have their own dice.
var _fork_rng := RandomNumberGenerator.new()

const ROOM_W := ObjectData.ROOM_W
const HOLE_W := 180.0
const EXIT_W := 230.0

## Above: a run over the roofs, light gates throw you from one to the next.
## Middle: the plain path. Below: a tunnel with jets, and next to one of
## its ends a walled-up treasure room (ObjectData adds the wall).
func _fork(i: int) -> void:
	var r := _fork_rng
	var x0 := x
	var tunnel := r.randf_range(1050.0, 1250.0)
	var room_left := r.randf() < 0.5
	_flat(300.0, "fork")
	var room := x
	if room_left:
		_under(ROOM_W, true)
	var hole := x
	_under(HOLE_W, false)
	var tunnel_x := x
	_under(tunnel, true)
	var out := x
	_under(EXIT_W, false)
	# Steps up, and planks over the shaft: the path goes on across them.
	for s: Rect2 in [Rect2(out, y + 180.0, 85.0, 18.0), Rect2(out + EXIT_W - 85.0, y + 90.0, 85.0, 18.0), Rect2(out, y, EXIT_W, 20.0)]:
		platforms.append(s)
		kinds.append("plank")
	if not room_left:
		room = x
		_under(ROOM_W, true)
	_flat(300.0, "fork")
	var vents := []
	if stage > 1:
		for k in 3:
			vents.append(tunnel_x + tunnel * (0.2 + 0.3 * k) + r.randf_range(-40.0, 40.0))
	var low := []
	for k in 6:
		low.append(Vector2(tunnel_x + tunnel * (0.08 + 0.168 * k), y + MapGen.DEEP - 46.0 - 50.0 * float(k % 2)))

	# The upper route.
	var kind := "island" if MapGen.region(stage) == 4 else "tower"
	for s: Rect2 in [Rect2(x0 + 30.0, y - 130.0, 150.0, 24.0), Rect2(x0 + 200.0, y - 255.0, 150.0, 24.0)]:
		platforms.append(s)
		kinds.append(kind)
	var gates := []
	var high := []
	var px := x0 + 390.0
	var py := y - 375.0
	while true:
		var w := r.randf_range(190.0, 240.0)
		var last := px + w > x - 260.0
		if last:
			w = maxf(180.0, x - 40.0 - px)
		platforms.append(Rect2(px, py, w, 24.0))
		kinds.append(kind)
		if last:
			break
		gates.append(Vector2(px + w - 26.0, py - 56.0))
		var gap := r.randf_range(270.0, 330.0)
		var ny := clampf(py + r.randf_range(-50.0, 60.0), y - 440.0, y - 340.0)
		for k in 3:
			var u := 0.25 + 0.25 * k
			high.append(Vector2(px + w + gap * u, lerpf(py, ny, u) - 60.0 - sin(u * PI) * 70.0))
		px += w + gap
		py = ny
	pieces.append({"kind": "route", "x0": x0, "x1": x, "y": y})
	forks.append({"kind": "fork", "n": i, "x0": x0, "x1": x, "y": y, "hole": hole, "tunnel": tunnel_x, "out": out,
		"room": room, "room_left": room_left, "vents": vents, "gates": gates, "high": high, "low": low,
		"slabs": [Vector2(room - (7.0 if room_left else 0.0), room + ROOM_W + (0.0 if room_left else 7.0)), Vector2(tunnel_x, tunnel_x + tunnel)]})

## Ground with a tunnel in it; `roofed`: the path goes on above.
func _under(w: float, roofed: bool) -> void:
	ground.append({"x0": x, "x1": x + w, "y": y + MapGen.DEEP, "lid": y})
	if roofed:
		solids.append(Rect2(x, y, w, MapGen.SLAB))
	x += w

# -- the big places (scripts/world/places) -------------------------------

const CLIMB_W := 640.0
const WALL := 40.0
const DOOR := 150.0

## A shaft one climbs inside, in through a door, out over the far wall:
## the burning bell tower and the giant tree.
func _climb(kind: String) -> void:
	var x0 := x
	_flat(CLIMB_W, "climb")
	var h := 124.0 * 6.0
	var bounce := []
	var left := x0 + WALL + 16.0
	var right := x0 + CLIMB_W - WALL - 16.0
	if kind == "giant_tree":
		# Three branches far apart; mushrooms throw you up to the next.
		h = 860.0
		for i in 3:
			var on_left := i % 2 == 1
			var by := y - 300.0 * i
			var w := 300.0
			if i > 0:
				platforms.append(Rect2(left if on_left else right - w, by, w, 24))
				kinds.append("branch")
			if i > 0:
				mark(left + 90.0 if on_left else right - 90.0, by)
			# It stands at the inner end, below the gap to the next one.
			bounce.append(Vector2(x0 + CLIMB_W * 0.5 + (-20.0 if on_left else 20.0) if i > 0 else x0 + CLIMB_W * 0.66, by))
			mark(bounce[-1].x, by)
		platforms.append(Rect2(right - 190.0, y - h, 190.0, 24))
		kinds.append("branch")
		mark(right - 95.0, y - h)
	else:
		for i in 6:
			var w := 190.0
			var px: float = left if i % 2 == 0 else right - w
			var brittle := i % 3 == 1 and stage > 1
			if i == 5:
				w = 260.0
				px = right - w
			mark(px + w * 0.5, y - 124.0 * (i + 1))
			platforms.append(Rect2(px, y - 124.0 * (i + 1), w, 22))
			kinds.append("crumble_plank" if brittle else "plank")
			# A narrow beam in the middle: a way for those who miss.
			if i % 2 == 1 and i < 5:
				platforms.append(Rect2(x0 + CLIMB_W * 0.5 - 45.0, y - 124.0 * i - 62.0, 90.0, 20))
				kinds.append("plank")
	solids.append(Rect2(x0, y - h - 90.0, WALL, h + 90.0 - DOOR))
	solids.append(Rect2(x0 + CLIMB_W - WALL, y - h, WALL, h))
	places.append({"kind": kind, "x0": x0, "x1": x, "y": y, "h": h, "bounce": bounce, "extra": 14.0})
	# The way down outside.
	var ox := x
	for i in 3:
		mark(ox + 80.0 + i * 120.0, y - h + 170.0 + i * 180.0)
	_flat(420.0, "walk_out")
	for i in 3:
		platforms.append(Rect2(ox + 20.0 + i * 120.0, y - h + 170.0 + i * 180.0, 120.0, 22))
		kinds.append("ledge")

## A chasm so deep that one falls for seconds, between debris, and is
## spat out on the other side.
func _rift_fall() -> void:
	var x0 := x
	var w := 760.0
	var depth := 3000.0
	x += w
	pieces.append({"kind": "shaft", "x0": x0, "x1": x, "y": y})
	solids.append(Rect2(x0 - 60.0, y + 40.0, 60.0, depth + 900.0))
	solids.append(Rect2(x, y + 40.0, 60.0, depth + 900.0))
	var rocks := []
	var motes := []
	var dy := 420.0
	var lane := rng.randi() % 3
	while dy < depth - 350.0:
		# One lane is free, the light leads there.
		var next := clampi(lane + (1 if rng.randf() < 0.5 else -1), 0, 2)
		if next == lane:
			next = 1
		lane = next
		for l in 3:
			if l != lane and rng.randf() < 0.8:
				rocks.append(Vector3(x0 + 127.0 + l * 253.0 + rng.randf_range(-45.0, 45.0), y + dy + rng.randf_range(-50.0, 50.0), rng.randf_range(38.0, 66.0)))
		for k in 3:
			motes.append(Vector2(x0 + 127.0 + lane * 253.0, y + dy - 70.0 + k * 70.0))
		dy += rng.randf_range(300.0, 360.0)
	places.append({"kind": "rift_fall", "x0": x0, "x1": x, "y": y, "depth": depth, "rocks": rocks, "motes": motes, "extra": 8.0})
	_flat(300.0, "walk_out")

## A wave fought on a ship at sea, with a raised deck at both ends.
func _ship() -> void:
	var gap := 170.0
	x += gap
	var x0 := x
	var half := MapGen.ARENA_HALF
	ground.append({"x0": x, "x1": x + half * 2.0, "y": y, "look": "ship"})
	mark(x0 + 60.0, y)
	x += half * 2.0
	mark(x0 + half, y)
	mark(x - 60.0, y)
	pieces.append({"kind": "arena", "x0": x0, "x1": x, "y": y, "template": "ship"})
	pool(x0 - gap, x + gap, y + 60.0, "water", 460.0)
	arenas.append({"x": x0 + half, "y": y, "half": half})
	for r: Array in [[20.0, 128.0, 330.0], [1050.0, 128.0, 330.0], [380.0, 262.0, 210.0], [820.0, 262.0, 210.0], [600.0, 392.0, 200.0]]:
		platforms.append(Rect2(x0 + r[0], y - r[1], r[2], 24))
		kinds.append("deck")
	places.append({"kind": "storm_ship", "x0": x0, "x1": x, "y": y, "extra": 0.0})
	x += gap
	_flat(220.0, "walk")

## A wave fought in a hall of mirrors: turn them and the sunbeam wanders.
func _mirror_hall() -> void:
	var x0 := x
	var half := MapGen.ARENA_HALF
	_flat(half * 2.0, "arena")
	pieces[-1]["template"] = "mirrors"
	arenas.append({"x": x0 + half, "y": y, "half": half})
	for r: Array in [[90.0, 140.0, 270.0], [1040.0, 140.0, 270.0], [560.0, 266.0, 280.0]]:
		platforms.append(Rect2(x0 + r[0], y - r[1], r[2], 24))
		kinds.append("plat")
	# [x, height of the disc]. The sun comes down on the middle one.
	places.append({"kind": "mirror_hall", "x0": x0, "x1": x, "y": y, "extra": 0.0,
		"mirrors": [Vector2(x0 + 700.0, y - 330.0), Vector2(x0 + 225.0, y - 200.0), Vector2(x0 + 1175.0, y - 200.0),
			Vector2(x0 + 470.0, y - 62.0), Vector2(x0 + 930.0, y - 62.0)]})

# -- arenas ------------------------------------------------------------

## Flat ground for one wave, with the region's structures on it. The
## structures are one-way: everyone can jump up through them.
func _arena(template: String) -> void:
	var x0 := x
	# Close quarters, the usual size, or a wide field.
	var half: float = [560.0, MapGen.ARENA_HALF, MapGen.ARENA_HALF, 880.0][rng.randi() % 4] if stage > 1 else MapGen.ARENA_HALF
	if template == "terrace":
		_terrace()
		return
	_flat(half * 2.0, "arena")
	pieces[-1]["template"] = template
	arenas.append({"x": x0 + half, "y": y, "half": half})
	_zones(x0, x0 + half * 2.0, arenas.size())
	var a := x0 + 150.0
	var b := x0 + half * 2.0 - 150.0
	# Act IV: more debris in the air. Act III: the masters keep it tidy.
	var extra := 0.25 if warped else (-0.15 if act == 3 else 0.0)
	match template:
		"storey":
			_storey(a, b, extra)
		"stack":
			_stack((a + b) * 0.5, a, b)
		"stairs":
			_flight(a, b)
		"scatter":
			_scatter(a, b, 0.6 + extra)
		_:
			_scatter(a + 120.0, b - 120.0, 0.3 + extra, 420.0)

## Ground with steps in it: a hollow, a mound or a flight of terraces.
func _terrace() -> void:
	var x0 := x
	var half := MapGen.ARENA_HALF
	var base := y
	var up := 66.0
	var form: Array = [[-1, 0, -1], [0, -1, 0], [-1, 0, 1], [1, 0, -1]][rng.randi() % 4]
	if form.has(1) and y + up > MapGen.Y_MAX:
		form = [-1, 0, -1]
	var widths := [430.0, 540.0, 430.0]
	var base_mid := base + up * float(form[1])
	for i in 3:
		y = base + up * float(form[i])
		ground.append({"x0": x, "x1": x + widths[i], "y": y})
		# One or two storeys on every terrace.
		var w := rng.randf_range(kit.w[0], minf(kit.w[1], 330.0))
		var px := x + (float(widths[i]) - w) * rng.randf_range(0.25, 0.75)
		_plat(Rect2(px, y - 140.0, w, 24), "plat")
		if rng.randf() < 0.6:
			var nw := minf(rng.randf_range(kit.up_w[0], kit.up_w[1]), w)
			_plat(Rect2(px + (w - nw) * rng.randf(), y - 140.0 - _up(), nw, 24), "plat")
		x += widths[i]
	pieces.append({"kind": "arena", "x0": x0, "x1": x, "y": base_mid, "template": "terrace"})
	arenas.append({"x": x0 + half, "y": base_mid, "half": half})

## The region's rule inside arena number n (1 = first of the stage).
func _zones(a: float, b: float, n: int) -> void:
	match mechanic:
		"sun":
			if rng.randf() < 0.65:
				var w := rng.randf_range(260.0, 400.0)
				var sx := rng.randf_range(a + 180.0, b - 180.0 - w)
				zones.append({"kind": "sand", "x0": sx, "x1": sx + w, "y": y})
			if n > 1 and rng.randf() < 0.6:
				zones.append({"kind": "sun", "x0": a + 60.0, "x1": b - 60.0, "y": y,
					"period": rng.randf_range(9.0, 12.0), "phase": rng.randf()})
		"dark":
			# Never the first arena, never two in a row.
			var dark := n > 1 and not _last_dark and rng.randf() < 0.7
			if dark:
				zones.append({"kind": "dark", "x0": a - 80.0, "x1": b + 80.0, "y": y})
			_last_dark = dark

func _up() -> float:
	return rng.randf_range(MapGen.STEP[0], MapGen.STEP[1])

## Structures side by side, some with one or two more levels.
func _scatter(a: float, b: float, up: float, gap := 0.0) -> void:
	var px := a + rng.randf_range(0.0, 80.0)
	while px < b - 120.0:
		var w := minf(rng.randf_range(kit.w[0], kit.w[1]), b - px)
		var py := y - rng.randf_range(132.0, 148.0)
		_plat(Rect2(px, py, w, 24), "plat")
		var ux := px
		var uw := w
		for k in 2:
			if rng.randf() >= up * (1.0 if k == 0 else 0.6):
				break
			var nw := minf(rng.randf_range(kit.up_w[0], kit.up_w[1]), uw)
			ux += (uw - nw) * rng.randf()
			py -= _up()
			_plat(Rect2(ux, py, nw, 24), "plat")
			uw = nw
		px += w + rng.randf_range(110.0, 230.0) + gap

## An upper floor across the whole arena with gaps to drop through, and
## a few pieces of a second floor above it.
func _storey(a: float, b: float, extra: float) -> void:
	var px := a
	var floor_y := y - rng.randf_range(136.0, 148.0)
	while px < b - 160.0:
		var w := minf(rng.randf_range(300.0, 460.0), b - px)
		_plat(Rect2(px, floor_y, w, 24), "plat")
		if w > 200.0 and rng.randf() < 0.55 + extra:
			var nw := rng.randf_range(kit.up_w[0], kit.up_w[1])
			_plat(Rect2(px + (w - nw) * rng.randf(), floor_y - _up(), nw, 24), "plat")
		px += w + rng.randf_range(120.0, 180.0)

## One tall structure in the middle (three levels), small ones beside it.
func _stack(c: float, a: float, b: float) -> void:
	var py := y - rng.randf_range(132.0, 146.0)
	var w := rng.randf_range(480.0, 580.0)
	for k in 3:
		_plat(Rect2(c - w * 0.5, py, w, 24), "plat")
		py -= _up()
		w -= rng.randf_range(150.0, 190.0)
	for side in [-1.0, 1.0]:
		if rng.randf() < 0.7:
			var sw := rng.randf_range(kit.up_w[0], kit.up_w[1])
			var sx: float = c + float(side) * rng.randf_range(400.0, 480.0) - sw * 0.5
			_plat(Rect2(clampf(sx, a, b - sw), y - rng.randf_range(132.0, 146.0), sw, 24), "plat")

## A flight of big steps up to a long gallery, from the left or the right.
func _flight(a: float, b: float) -> void:
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	var px := a if dir > 0.0 else b
	var py := y
	var n := rng.randi_range(3, 4)
	for k in n:
		py -= _up()
		var w := rng.randf_range(kit.w[0], kit.w[1])
		_plat(Rect2(px if dir > 0.0 else px - w, py, w, 24), "plat")
		px += dir * (w * 0.8 + rng.randf_range(10.0, 50.0))
	# Gallery on top, reaching toward the other side.
	var gw := rng.randf_range(340.0, 460.0)
	var gx := px if dir > 0.0 else px - gw
	gx = clampf(gx, a, b - gw)
	_plat(Rect2(gx, py - _up() * 0.0, gw, 24), "plat")
	# Something low on the far side, so that side is not empty.
	var fw := rng.randf_range(kit.w[0], kit.w[1])
	var fx := (b - fw - 60.0) if dir > 0.0 else (a + 60.0)
	_plat(Rect2(fx, y - rng.randf_range(132.0, 146.0), fw, 24), "plat")
