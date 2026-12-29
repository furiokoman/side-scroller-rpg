extends Node
## The groups of enemies of a stage (StageData `waves`, one per arena of the
## map). All of them stand on the map from the start. A group wakes when a
## player comes close, attacks it or has run past it, and then it follows him
## (scripts/enemies/enemy_roaming.gd). Only what a map rebuilds for the next
## fight (`late`: the throne room, the lift) comes when it is its turn; it is
## counted from the start as well.
##
## Runs on the host; a guest mirrors the enemies and gets the number that is
## left.

const START_CLEAR := 700.0   # nobody stands closer to where one starts
const FIRST_CLEAR := 1000.0  # ... in stage 1, where one learns to walk first
const SIGHT := Vector2(560.0, 260.0)
const CALL := 520.0          # so far a woken one alarms the others
const FAR := 1800.0          # beyond that they cost nothing (Enemy.doze)
const LATE_EVERY := 0.35
const MOST := 16             # so many fight at once at most, the rest waits
const IN_SIGHT := 10         # ... of which so many are to be seen, more or less

var director: Node2D
var layout: Dictionary
## Group -> true once it has noticed somebody.
var met := {}
## Guest: how many the host says are left.
var net_left := -1

var _members: Array = []     # per group, the living
var _filled := false
var _n := 0
var _past := -1.0
var _fight_t := 0.0
var _late_t := 0.0
var _limit := MOST


## Living enemies of the stage, the boss and his helpers not counted.
func left() -> int:
	if net_left >= 0:
		return net_left
	var n := 0
	for g: Array in _members:
		n += g.size()
	return n


func tick(delta: float) -> void:
	if not _filled:
		_fill()
	_n += 1
	var who := _players()
	if who.is_empty():
		return
	_tick_late(delta, who)
	if _n % 20 == 0:
		_run_past(who)
	for i in _members.size():
		if (i + _n) % 6 == 0 and not _arena(i).has("late"):
			_look(i, who)
	_fight_t -= delta
	if _fight_t <= 0.0:
		_fight_t = 0.25
		_share_out(who)


func _players() -> Array:
	return ([director.player] + get_tree().get_nodes_in_group("remote_player")).filter(func(p: Node2D) -> bool: return is_instance_valid(p) and p.is_alive())


func _arena(i: int) -> Dictionary:
	return layout.arenas[i]


# ---------------------------------------------------------------------------
# Setting them down
# ---------------------------------------------------------------------------

func _fill() -> void:
	_filled = true
	var most := 0
	for i in layout.waves.size():
		_members.append([])
		var keys: Array = layout.waves[i].enemies.duplicate()
		most = maxi(most, keys.size())
		_place(i, keys)
	# Whoever runs past everybody has a bit more after him than a group.
	_limit = clampi(most + 2, 5, MOST)


func _place(i: int, keys: Array) -> void:
	var a := _arena(i)
	var ground := _floor_spots(a)
	var perches := _perches(a)
	var ahead: Array = [] if a.has("late") or a.has("tight") else _way_spots(i)
	keys.shuffle()
	# Nobody who stays where he is waits on the way: he would be left behind.
	var stay := keys.filter(func(k: String) -> bool: return k.trim_suffix("!") in ["turret", "grabber"])
	keys = keys.filter(func(k: String) -> bool: return not k in stay) + stay
	var scouts := mini(mini(keys.size() / 4, ahead.size()), keys.size() - stay.size())
	var on_floor := keys.size() - scouts
	for k in keys.size():
		var e: Enemy = director.make(keys[k])
		var ai: String = e.data.ai
		var at: Vector2
		if k < scouts:
			at = ahead[k]
		elif ai in ["ranged", "bomber", "shaman", "turret"] and not perches.is_empty() and randf() < 0.65:
			at = perches.pop_at(randi() % perches.size())
		elif ground.is_empty():
			at = Vector2(a.x, a.y)
		else:
			# Spread over the whole ground, not in a row.
			at = ground[clampi(int((k - scouts + randf_range(0.15, 0.85)) * ground.size() / on_floor), 0, ground.size() - 1)]
		_set_down(e, i, at)
		# Swarm types (wisps) come as a small group.
		for j in int(e.data.get("swarm", 1)) - 1:
			var m: Enemy = director.make(String(keys[k]).trim_suffix("!"))
			_set_down(m, i, at + Vector2((j + 1) * (44.0 if j % 2 == 0 else -44.0), -26.0 * (j + 1)))


func _set_down(e: Enemy, i: int, at: Vector2) -> void:
	e.awake = false
	e.home = at + (Vector2(0, -minf(float(e.data.get("hover", 120.0)), 170.0)) if e._is_flyer() else Vector2.ZERO)
	e.position = e.home
	e.way = MapGen.way_index(at)
	e.facing = -1.0 if randf() < 0.5 else 1.0
	e._spawn_t = e.SPAWN_TIME
	e._anim = randf() * 10.0
	if e._is_flyer():
		e.stroll = 30.0
	elif not e.rooted_type() and _level(at, 60.0):
		e.stroll = 38.0
	_add(e, i)
	e.doze(true)


func _add(e: Enemy, i: int) -> void:
	e.grp = i
	e.woke.connect(_on_woke)
	_members[i].append(e)
	director.add_child(e)


## Somebody new in a group that is fighting already.
func join(e: Enemy, i: int) -> void:
	_add(e, i)


## Ground all around `at`, at the same height and with nothing in the way?
func _level(at: Vector2, w: float) -> bool:
	for dx: float in [-w, w]:
		var g := MapGen.built_at(at.x + dx, at.y - 40.0)
		if g.is_empty() or absf(float(g.get("lid", g.y)) - at.y) > 2.0:
			return false
	var box := Rect2(at.x - w, at.y - 104.0, w * 2.0, 96.0)
	return not layout.solids.any(func(r: Rect2) -> bool: return r.intersects(box))


func _too_near(at: Vector2) -> bool:
	var s: Vector2 = layout.start
	return absf(at.x - s.x) < (FIRST_CLEAR if GameState.stage == 1 else START_CLEAR) and absf(at.y - s.y) < 400.0


func _floor_spots(a: Dictionary) -> Array:
	var out := []
	var x: float = float(a.x) - float(a.half) + 70.0
	while x < float(a.x) + float(a.half) - 60.0:
		var g := MapGen.built_at(x, float(a.y) - 40.0)
		if not g.is_empty():
			var at := Vector2(x, g.get("lid", g.y))
			if absf(at.y - float(a.y)) < 140.0 and _level(at, 34.0) and not _too_near(at):
				out.append(at)
		x += 40.0
	return out


## Roofs, masts and galleries of the arena where a shooter can stand.
func _perches(a: Dictionary) -> Array:
	var out := []
	for i in layout.platforms.size():
		var r: Rect2 = layout.platforms[i]
		var c := Vector2(r.get_center().x, r.position.y)
		var up := float(a.y) - c.y
		if String(layout.kinds[i]) in ["plat", "plank", "deck"] and not layout.groups.has(i) and r.size.x > 140.0 \
				and absf(c.x - float(a.x)) < float(a.half) - 70.0 and up > 100.0 and up < 430.0 and not _too_near(c):
			out.append(c)
	return out


## Places along the way to the arena, on wide open ground.
func _way_spots(i: int) -> Array:
	var out := []
	var way: Array = layout.path
	var a := _arena(i)
	var to := MapGen.way_index(Vector2(a.x, a.y))
	var from := 0
	if i > 0:
		from = MapGen.way_index(Vector2(_arena(i - 1).x, _arena(i - 1).y), to)
	for k in range(from, to):
		var p: Vector2 = way[k]
		var q: Vector2 = way[k + 1]
		if absf(p.y - q.y) > 3.0 or absf(p.x - q.x) > 1200.0 or MapGen.leads_away(p, q):
			continue
		var n := int(absf(q.x - p.x) / 60.0)
		for j in n:
			var at := p.lerp(q, (j + 0.5) / n)
			var g := MapGen.built_at(at.x, at.y - 40.0)
			if g.is_empty() or g.has("own") or absf(float(g.get("lid", g.y)) - at.y) > 2.0 or not _level(at, 70.0) or _too_near(at) or _taken(at):
				continue
			if out.all(func(o: Vector2) -> bool: return o.distance_to(at) > 220.0):
				out.append(at)
	out.shuffle()
	return out


## In an arena, a doorway or a place with a script of its own?
func _taken(at: Vector2) -> bool:
	if absf(at.x - float(layout.boss_at)) < MapGen.BOSS_HALF + 100.0 and absf(at.y) < 500.0:
		return true
	return layout.arenas.any(func(a: Dictionary) -> bool: return absf(at.x - float(a.x)) < float(a.half) + 40.0 and absf(at.y - float(a.y)) < 200.0) \
		or layout.places.any(func(p: Dictionary) -> bool: return p.kind in ["gate", "portal", "beacon", "giant_tree", "fire_tower", "rift_fall"] and absf(at.y - float(p.y)) < 300.0 and at.x > p.x0 - 140.0 and at.x < p.x1 + 140.0)


# ---------------------------------------------------------------------------
# Waking them
# ---------------------------------------------------------------------------

## Who of group i sees a player?
func _look(i: int, who: Array) -> void:
	# Where the way needs all of them nobody stays unnoticed in a corner.
	var all: bool = _arena(i).get("must", false) and met.has(i) and who.any(func(p: Node2D) -> bool: return director.reached(p, _arena(i)))
	for e: Enemy in _members[i].duplicate():
		if e.awake:
			continue
		var at := e.home
		var near := Vector2(INF, INF)
		for p: Node2D in who:
			var d := (p.global_position - at).abs()
			if d.x + d.y < near.x + near.y:
				near = d
		if ((near.x > FAR or near.y > 1300.0) and not all) or not _landed(at):
			e.doze(true)
			continue
		e.doze(false)
		if (near.x < SIGHT.x and near.y < SIGHT.y) or all:
			e.wake(true)


## The ship it stands on may still be on its way.
func _landed(at: Vector2) -> bool:
	var g := MapGen.built_at(at.x, at.y - 40.0)
	return g.is_empty() or not g.has("ship") or not g.has("gone")


## Whoever a player has run past comes after him.
func _run_past(who: Array) -> void:
	var there := -1
	for p: Node2D in who:
		there = maxi(there, MapGen.way_index(p.global_position))
	for i in _members.size():
		if _arena(i).get("must", false):
			continue
		for e: Enemy in _members[i]:
			if not e.awake and e.way >= 0 and there > e.way + 1 and not e.rooted_type() and _landed(e.home) \
					and who.all(func(p: Node2D) -> bool: return absf(p.global_position.x - e.home.x) > SIGHT.x):
				e.wake()
				_note(i)


func _on_woke(e: Enemy) -> void:
	if e.is_queued_for_deletion():   # taken off the map in this very frame
		return
	_note(e.grp)
	for o: Enemy in _members[e.grp]:
		if o != e and not o.awake and o.alarm <= 0.0 and o.home.distance_to(e.global_position) < CALL:
			o.alarm = randf_range(0.2, 0.7)


func _note(i: int) -> void:
	if not met.has(i):
		met[i] = true
		director.group_met.emit(i)


## Groups that come once the one before them is beaten.
func _tick_late(delta: float, who: Array) -> void:
	_late_t -= delta
	if _late_t > 0.0:
		return
	_late_t = LATE_EVERY
	for i in _members.size():
		var a := _arena(i)
		if not a.has("late") or MapGen.won.has(i) or not MapGen.won.has(int(a.late)):
			continue
		if not met.has(i):
			if who.any(func(p: Node2D) -> bool: return director.reached(p, a)):
				_late_t = 1.6
				_note(i)
			return
		for e: Enemy in _members[i]:
			if not e.awake:
				e.wake()
				e._spawn_t = 0.0
				return


# ---------------------------------------------------------------------------
# Awake
# ---------------------------------------------------------------------------

## The closest ones fight, the others hold back until it is their turn.
func _share_out(who: Array) -> void:
	var boss: bool = director.in_arena()
	var pen: Vector2 = director.arena_range() if boss else Vector2.ZERO
	var all := []
	for g: Array in _members:
		for e: Enemy in g:
			if not e.awake:
				continue
			var d := INF
			for p: Node2D in who:
				d = minf(d, p.global_position.distance_to(e.global_position))
			if e.rooted_type() and d > FAR:
				e.calm()
				continue
			var inside: bool = boss and e.global_position.x > pen.x and e.global_position.x < pen.y and absf(e.global_position.y) < 700.0
			e.pen = pen if inside else Vector2.ZERO
			e.camp = pen
			all.append([d - (0.0 if e.waiting else 160.0) - (2000.0 if inside else 0.0), e])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var limit := _limit / 2 if boss else _limit
	for k in all.size():
		all[k][1].waiting = k >= limit
		all[k][1].behind = k >= limit + IN_SIGHT


# ---------------------------------------------------------------------------
# Losing them
# ---------------------------------------------------------------------------

func lost(e: Enemy) -> void:
	var i := e.grp
	if i < 0 or i >= _members.size() or not _members[i].has(e):
		return
	_members[i].erase(e)
	_note(i)
	if _members[i].is_empty() and not MapGen.won.has(i):
		MapGen.won[i] = true
		MapGen.cleared = MapGen.won.size()
		director._rest = 1.6
		director.group_beaten.emit(i)


## The boss is down: whoever is left runs away (no kill, no XP).
func scatter() -> void:
	for g: Array in _members:
		for e: Enemy in g:
			if is_instance_valid(e):
				if e.awake and e.is_inside_tree():
					GameFeel.hit_spark(e.global_position + Vector2(0, -40), 0.0, Color(0.5, 0.4, 0.6), 1.4)
				e.queue_free()
		g.clear()


## Takes everybody off the map (we joined a host).
func clear() -> void:
	scatter()
	_members.clear()
	_filled = true
