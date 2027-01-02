extends Node2D
## Runs the stage from StageData.layout: the groups of enemies that stand on the
## map from the start (enemy_groups.gd), and the boss at its end. Only his arena
## locks (walls + camera), as soon as a player walks in. Groups the map needs
## beaten for something of its own (`must`) come before him, all others one may
## leave behind; they follow.

## A group notices the players / is beaten (its number).
signal group_met(index: int)
signal group_beaten(index: int)
signal boss_warning
signal boss_spawned(boss: Enemy)
signal enemy_killed(enemy: Enemy)

const FotoLook := preload("res://foto/enemy_look.gd")
const EnemyScript := preload("res://scripts/enemies/enemy.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const Groups := preload("res://scripts/world/enemy_groups.gd")
const ARENA_WALL_LAYER := 1 << 3
const BOSS_WARNING_TIME := 2.2

var player: Node2D
var camera  # shake_camera.gd (untyped: custom clamp_x property)
var groups: Groups

## The boss and his helpers.
var _alive: Array[Enemy] = []
var _arena_center := 0.0
var _arena_half := 0.0
var _walls: Array[Node] = []
var _in_arena := false
var _boss_started := false
## Ground height of the locked arena.
var _arena_y := 0.0
var _boss_warning_t := -1.0
var _layout: Dictionary
## A breather between the last group and a boss who waits in the same hall.
var _rest := 0.0
## How long our own player has been missing in the locked arena.
var _late := 0.0
var _guide_t := 0.0
var _guide_to := Vector2.INF
## Height of the floor our player stood on last.
var _stand := 0.0
var _fight := false
var _fight_t := 0.0


func _ready() -> void:
	_layout = StageData.layout(GameState.stage)
	MapGen.cleared = 0
	MapGen.won = {}
	SealData.begin()
	z_index = 5
	groups = Groups.new()
	groups.director = self
	groups.layout = _layout
	add_child(groups)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(player):
		return
	_update_camera_clamp()
	_look_from()
	if VersusData.on():
		return
	_watch_fight(delta)
	_guide(delta)
	_fetch_player(delta)
	if Net.is_guest() or StageData.peaceful():
		return   # co-op: the host runs enemies and bosses, we mirror them
	groups.tick(delta)
	_rest = maxf(0.0, _rest - delta)
	if not _boss_started and _rest <= 0.0 and must_left().is_empty():
		# Co-op: whoever gets there first wakes him.
		var here: Array = [player] + get_tree().get_nodes_in_group("remote_player")
		if here.any(func(p: Node2D) -> bool: return p.is_alive() and reached(p, {"x": _layout.boss_at, "y": 0.0, "half": 500.0})):
			_start_boss()

	# Boss warning countdown
	if _boss_warning_t >= 0.0:
		_boss_warning_t -= delta
		if _boss_warning_t < 0.0:
			_spawn_boss()


## Height "where is the floor?" is asked from: a jump doesn't change it.
func _look_from() -> void:
	var y := player.global_position.y
	if _in_arena:
		y = _arena_y
	elif player.is_on_floor() or y > _stand or y < _stand - 400.0:
		_stand = y
	else:
		y = _stand
	MapGen.eye_y = y - 40.0


## Groups the way on still needs beaten.
func must_left() -> Array:
	return range(_layout.arenas.size()).filter(func(i: int) -> bool: return _layout.arenas[i].get("must", false) and not MapGen.won.has(i))


## ... and those whose turn it is.
func open_groups() -> Array:
	var left := must_left()
	if left.is_empty():
		return []
	for f: Array in _layout.get("free", []):
		if left[0] >= f[0] and left[0] < f[1]:
			return left.filter(func(i: int) -> bool: return i < f[1])
	return [left[0]]


## Is this player inside that arena, on its floor or above it?
func reached(p: Node2D, a: Dictionary) -> bool:
	var at := p.global_position
	var near := minf(float(a.half) * 0.55, 330.0)
	if absf(at.x - float(a.x)) > near or at.y > float(a.y) + 140.0:
		return false
	return not _layout.has("layered") or absf(at.y - float(a.y)) < 140.0 or absf(MapGen.floor_at(at.x, at.y - 40.0) - float(a.y)) < 140.0


func _start_boss() -> void:
	_boss_started = true
	var def := StageData.boss_def(GameState.stage)
	for bar: Dictionary in def.get("bars", []):
		FotoBank.want(FotoLook.boss_fig(String(bar.get("body", def.body)), def.get("id", ""), bar.get("form", "")))
	_lock_arena(float(_layout.boss_at), 0.0)
	_boss_warning_t = BOSS_WARNING_TIME
	boss_warning.emit()


func _spawn_boss() -> void:
	var boss: Enemy = BossScript.new()
	boss.setup("boss", GameState.enemy_mult())
	boss.def = StageData.boss_def(GameState.stage)
	boss.display_name = boss.def.name
	boss.title = boss.def.title
	boss.position = Vector2(_arena_center + _arena_half * 0.6, -500)
	boss.arena = Vector2(_arena_center - _arena_half, _arena_center + _arena_half)
	boss.died.connect(_on_enemy_died)
	add_child(boss)
	_alive.append(boss)
	boss_spawned.emit(boss)


## An enemy of the stage, not on the map yet. "key!" in a list = always an elite
## (story casts, StoryData.CASTS).
func make(key: String) -> Enemy:
	var forced := key.ends_with("!")
	key = key.trim_suffix("!")
	var e: Enemy = EnemyScript.new()
	e.setup(key, GameState.enemy_mult())
	FotoBank.want(key)
	e.theme_tint = EnemyData.enemy_tint(GameState.stage)
	if forced or randf() < EnemyData.elite_chance(GameState.power_stage()) + StageData.mod("elite_add", 0.0) + _elite_extra():
		e.make_elite(EnemyData.elite_affixes(GameState.stage).pick_random())
	e.died.connect(_on_enemy_died)
	return e


## Difficulty: more or fewer elites, but never any in stage 1.
func _elite_extra() -> float:
	return DifficultyData.val("elite_add") if GameState.power_stage() > 1 else 0.0


## A boss's double: same look and moves, little HP (boss_core.gd "split").
func spawn_decoy(src: Enemy, x: float) -> Enemy:
	var e: Enemy = BossScript.new()
	e.setup("decoy", GameState.enemy_mult())
	e.def = src.def
	e.decoy = true
	e.bar_i = src.bar_i
	e.display_name = src.display_name
	e.position = Vector2(x, src.position.y)
	e.arena = src.arena
	e.died.connect(_on_enemy_died)
	add_child(e)
	_alive.append(e)
	return e


## Boss helpers (summons, shadow clones) spawn at x, dropping in. `from`: what
## crawls out of an enemy when it dies.
func spawn_minion(key: String, x: float, hp_mult := 1.0, from: Enemy = null) -> Enemy:
	var e: Enemy = EnemyScript.new()
	e.setup(key, GameState.enemy_mult() * hp_mult)
	e.theme_tint = EnemyData.enemy_tint(GameState.stage)
	e.died.connect(_on_enemy_died)
	if from and from.grp >= 0:
		e.position = Vector2(x, from.position.y - 20.0)
		e.arena = from.arena
		groups.join(e, from.grp)
		return e
	if not _in_arena:   # right here, on the open map
		e.position = Vector2(x, MapGen.eye_y - 160.0)
		var here := MapGen.stretch(Vector2(x, MapGen.eye_y + 40.0))
		e.arena = Vector2(here.lo, here.hi)
		add_child(e)
		_alive.append(e)
		return e
	var margin: float = float(e.data.size.x) * 0.5 + 10.0
	e.position = Vector2(clampf(x, _arena_center - _arena_half + margin, _arena_center + _arena_half - margin), _arena_y - 300.0)
	e.arena = Vector2(_arena_center - _arena_half, _arena_center + _arena_half)
	add_child(e)
	_alive.append(e)
	return e


func _on_enemy_died(e: Enemy) -> void:
	_alive.erase(e)
	enemy_killed.emit(e)
	groups.lost(e)
	# Boss down: its summons vanish with it (the host's kills reach the guest).
	if e.type_key == "boss" and not e.net_puppet:
		for other in _alive.duplicate():
			if is_instance_valid(other) and other.ai != other.AI.DEAD:
				other.take_hit(int(other.hp) + 1, Vector2(0, -200), false)
		groups.scatter()


# ---------------------------------------------------------------------------
# Arena lock
# ---------------------------------------------------------------------------

func _lock_arena(center: float, floor_y: float, half := -1.0) -> void:
	_unlock_walls()
	_in_arena = true
	_arena_center = center
	var view_half := 640.0
	if camera:
		view_half = get_viewport_rect().size.x / camera.zoom.x * 0.5
	# The whole arena fits on screen, so you always see the boss.
	_arena_half = minf(view_half - 30.0, MapGen.BOSS_HALF if _boss_started else MapGen.ARENA_HALF) if half <= 0.0 else half
	_arena_y = floor_y
	_late = 0.0
	if Net.is_host() and Net.coop:
		Net.coop.host_event({"t": "arena", "c": net_arena()})
	# One-way walls: they only block from the inside. In co-op, players who
	# were still outside when the wave started can walk in, but nobody can
	# walk out again.
	var tall := _headroom() if _layout.has("layered") else 3000.0
	for x in [center - _arena_half, center + _arena_half]:
		var wall := StaticBody2D.new()
		wall.collision_layer = ARENA_WALL_LAYER
		wall.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(tall, 40)
		shape.shape = rect
		shape.one_way_collision = true
		shape.one_way_collision_margin = 24.0
		# Solid side (local up) faces the arena center.
		shape.rotation = PI * 0.5 if x < center else -PI * 0.5
		wall.position = Vector2(x + (20.0 if x > center else -20.0), _arena_y + 40.0 - tall * 0.5)
		wall.add_child(shape)
		add_child(wall)
		_walls.append(wall)
	_update_camera_clamp()
	queue_redraw()


## How high the walls of the locked arena go: to the floor above it.
func _headroom() -> float:
	var h := 3000.0
	for g: Dictionary in _layout.ground:
		if g.y < _arena_y - 250.0 and g.x1 > _arena_center - _arena_half and g.x0 < _arena_center + _arena_half and not g.has("gone"):
			h = minf(h, _arena_y - float(g.y))
	return h


## The camera stays inside the arena only while our own player is in it, so
## a co-op partner who is still outside can see where they are going.
func _update_camera_clamp() -> void:
	if not camera:
		return
	var inside := _in_arena and is_instance_valid(player) \
		and absf(player.global_position.x - _arena_center) <= _arena_half + 10.0 \
		and (not _layout.has("layered") or absf(player.global_position.y - _arena_y + 300.0) < 900.0)
	camera.clamp_x = Vector2(_arena_center - _arena_half, _arena_center + _arena_half) if inside else Vector2(-INF, INF)


func _missing() -> bool:
	var p := player.global_position
	return absf(p.x - _arena_center) > _arena_half + 30.0 or p.y > _arena_y + 200.0 or p.y < _arena_y - 1500.0 \
		or (absf(p.y - _arena_y) > 200.0 and absf(MapGen.floor_at(p.x, p.y - 40.0) - _arena_y) > 200.0)


## Maps with doors and floors: whoever isn't there when the fight starts can't
## always walk in, so they are brought.
func _fetch_player(delta: float) -> void:
	if not _in_arena or not _layout.has("layered") or not player.is_alive() or not _missing():
		_late = 0.0
		return
	_late += delta
	if _late < (2.5 if Net.is_coop() else 5.0):
		return
	_late = 0.0
	GameFeel.hit_spark(player.global_position + Vector2(0, -40), 0.0, Color(0.7, 0.5, 1.0), 2.0)
	player.global_position = Vector2(_arena_center, _arena_y - 6.0)
	player.velocity = Vector2.ZERO
	GameFeel.hit_spark(player.global_position + Vector2(0, -40), 0.0, Color(0.7, 0.5, 1.0), 2.0)
	camera.snap()


# ---------------------------------------------------------------------------
# The way on
# ---------------------------------------------------------------------------

## Where it goes on: the next group the way needs beaten, the boss.
func goal() -> Vector2:
	var next := open_groups()
	if next.is_empty():
		return Vector2(float(_layout.boss_at), 0.0)
	var best := Vector2.INF
	for i: int in next:
		var a := Vector2(float(_layout.arenas[i].x), float(_layout.arenas[i].y))
		if not best.is_finite() or a.distance_squared_to(player.global_position) < best.distance_squared_to(player.global_position):
			best = a
	return best


## "Weiter nach rechts →" and so on, for the banner after a group.
func way_text() -> String:
	if not _layout.has("layered"):
		return "Weiter nach rechts →"
	var from := player.global_position
	var to := goal()
	if from.distance_to(to) < 420.0 and not open_groups().is_empty():
		return "Gleich geht es weiter"
	var j := MapGen.way_index(to)
	var i := MapGen.way_index(from, j)
	var way: Array = _layout.path
	var at := from
	var k := i
	while k != j and at.distance_to(from) < 700.0:
		var was: Vector2 = way[k]
		k += signi(j - i)
		if MapGen.leads_away(was, way[k]):
			return "Weiter durch das Tor"
		at = way[k]
	var d := at - from
	if absf(d.y) > absf(d.x) * 0.8:
		return "Weiter nach oben ↑" if d.y < 0.0 else "Weiter nach unten ↓"
	return "Weiter nach rechts →" if d.x > 0.0 else "← Weiter nach links"


## First line of what to do, on the chapter card.
func start_text() -> String:
	var way: Array = _layout.get("path", [])
	if not _layout.has("layered") or way.size() < 4:
		return "Lauf nach rechts →"
	var d: Vector2 = way[mini(6, way.size() - 1)] - Vector2(_layout.start)
	if absf(d.y) > absf(d.x) * 1.2:
		return "Klettere nach oben ↑" if d.y < 0.0 else "Spring nach unten ↓"
	return "Lauf nach rechts →" if d.x > 0.0 else "← Lauf nach links"


## Whoever hasn't moved on for a while sees a small light that flies ahead.
func _guide(delta: float) -> void:
	if not _layout.has("layered") or StageData.peaceful():
		return
	if fighting() or not player.is_alive():
		_guide_t = 0.0
		return
	_guide_t += delta
	if _guide_t > 3.0:
		_guide_to = MapGen.next_step(player.global_position, goal())
		queue_redraw()


func _draw_guide() -> void:
	if _guide_t < 3.0 or not _guide_to.is_finite():
		return
	var from := player.global_position + Vector2(0, -60)
	var d := _guide_to + Vector2(0, -60) - from
	if d.length() < 60.0:
		return
	d = d.normalized()
	var side := d.orthogonal()
	for i in 3:
		var k := fmod(_guide_t * 0.7 + i / 3.0, 1.0)
		var at := from + d * (70.0 + 70.0 * k)
		var c := Color(1.0, 0.86, 0.5, sin(k * PI) * 0.75)
		draw_polyline(PackedVector2Array([at - d * 9.0 + side * 9.0, at, at - d * 9.0 - side * 9.0]), c, 3.5, true)


## Is the boss arena locked (or the one of the prologue)?
func in_arena() -> bool:
	return _in_arena


## Is an awake enemy close to our player, or the boss here?
func fighting() -> bool:
	return _in_arena or _fight


func _watch_fight(delta: float) -> void:
	_fight_t -= delta
	if _fight_t > 0.0:
		return
	_fight_t = 0.2
	var at := player.global_position
	_fight = get_tree().get_nodes_in_group("enemies").any(func(e: Node) -> bool:
		return e is Enemy and e.awake and e.ai != e.AI.DEAD and absf(e.global_position.x - at.x) < 760.0 and absf(e.global_position.y - at.y) < 420.0)


func _unlock_arena() -> void:
	_in_arena = false
	_unlock_walls()
	if Net.is_host() and Net.coop:
		Net.coop.host_event({"t": "arena", "c": []})
	if camera:
		camera.clamp_x = Vector2(-INF, INF)
	queue_redraw()


func _unlock_walls() -> void:
	for w in _walls:
		w.queue_free()
	_walls.clear()


# ---------------------------------------------------------------------------
# Online co-op
# ---------------------------------------------------------------------------

## [center, half, height] of the locked arena, [] when free.
func net_arena() -> Array:
	return [_arena_center, _arena_half, _arena_y] if _in_arena else []


## [groups beaten, groups met] for a guest who joins now.
func net_run() -> Array:
	return [MapGen.won.keys(), groups.met.keys()]


func net_set_run(a: Array) -> void:
	groups.clear()   # what stood here before we joined
	if a.size() < 2:
		return
	for i in a[0]:
		net_beaten(int(i))
	for i in a[1]:
		groups.met[int(i)] = true


## Guest: group `i` is beaten.
func net_beaten(i: int) -> void:
	MapGen.won[i] = true
	MapGen.cleared = MapGen.won.size()


## Guest: walls as the host has them.
func net_set_arena(a: Array) -> void:
	if a.size() >= 3:
		_lock_arena(float(a[0]), float(a[2]), float(a[1]))
	elif _in_arena:
		_unlock_arena()


## Guest: a mirrored enemy (coop.gd creates it from the host's snapshot).
func add_puppet(e: Enemy) -> void:
	if _in_arena:
		e.arena = arena_range()
	e.died.connect(_on_enemy_died)
	add_child(e)


## Left and right end of the locked arena.
func arena_range() -> Vector2:
	return Vector2(_arena_center - _arena_half, _arena_center + _arena_half)


var _drawn := false

func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 4 == 0:
		FotoBank.step()
	if fighting() or _drawn:
		_drawn = fighting()
		queue_redraw()


## Small arrows at the edge of the picture point at the enemies who are after
## the player and out of sight.

func _draw_arrows() -> void:
	if camera == null:
		return
	var half: float = get_viewport_rect().size.x / camera.zoom.x * 0.5 - 26.0
	var mid: Vector2 = camera.get_screen_center_position()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e is Enemy or e.ai == e.AI.DEAD or not e.awake or e.is_buried():
			continue
		var c: Vector2 = e.hurtbox_rect().get_center()
		if absf(c.x - mid.x) > half + 40.0 and absf(c.x - mid.x) < half + 700.0 and absf(c.y - mid.y) < 330.0:
			var s := signf(c.x - mid.x)
			var at := Vector2(mid.x + s * half, c.y)
			draw_colored_polygon(PackedVector2Array([at + Vector2(s * 16, 0), at + Vector2(-s * 8, -13), at + Vector2(-s * 8, 13)]), Color(1.0, 0.45, 0.35, 0.9))


func _draw() -> void:
	_draw_guide()
	if fighting():
		_draw_arrows()
	if not _in_arena:
		return
	# Glowing barrier lines at the arena edges, up to the next floor.
	var tall := 900.0
	if _layout.has("layered"):
		tall = 440.0
	for x in [_arena_center - _arena_half, _arena_center + _arena_half]:
		draw_rect(Rect2(x - 3, _arena_y - tall, 6, tall), Color(1.0, 0.75, 0.3, 0.3) if StageData.prologue else Color(0.6, 0.3, 1.0, 0.35))
		draw_rect(Rect2(x - 1, _arena_y - tall, 2, tall), Color(0.9, 0.8, 1.0, 0.6))
