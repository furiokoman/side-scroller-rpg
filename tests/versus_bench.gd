extends SceneTree
## Plays matches of the versus mode with bots only and prints how they went,
## to judge balance and to find bots that get stuck.
##
##   MODE=all MAP=square BOTS=4 LEVEL=1 SECONDS=120 \
##     godot --headless --fixed-fps 60 --script res://tests/versus_bench.gd
##
## MAP=each plays every map the mode allows. The own fighter is played by a bot
## as well (Match.autoplay), so BOTS=1 is a duel. REPEAT=5 plays more matches,
## SHORT=1 leaves out the damage by kind of hit.

var _vs: Node


func _initialize() -> void:
	_run.call_deferred()


func _env(key: String, other: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else other


func _run() -> void:
	_vs = root.get_node("Versus")
	root.get_node("Sfx").muted = true
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	var data: GDScript = load("res://data/versus_data.gd")
	var mode := _env("MODE", "all")
	var maps: Array = data.maps_for(mode) if _env("MAP", "square") == "each" else [_env("MAP", "square")]
	for i in int(_env("REPEAT", "1")):
		for map: String in maps:
			await _match(mode, map)
	quit()


func _match(mode: String, map: String) -> void:
	_vs.enter()
	_vs.room = {"mode": mode, "map": map, "powers": load("res://data/versus_data.gd").full_powers(), "bots": int(_env("BOTS", "4")), "bot_level": int(_env("LEVEL", "1"))}
	_vs.start()
	for i in 10:
		await physics_frame
	var m = _vs.match_node
	var seconds := float(_env("SECONDS", "120"))
	var results := {}
	var tags := {}
	var far := {}
	var last := {}
	var still := {}
	m.autoplay()
	var t := 0.0
	var began := Time.get_ticks_msec()
	while t < seconds and is_instance_valid(m) and m.phase != "end":
		await physics_frame
		if not is_instance_valid(m):
			break
		t += 1.0 / 60.0
		for id: int in m.figures:
			var p = m.figures[id]
			if not is_instance_valid(p):
				continue
			var at: Vector2 = p.global_position
			if last.has(id) and at.distance_to(last[id]) < 4000.0:
				far[id] = far.get(id, 0.0) + at.distance_to(last[id])
			still[id] = still.get(id, 0.0) + 1.0 / 60.0 if last.has(id) and at.distance_to(last[id]) < 0.5 and p.is_alive() and m.phase == "fight" else 0.0
			if still[id] > 6.0:
				print("  still for 6 s: bot %d at %s, hp %d, state %d, flying %s" % [id, at, p.hp, p.state, p.flying])
				still[id] = 0.0
			if not is_finite(at.x) or at.y > 900.0 or at.x < -50.0 or at.x > MapGen.current.length + 50.0:
				print("  LOST: bot %d at %s" % [id, at])
			last[id] = at
	if is_instance_valid(m):
		var falls := 0
		for f: Dictionary in m.fighters.values():
			falls += f.falls
		print("%s %s: %.0f s, phase %s, round %d, winner %s, %d falls = one per %.1f s and fighter, points %s, way per bot %s, %.1f ms per frame" % [mode, map, t, m.phase, m.round_no, m.winner, falls,
			t * m.fighters.size() / maxf(1.0, falls), m.team_points, far.values().map(func(v: float) -> int: return int(v / t)), (Time.get_ticks_msec() - began) / (t * 60.0)])
		for f: Dictionary in m.fighters.values():
			print("    fighter %d: %d wins, %d falls, %s %s %s" % [f.id, f.wins, f.falls, f.setup.style, f.setup.evo, f.setup.fusion])
		if _env("SHORT", "") != "":
			_vs.end()
			for i in 10:
				await process_frame
			return
		for tag: String in m.taken:
			print("    %s: %.2f lives, %s" % [tag, m.taken[tag][0], m.taken[tag][1]])
	_vs.end()
	for i in 10:
		await process_frame
