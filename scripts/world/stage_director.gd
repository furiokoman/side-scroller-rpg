extends Node2D
## Runs the stage from StageData.layout: when the player walks past a wave
## point, the arena locks (walls + camera), enemies spawn from the sides,
## and the arena opens again once all of them are dead. After the last wave
## the boss arena starts with a warning.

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


func _ready() -> void:
	_layout = StageData.layout(GameState.stage)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(player):
		return
	_update_camera_clamp()
	if Net.is_guest() or StageData.prologue:
		return   # co-op: the host runs waves and bosses, we mirror them
	var waves: Array = _layout.waves
	# Co-op: whoever is further ahead triggers the next wave.
	var lead_x: float = player.global_position.x
	for r in get_tree().get_nodes_in_group("remote_player"):
		lead_x = maxf(lead_x, r.global_position.x)

	# Trigger the next wave / boss when the player reaches its position.
	if not _in_arena:
		if _next_wave < waves.size():
			var w: Dictionary = waves[_next_wave]
			if lead_x >= w.at:
				_start_wave(_next_wave)
		elif not _boss_started and lead_x >= _layout.boss_at:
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
		_unlock_arena()
		wave_cleared.emit(_next_wave - 1)


func _start_wave(index: int) -> void:
	var w: Dictionary = _layout.waves[index]
	_next_wave = index + 1
	_lock_arena(w.at)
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
	_lock_arena(_layout.boss_at)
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
		var cx := r.get_center().x
		if absf(cx - _arena_center) > _arena_half - 70.0 or String(kinds[i]) != "plat":
			continue
		var up := MapGen.floor_at(cx) - r.position.y
		if perch and up > 100.0 and up < 430.0:
			spots.append(Vector2(cx, r.position.y - 4.0))
		elif not perch and up > 100.0 and up < 170.0 and r.size.x > 150.0 and absf(cx - px) > 240.0:
			spots.append(Vector2(cx, MapGen.floor_at(cx) - 4.0))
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

func _lock_arena(center: float, half := -1.0) -> void:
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
	_arena_y = MapGen.floor_at(center)
	if Net.is_host() and Net.coop:
		Net.coop.host_event({"t": "arena", "c": [_arena_center, _arena_half]})
	# One-way walls: they only block from the inside. In co-op, players who
	# were still outside when the wave started can walk in, but nobody can
	# walk out again.
	for x in [center - _arena_half, center + _arena_half]:
		var wall := StaticBody2D.new()
		wall.collision_layer = ARENA_WALL_LAYER
		wall.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(3000, 40)
		shape.shape = rect
		shape.one_way_collision = true
		shape.one_way_collision_margin = 24.0
		# Solid side (local up) faces the arena center.
		shape.rotation = PI * 0.5 if x < center else -PI * 0.5
		wall.position = Vector2(x + (20.0 if x > center else -20.0), _arena_y - 1500)
		wall.add_child(shape)
		add_child(wall)
		_walls.append(wall)
	_update_camera_clamp()
	queue_redraw()


## The camera stays inside the arena only while our own player is in it, so
## a co-op partner who is still outside can see where they are going.
func _update_camera_clamp() -> void:
	if not camera:
		return
	var inside := _in_arena and is_instance_valid(player) \
		and absf(player.global_position.x - _arena_center) <= _arena_half + 10.0
	camera.clamp_x = Vector2(_arena_center - _arena_half, _arena_center + _arena_half) if inside else Vector2(-INF, INF)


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

## [center, half] of the locked arena, [] when free.
func net_arena() -> Array:
	return [_arena_center, _arena_half] if _in_arena else []


## Guest: walls as the host has them.
func net_set_arena(a: Array) -> void:
	if a.size() >= 2:
		_lock_arena(float(a[0]), float(a[1]))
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
	if _in_arena and _arena_half > MapGen.ARENA_HALF:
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
	if not _in_arena:
		return
	if _arena_half > MapGen.ARENA_HALF:
		_draw_arrows()
	# Glowing barrier lines at the arena edges.
	for x in [_arena_center - _arena_half, _arena_center + _arena_half]:
		draw_rect(Rect2(x - 3, _arena_y - 900, 6, 900), Color(1.0, 0.75, 0.3, 0.3) if StageData.prologue else Color(0.6, 0.3, 1.0, 0.35))
		draw_rect(Rect2(x - 1, _arena_y - 900, 2, 900), Color(0.9, 0.8, 1.0, 0.6))
