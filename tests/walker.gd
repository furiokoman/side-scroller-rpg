extends SceneTree
## Walks through a stage the way a player does, only with running and jumping,
## and strikes down whatever attacks it. Proves that a map can be finished:
##
##   WALK=1,2,21 godot --headless --fixed-fps 60 --script res://tests/walker.gd
##
## MIX=5,9,2 lays the stage from these ideas instead (numbers of
## MapGen.IDEAS), SEED=7 with other dice, WAVES=3 with fewer waves.
##
## Prints "WALK <stage> ok <seconds>" once the boss fight begins, "STUCK" with
## the place where it got no further otherwise.

const LIMIT := 40.0     # seconds without getting further

var _vin: Object
var _started := false
var _map: GDScript


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_run()
	return false


func _run() -> void:
	_map = load("res://data/map_gen.gd")
	var bad := 0
	for s: String in OS.get_environment("WALK").split(","):
		if not await _walk(int(s)):
			bad += 1
	print("WALK done, %d stuck" % bad)
	quit(1 if bad > 0 else 0)


func _walk(stage: int) -> bool:
	var gs := root.get_node("GameState")
	gs.reset()
	gs.show_title = false
	gs.tutorial = ["off"]
	gs.stage = stage
	if OS.get_environment("MIX") != "":
		var ideas := Array(OS.get_environment("MIX").split(",")).map(func(v: String) -> int: return int(v))
		_map._cache[stage] = _map.compose(stage, ideas, maxi(1, int(OS.get_environment("SEED"))), maxi(ideas.size(), int(OS.get_environment("WAVES"))))
	root.get_node("Music").process_mode = Node.PROCESS_MODE_DISABLED
	change_scene_to_file("res://scenes/main.tscn")
	for i in 4:
		await physics_frame
	var main: Node = current_scene
	main.menu.visible = false
	main.menu.overlay_open = false
	main.tutorial.process_mode = Node.PROCESS_MODE_DISABLED
	main.player.process_mode = Node.PROCESS_MODE_INHERIT
	var p: Node = main.player
	_vin = load("res://scripts/player/clone_brain.gd").VirtualInput.new()
	p.inp = _vin
	var d: Node = main.director
	var t := 0.0
	var best := INF
	var since := 0.0
	var wave := 0
	var falls := 0
	var last := Vector2(p.global_position)
	while true:
		await physics_frame
		t += 1.0 / 60.0
		since += 1.0 / 60.0
		Engine.time_scale = 1.0   # hit stops run on the real clock, this doesn't
		p.stats.max_hp = 1000000.0   # it is on level 1 and may not fall
		p.hp = p.stats.max_hp
		p.energy = 0.0
		if d._boss_started:
			print("WALK %d ok %s %d s, %d falls" % [stage, _map.current.ideas, int(t), falls])
			return true
		if d._next_wave != wave or d.in_arena():
			wave = d._next_wave
			best = INF
			since = 0.0
		if d.in_arena():
			_vin.set_held({})
			if fmod(t, 0.5) < 1.0 / 60.0:
				for e: Node in d._alive.duplicate():
					if is_instance_valid(e) and e.ai != e.AI.DEAD:
						e.take_hit(int(e.hp) + 1, Vector2.ZERO, false)
			if d._spawn_queue.is_empty() and d._alive.is_empty():
				continue
			continue
		if last.distance_to(p.global_position) > 300.0:
			falls += 1
		last = p.global_position
		var goal: Vector2 = d.goal()
		var j: int = _map.way_index(goal)
		var left := goal.distance_to(p.global_position)
		if _i >= 0 and _i < _map.current.path.size():
			left = float(absi(j - _i)) * 1000.0 + (_map.current.path[_i] as Vector2).distance_to(p.global_position)
		if _i != _seen:
			_seen = _i
			best = INF
		if left < best - 20.0:
			best = left
			since = 0.0
		if OS.get_environment("TRACE") != "" and fmod(t, 0.2) < 1.0 / 60.0: print("  t %.1f " % t, Vector2i(p.global_position), " ", Vector2i(p.velocity), " ", _vin.held.keys(), " ", p.state)
		if since > LIMIT or t > 500.0:
			print("WALK %d STUCK %s before wave %d at %s, next %s, goal %s, state %d v %s held %s" % [stage, _map.current.ideas, wave + 1, Vector2i(p.global_position), Vector2i(_target(p, goal)), Vector2i(goal), p.state, p.velocity, _vin.held])
			for k in p.get_slide_collision_count():
				var c: Object = p.get_slide_collision(k).get_collider()
				print("  against ", c, " ", c.get_parent(), " ", p.get_slide_collision(k).get_normal(), " pm ", p.can_process(), " ts ", Engine.time_scale, " dt ", p.get_physics_process_delta_time(), " screen ", main.menu.screen, " tree ", main.tree.visible, " mode ", main.mode, " paused ", paused)
			return false
		_try_turning(p, since)
		for o in get_nodes_in_group("map_objects"):
			if (o.get("lit") == false or o.get("_press") != null and o.can_use()) and o.global_position.distance_to(p.global_position) < 110.0:
				o.struck(1.0, false)
		_steer(p, _target(p, goal))
	return false


## Glass and crystals between two worlds: strikes the nearest one when its
## next stone lies in the other world, or a gate stays shut.
func _try_turning(p: Node, since: float) -> void:
	_rest -= 1.0 / 60.0
	if _rest > 0.0:
		return
	var away := false
	if p.is_on_floor() and _i >= 0 and _i < _map.current.path.size():
		var to: Vector2 = _map.current.path[_i]
		for k: int in _map.current.groups:
			if _map.hidden.has(_map.current.groups[k]) and (_map.current.platforms[k] as Rect2).grow(8.0).has_point(to):
				away = true
	var best: Node = null
	for o in get_nodes_in_group("map_objects"):
		var fits: bool = o.get("_ring") != null and away or o.get("NOTCHES") != null and since > 1.5
		if fits and o.has_method("struck") and o.global_position.distance_to(p.global_position) < 700.0:
			if best == null or o.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
				best = o
	if best:
		_rest = 1.0
		best.struck(1.0, false)


var _rest := 0.0
var _i := -1      # number of the point on the way it heads for
var _last_at := Vector2.INF
var _stay := 0    # frames it has been heading there
var _was := -1
var _seen := -1

## The point to walk to: the next one only counts once it stood on this one.
func _target(p: Node, goal: Vector2) -> Vector2:
	var way: Array = _map.current.path
	var at: Vector2 = p.global_position
	var j: int = _map.way_index(goal)
	var lost: bool = _i < 0 or _i >= way.size() or at.distance_to(_last_at) > 250.0
	_last_at = at
	_stay = _stay + 1 if _i == _was else 0
	_was = _i
	if lost or p.is_on_floor():
		var near: int = _map.way_index(at, j)
		if lost or absi(near - j) < absi(_i - j) or _stay > 360 or signi(_i - j) * signi(near - j) < 0:
			_i = near
	if _i == j:
		return goal
	var next: Vector2 = way[_i + signi(j - _i)]
	if _map.leads_away(way[_i], next):
		return way[_i]
	if p.is_on_floor() and absf(at.x - way[_i].x) < 75.0 and absf(at.y - way[_i].y) < 70.0:
		_i += signi(j - _i)
		return goal if _i == j else way[_i]
	return way[_i]


var _hold := 0.0
var _wait := 0.0

func _steer(p: Node, to: Vector2) -> void:
	var at: Vector2 = p.global_position
	var dx := to.x - at.x
	var up := at.y - to.y
	var held := {}
	var dir := signf(dx) if absf(dx) > 14.0 else 0.0
	var space: PhysicsDirectSpaceState2D = p.get_world_2d().direct_space_state
	var ray := func(from: Vector2, d: Vector2) -> bool:
		var q := PhysicsRayQueryParameters2D.create(from, from + d, 1)
		return not space.intersect_ray(q).is_empty()
	if dir != 0.0:
		held["move_right" if dir > 0.0 else "move_left"] = true
	_hold -= 1.0 / 60.0
	_wait -= 1.0 / 60.0
	var floor_ahead: bool = ray.call(at + Vector2(dir * 46.0, -20.0), Vector2(0, 170.0 if up > -60.0 else 2000.0))
	if p.is_on_floor():
		var wall: bool = dir != 0.0 and ray.call(at + Vector2(0, -30.0), Vector2(dir * 60.0, 0))
		if (up > 40.0 and absf(dx) < 260.0) or not floor_ahead or wall:
			_hold = 0.32
		elif up < -50.0 and absf(dx) < 90.0:
			held["fly_down"] = true
	elif p.velocity.y > 60.0 and _hold < -0.05 and (up > -10.0) and p._air_jumps_left > 0:
		# Down again and still too low, or nothing below: the second jump.
		if up > 6.0 or not ray.call(at + Vector2(dir * 30.0, 0), Vector2(0, 260.0)):
			_hold = 0.3
	if _hold > 0.0:
		held["jump"] = true
	_vin.set_held(held)
