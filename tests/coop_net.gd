extends SceneTree
## Two players of a story stage over a relay (SPIRIT_RELAY=ws://...): start it
## once with ROLE=host and once with ROLE=guest ROOM=code. The guest runs ahead
## and then to the boss, the host beats the first group. Both print the number
## of enemies that is left, every two seconds: it has to be the same.
##   STAGE=7 SECONDS=40


func _initialize() -> void:
	_run.call_deferred()


func _env(key: String, other: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else other


func _run() -> void:
	var gs := root.get_node("GameState")
	var net := root.get_node("Net")
	root.get_node("Sfx").muted = true
	gs.reset()
	gs.show_title = false
	gs.level = 40
	gs.stage = int(_env("STAGE", "7"))
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	var hosting := _env("ROLE", "host") == "host"
	if hosting:
		net.host()
	else:
		net.join(_env("ROOM", "TESTA"))
	var began := Time.get_ticks_msec()
	while not net.partner:
		await process_frame
		if Time.get_ticks_msec() - began > 30000:
			print("NO PARTNER: %s" % net.status_text())
			quit(1)
			return
	await create_timer(3.0).timeout
	var start := Time.get_ticks_msec()
	var next := 0
	var beaten := []
	current_scene.director.group_beaten.connect(func(i: int) -> void: beaten.append(i))
	while Time.get_ticks_msec() - start < int(_env("SECONDS", "40")) * 1000:
		await physics_frame
		var main := current_scene
		var d: Node = main.director
		main.player.hp = main.player.stats.max_hp
		var t := (Time.get_ticks_msec() - start) / 1000.0
		if hosting and t > 12.0 and t < 14.0:
			for e: Node in d.groups._members[0].duplicate():
				e.wake()
				e.take_hit(999999, Vector2.ZERO, false)
		if not hosting:
			var way: Array = d._layout.path
			var k := clampi(int(t / 25.0 * way.size()), 0, way.size() - 1)
			if t > 4.0 and t < 25.0 and main.player.global_position.distance_to(way[k]) > 250.0:
				main.player.global_position = way[k] + Vector2(0, -4)
		if t >= next:
			next += 2
			var here := get_nodes_in_group("enemies")
			print("COOP %s t=%d left=%d nodes=%d near=%d x=%d beaten=%s boss=%s fight=%s" % ["host " if hosting else "guest", int(t), d.groups.left(), here.size(),
				here.filter(func(e: Node) -> bool: return e.visible and absf(e.global_position.x - main.player.global_position.x) < 900.0).size(),
				int(main.player.global_position.x), beaten, is_instance_valid(main.hud.boss), d.fighting()])
	quit(0)
