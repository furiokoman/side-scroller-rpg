extends SceneTree
## Benchmark: what one frame of a big fight costs the CPU (scripts, physics
## and building the draw commands; not the graphics card). A maxed-out
## player fights a steady crowd in stage 12 for 1500 frames.
##
##   godot --headless --fixed-fps 60 --script res://tests/bench.gd
##
## Environment variables:
##   BENCH_ACTS  buttons pressed in turn, e.g. "attack,skill_4" (skill_4 =
##               shadow clones). Default: combo, jump, dash, three skills.
##   BENCH_N     enemies kept alive (default 16)
##   BENCH_PACK  1 = instead the whole of this stage, every enemy awake and
##               after the player, "pile" = and next to him at once (BENCH_STAGE, default 18)
##   BENCH_HIDE  parts made invisible, to see what their drawing costs:
##               any of hud, enemy, player, clones, bg, stage
##
## Run it before and after a change and compare the "avg" numbers. The
## graphics card is not part of this, so it says nothing about fill rate.
var started := false
func _process(_d: float) -> bool:
	if not started:
		started = true
		_run()
	return false

func _run() -> void:
	var gs := root.get_node("GameState")
	root.get_node("Sfx").muted = true
	gs.reset(); gs.show_title = false; gs.level = 150
	var SD: GDScript = load("res://data/skill_data.gd")
	var MD: GDScript = load("res://data/mastery_data.gd")
	gs.skills = SD.SKILLS.keys()
	for id: String in load("res://data/weave_data.gd").STRANDS:
		gs.prof[id] = MD.prof_xp_total(100)
	var pack := OS.get_environment("BENCH_PACK") != ""
	var stage := int(OS.get_environment("BENCH_STAGE")) if OS.get_environment("BENCH_STAGE") != "" else (18 if pack else 12)
	gs.stage = stage
	seed(7)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	var main := current_scene
	var lay: Dictionary = load("res://data/stage_data.gd").layout(stage)
	main.player.global_position.x = float(lay.waves[lay.waves.size() / 2 if pack else 0].at) + 10.0
	for i in 20: await physics_frame
	var director: Node = main.director
	if pack:
		main.player._iframes = 999.0
		for g: Array in director.groups._members:
			for e: Node in g:
				e.wake()
				if OS.get_environment("BENCH_PACK") == "pile":
					e.global_position = main.player.global_position + Vector2(randf_range(-700.0, 700.0), -4.0)
	else:
		director.groups.clear()
	var keys := ["grunt", "archer", "brute", "flyer", "shield", "bomber", "lancer", "golem", "wisp", "warlock", "spinner", "knight", "ghost", "glitch", "banner", "charger"]
	if pack: keys.clear()
	for k: String in keys: director.spawn_minion(k, main.player.global_position.x + randf_range(-600.0, 600.0))
	var hide := OS.get_environment("BENCH_HIDE")
	if "hud" in hide: main.hud.visible = false
	if "bg" in hide: main.get_node("BackgroundLayer").visible = false
	if "stage" in hide: main.get_node("Stage").visible = false
	if "player" in hide: main.player.visible = false
	var acts: Array = Array(OS.get_environment("BENCH_ACTS").split(",")) if OS.get_environment("BENCH_ACTS") != "" else ["attack", "attack", "jump", "attack", "dash", "skill_1", "attack", "skill_3", "attack", "skill_4", "attack"]
	var times := PackedInt64Array()
	var n := 1500
	var t_prev := Time.get_ticks_usec()
	for f in n:
		if f % 12 == 0:
			var a: String = acts[(f / 12) % acts.size()]
			Input.action_press(a)
		elif f % 12 == 3:
			for a: String in acts: Input.action_release(a)
		await physics_frame
		main.player.hp = main.player.stats.max_hp
		main.player.energy = main.player.stats.max_energy
		var guard := 0
		if f % 60 == 0: main._vacuum_orbs()
		while not pack and director._alive.size() < int(OS.get_environment("BENCH_N") if OS.get_environment("BENCH_N") != "" else "16") and guard < 1 and f % 20 == 0:
			director.spawn_minion(keys[(f + guard) % keys.size()], main.player.global_position.x + (600.0 if (f + guard) % 2 == 0 else -600.0))
			guard += 1
		for e in main.get_tree().get_nodes_in_group("enemies"):
			if "enemy" in hide: e.visible = false
		if "clones" in hide:
			for c in main.get_tree().get_nodes_in_group("clones"): c.visible = false
		var t := Time.get_ticks_usec()
		times.append(t - t_prev)
		t_prev = t
	var kinds := {}
	for c in main.fx.get_children():
		var k: String = c.get_script().resource_path.get_file() if c.get_script() else c.get_class()
		if c.get("style") != null: k += ":" + str(c.get("style"))
		kinds[k] = int(kinds.get(k, 0)) + 1
	print("BENCH fx ", kinds)
	var arr := Array(times); arr.sort()
	var sum := 0
	for v in arr: sum += v
	print("BENCH acts=", OS.get_environment("BENCH_ACTS"), " n=", OS.get_environment("BENCH_N"), " nodes=", root.get_child_count(), "/", main.fx.get_child_count(), " clones=", main.get_tree().get_nodes_in_group("clones").size(), " objs=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("BENCH hide=[%s] avg=%.2f ms  median=%.2f  p95=%.2f  alive=%d" % [hide, sum / float(n) / 1000.0, arr[n / 2] / 1000.0, arr[int(n * 0.95)] / 1000.0, main.get_tree().get_nodes_in_group("enemies").size()])
	quit(0)
