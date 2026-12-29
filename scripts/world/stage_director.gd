extends Node2D
## Runs the stage from StageData.layout: when a player comes into an arena,
## it locks (walls + camera), enemies spawn from the sides, and it opens again
## once all of them are dead. After the last wave the boss arena starts with a
## warning. Arenas come one after the other, but a stretch of the map may leave
## the order to the player (`free`).

signal wave_started(index: int, total: int)
signal wave_cleared(index: int)
signal boss_warning
signal boss_spawned(boss: Enemy)
signal enemy_killed(enemy: Enemy)

const EnemyScript := preload("res://scripts/enemies/enemy.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const ARENA_WALL_LAYER := 1 << 3
const SPAWN_INTERVAL := 0.45
const BOSS_WARNING_TIME := 2.2

var player: Node2D
var camera  # shake_camera.gd (untyped: custom clamp_x property)

var _next_wave := 0
var _alive: Array[Enemy] = []
var _spawn_queue: Array = []          # [type_key, side]
var _spawn_timer := 0.0
var _arena_center := 0.0
var _arena_half := 0.0
var _walls: Array[Node] = []
var _in_arena := false
var _boss_started := false
## Ground height of the locked arena.
var _arena_y := 0.0
var _boss_warning_t := -1.0
var _layout: Dictionary
## Arenas (index) that have been fought in.
var _done := {}
var _arena_i := -1
## A breather before another wave in the same arena.
var _rest := 0.0
## How long our own player has been missing in the locked arena.
var _late := 0.0
var _guide_t := 0.0
var _guide_to := Vector2.INF


func _ready() -> void:
	_layout = StageData.layout(GameState.stage)
	MapGen.cleared = 0
	SealData.begin()
	z_index = 5


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(player):
		return
	_update_camera_clamp()
	MapGen.eye_y = (_arena_y if _in_arena else player.global_position.y) - 40.0
	if VersusData.on():
		return
	_guide(delta)
	_fetch_player(delta)
	if Net.is_guest() or StageData.prologue:
		return   # co-op: the host runs waves and bosses, we mirror them
	var waves: Array = _layout.waves
	# Co-op: whoever gets there first triggers the next wave.
	_rest = maxf(0.0, _rest - delta)
	if not _in_arena and _rest <= 0.0:
		var here: Array = [player] + get_tree().get_nodes_in_group("remote_player")
		if _next_wave < waves.size():
			for i: int in open_arenas():
				var a: Dictionary = _layout.arenas[i]
				if here.any(func(p: Node2D) -> bool: return _reached(p, a)):
					_start_wave(_next_wave, i)
					break
		elif not _boss_started and here.any(func(p: Node2D) -> bool: return _reached(p, {"x": _layout.boss_at, "y": 0.0, "half": 500.0})):
			_start_boss()

	# Staggered spawning
	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = SPAWN_INTERVAL
			var entry: Array = _spawn_queue.pop_front()
			_spawn(entry[0], entry[1])

	# Boss warning countdown
	if _boss_warning_t >= 0.0:
		_boss_warning_t -= delta
		if _boss_warning_t < 0.0:
			_spawn_boss()

	# Wave cleared?
	if _in_arena and not _boss_started and _spawn_queue.is_empty() and _alive.is_empty():
		MapGen.cleared = _next_wave
		_unlock_arena()
		_rest = 1.6
		wave_cleared.emit(_next_wave - 1)


## Numbers of the arenas whose turn it is.
func open_arenas() -> Array:
	for f: Array in _layout.get("free", []):
		if _next_wave >= f[0] and _next_wave < f[1]:
			return range(f[0], f[1]).filter(func(i: int) -> bool: return not _done.has(i))
	return [_next_wave] if _next_wave < _layout.arenas.size() else []


## Is this player inside that arena, on its floor or above it?
func _reached(p: Node2D, a: Dictionary) -> bool:
	var at := p.global_position
	var near := minf(float(a.half) * 0.55, 330.0)
	if absf(at.x - float(a.x)) > near or at.y > float(a.y) + 140.0:
		return false
	return not _layout.has("layered") or absf(at.y - float(a.y)) < 140.0 or absf(MapGen.floor_at(at.x, at.y - 40.0) - float(a.y)) < 140.0


func _start_wave(index: int, arena_i: int) -> void:
	var w: Dictionary = _layout.waves[index]
	_next_wave = index + 1
	_done[arena_i] = true
	_arena_i = arena_i
	var place: Dictionary = _layout.arenas[arena_i]
	_lock_arena(float(place.x), float(place.y))
	var side: String = w.side
	var i := 0
	for key: String in w.enemies:
		var s := side
		if side == "both":
			s = "right" if i % 2 == 0 else "left"
		_spawn_queue.append([key, s])
		i += 1
	_spawn_timer = 0.3
	wave_started.emit(index + 1, _layout.waves.size())


func _start_boss() -> void:
	_boss_started = true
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


func _spawn(key: String, side: String) -> void:
	# "key!" in a wave list = always an elite (story casts, StoryData.CASTS).
	var forced := key.ends_with("!")
	key = key.trim_suffix("!")
	var e: Enemy = EnemyScript.new()
	e.setup(key, GameState.enemy_mult())
	e.theme_tint = EnemyData.enemy_tint(GameState.stage)
	if forced or randf() < EnemyData.elite_chance(GameState.power_stage()) + StageData.mod("elite_add", 0.0) + _elite_extra():
		e.make_elite(EnemyData.elite_affixes(GameState.stage).pick_random())
	var dir := 1.0 if side == "right" else -1.0
	# Spawn INSIDE the arena near its edge, dropping in from above, so no
	# enemy is ever outside the walls (the player can't leave either).
	var inset: float = float(e.data.size.x) * 0.5 + 20.0
	e.position = Vector2(_arena_center + dir * (_arena_half - inset), _arena_y - 260.0)
	e.facing = -dir
	# The map joins in: shooters take their post on roofs and masts,
	# fighters come out of the doors below them.
	var spot := _scenery_spot(String(e.data.get("ai", "melee")))
	if is_finite(spot.x):
		e.position = spot
		e.facing = signf(player.global_position.x - spot.x) if player else -dir
		if e.facing == 0.0:
			e.facing = 1.0
		e.stunned = 0.35
		GameFeel.hit_spark(spot + Vector2(0, -40), e.facing, Color(0.1, 0.08, 0.12), 1.6)
	elif String(e.data.get("ai", "")) in ["turret", "grabber"]:
		# Types that stay where they land are set down all over the arena,
		# not in a row at its edge (and not on top of the player).
		var px: float = player.global_position.x if player else _arena_center
		for attempt in 6:
			e.position.x = _arena_center + randf_range(-1.0, 1.0) * (_arena_half - inset)
			if absf(e.position.x - px) > 260.0:
				break
	e.arena = Vector2(_arena_center - _arena_half, _arena_center + _arena_half)
	e.died.connect(_on_enemy_died)
	add_child(e)
	_alive.append(e)
	# Swarm types (wisps) come as a small group.
	for k in int(e.data.get("swarm", 1)) - 1:
		var m: Enemy = EnemyScript.new()
		m.setup(key, GameState.enemy_mult())
		m.theme_tint = e.theme_tint
		m.position = e.position + Vector2(-dir * 40.0 * (k + 1), -30.0 * (k + 1))
		m.facing = e.facing
		m.arena = e.arena
		m.died.connect(_on_enemy_died)
		add_child(m)
		_alive.append(m)


## Difficulty: more or fewer elites, but never any in stage 1.
func _elite_extra() -> float:
	return DifficultyData.val("elite_add") if GameState.power_stage() > 1 else 0.0


## Where the scenery of the locked arena lets an enemy of this kind appear:
## a perch for shooters, a door for fighters. Vector2(INF, INF) = none,
## the enemy drops in at the edge as before.
func _scenery_spot(ai: String) -> Vector2:
	var none := Vector2(INF, INF)
	var perch := ai in ["ranged", "bomber", "shaman", "turret"]
	if not perch and not ai in ["melee", "assassin", "charger", "leaper", "spinner", "glitch", "thief"]:
		return none
	if randf() > (0.65 if perch else 0.5):
		return none
	var plats: Array = _layout.get("platforms", [])
	var kinds: Array = _layout.get("kinds", [])
	var px: float = player.global_position.x if player else _arena_center
	var spots: Array[Vector2] = []
	for i in plats.size():
		var r: Rect2 = plats[i]
		if MapGen.hidden.has(_layout.get("groups", {}).get(i, -1)):
			continue
		var cx := r.get_center().x
		if absf(cx - _arena_center) > _arena_half - 70.0 or String(kinds[i]) != "plat" or absf(_arena_y - 230.0 - r.position.y) > 230.0:
			continue
		var up := _arena_y - r.position.y
		if perch and up > 100.0 and up < 430.0:
			spots.append(Vector2(cx, r.position.y - 4.0))
		elif not perch and up > 100.0 and up < 170.0 and r.size.x > 150.0 and absf(cx - px) > 240.0:
			spots.append(Vector2(cx, _arena_y - 4.0))
	return spots.pick_random() if not spots.is_empty() else none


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


## Boss helpers (summons, shadow clones) spawn at x, dropping in.
func spawn_minion(key: String, x: float, hp_mult := 1.0) -> Enemy:
	var e: Enemy = EnemyScript.new()
	e.setup(key, GameState.enemy_mult() * hp_mult)
	e.theme_tint = EnemyData.enemy_tint(GameState.stage)
	var margin: float = float(e.data.size.x) * 0.5 + 10.0
	e.position = Vector2(clampf(x, _arena_center - _arena_half + margin, _arena_center + _arena_half - margin), _arena_y - 300.0)
	e.arena = Vector2(_arena_center - _arena_half, _arena_center + _arena_half)
	e.died.connect(_on_enemy_died)
	add_child(e)
	_alive.append(e)
	return e


func _on_enemy_died(e: Enemy) -> void:
	_alive.erase(e)
	enemy_killed.emit(e)
	# Boss down: its summons vanish with it (the host's kills reach the guest).
	if e.type_key == "boss" and not e.net_puppet:
		for other in _alive.duplicate():
			if is_instance_valid(other) and other.ai != other.AI.DEAD:
				other.take_hit(int(other.hp) + 1, Vector2(0, -200), false)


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
	# The whole arena fits on screen, so you always see every enemy.
	# ... and it stays on the flat ground the map built for it.
	# Only the wide fields of the map are larger, there the camera follows and
	# arrows point at whoever is out of sight (_draw_arrows).
	var flat := MapGen.BOSS_HALF if _boss_started else MapGen.arena_half(center)
	_arena_half = (flat if flat > MapGen.ARENA_HALF and not _boss_started else minf(view_half - 30.0, flat)) if half <= 0.0 else half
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

## Where it goes on: the next arena, the boss.
func goal() -> Vector2:
	var next := open_arenas()
	if next.is_empty():
		return Vector2(float(_layout.boss_at), 0.0)
	var best := Vector2.INF
	for i: int in next:
		var a := Vector2(float(_layout.arenas[i].x), float(_layout.arenas[i].y))
		if not best.is_finite() or a.distance_squared_to(player.global_position) < best.distance_squared_to(player.global_position):
			best = a
	return best


## "Weiter nach rechts →" and so on, for the banner after a wave.
func way_text() -> String:
	if not _layout.has("layered"):
		return "Weiter nach rechts →"
	var from := player.global_position
	var to := goal()
	if from.distance_to(to) < 420.0 and not open_arenas().is_empty():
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
	if not _layout.has("layered") or StageData.prologue:
		return
	if _in_arena or not player.is_alive():
		_guide_t = 0.0
		return
	_guide_t += delta
	if _guide_t > 3.0:
		_guide_to = MapGen.next_step(player.global_position, goal())
		queue_redraw()


func _draw_guide() -> void:
	if _in_arena or _guide_t < 3.0 or not _guide_to.is_finite():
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


## Is a wave or boss going on right now?
func in_arena() -> bool:
	return _in_arena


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


func arena_index() -> int:
	return _arena_i


## [waves cleared, waves begun, arenas fought in] for a guest who joins now.
func net_run() -> Array:
	return [MapGen.cleared, _next_wave, _done.keys()]


func net_set_run(a: Array) -> void:
	if a.size() < 3:
		return
	MapGen.cleared = int(a[0])
	_next_wave = int(a[1])
	for i in a[2]:
		_done[int(i)] = true


## Guest: wave number `n` has begun in this arena.
func net_wave(n: int, arena_i: int) -> void:
	_next_wave = n
	if arena_i >= 0:
		_done[arena_i] = true


## Guest: walls as the host has them.
func net_set_arena(a: Array) -> void:
	if a.size() >= 3:
		_lock_arena(float(a[0]), float(a[2]), float(a[1]))
	elif _in_arena:
		_unlock_arena()


## Guest: a mirrored enemy (coop.gd creates it from the host's snapshot).
func add_puppet(e: Enemy) -> void:
	if _in_arena:
		e.arena = Vector2(_arena_center - _arena_half, _arena_center + _arena_half)
	e.died.connect(_on_enemy_died)
	add_child(e)


## Wide arenas: small arrows at the edge of the picture point at the enemies
## beyond it.
func _process(_delta: float) -> void:
	if _in_arena and (_arena_half > MapGen.ARENA_HALF or _layout.has("layered")):
		queue_redraw()


func _draw_arrows() -> void:
	if camera == null:
		return
	var half: float = get_viewport_rect().size.x / camera.zoom.x * 0.5 - 26.0
	var mid: Vector2 = camera.get_screen_center_position()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		var c: Vector2 = e.hurtbox_rect().get_center()
		if absf(c.x - mid.x) > half + 40.0:
			var s := signf(c.x - mid.x)
			var at := Vector2(mid.x + s * half, c.y)
			draw_colored_polygon(PackedVector2Array([at + Vector2(s * 16, 0), at + Vector2(-s * 8, -13), at + Vector2(-s * 8, 13)]), Color(1.0, 0.45, 0.35, 0.9))


func _draw() -> void:
	_draw_guide()
	if not _in_arena:
		return
	if _arena_half > MapGen.ARENA_HALF:
		_draw_arrows()
	# Glowing barrier lines at the arena edges, up to the next floor.
	var tall := 900.0
	if _layout.has("layered"):
		tall = 440.0
	for x in [_arena_center - _arena_half, _arena_center + _arena_half]:
		draw_rect(Rect2(x - 3, _arena_y - tall, 6, tall), Color(1.0, 0.75, 0.3, 0.3) if StageData.prologue else Color(0.6, 0.3, 1.0, 0.35))
		draw_rect(Rect2(x - 1, _arena_y - tall, 2, tall), Color(0.9, 0.8, 1.0, 0.6))
