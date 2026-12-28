extends SceneTree
## One player of an online match over a relay (SPIRIT_RELAY=ws://...). Start it
## several times: ROLE=host PLAYERS=3 once, ROLE=guest ROOM=code for the others.
## Every figure is played by a bot. At the end each prints the table it has, they
## have to be the same. QUIT=1: the host leaves in the middle instead, someone
## else has to go on.


func _initialize() -> void:
	_run.call_deferred()


func _env(key: String, other: String) -> String:
	var v := OS.get_environment(key)
	return v if v != "" else other


func _run() -> void:
	var vs := root.get_node("Versus")
	var net := root.get_node("Net")
	root.get_node("Sfx").muted = true
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	vs.enter()
	var hosting := _env("ROLE", "host") == "host"
	if hosting:
		net.host()
		var t0 := Time.get_ticks_msec()
		while net.player_count() < int(_env("PLAYERS", "2")) and Time.get_ticks_msec() - t0 < 30000 and net.state != net.State.ERROR:
			await process_frame
		await create_timer(2.0).timeout
		vs.room.mode = _env("MODE", "all")
		vs.room.map = _env("MAP", "square")
		vs.room.bots = int(_env("BOTS", "0"))
		vs.start()
	else:
		net.join(_env("ROOM", ""))
	var began := Time.get_ticks_msec()
	while vs.match_node == null or not is_instance_valid(vs.match_node):
		await process_frame
		if Time.get_ticks_msec() - began > 45000 or net.state == net.State.ERROR:
			print("NO MATCH: %s" % net.status_text())
			quit(1)
			return
	var m = vs.match_node
	await process_frame
	m.autoplay()
	var frames := 0
	var t := Time.get_ticks_msec()
	while is_instance_valid(m) and m.phase != "end":
		await process_frame
		frames += 1
		if hosting and Time.get_ticks_msec() - t > float(_env("SECONDS", "30")) * 1000.0:
			if _env("QUIT", "") != "":
				print("host leaves on purpose")
				quit()
				return
			m.stop()
		elif not hosting and net.is_host() and Time.get_ticks_msec() - t > (float(_env("SECONDS", "30")) + 6.0) * 1000.0:
			print("player %d is host now, phase %s, clock %.0f" % [vs.my_id(), m.phase, m.clock])
			m.stop()
	if not is_instance_valid(m):
		print("MATCH GONE: %s" % net.status_text())
		quit(1)
		return
	await create_timer(1.5).timeout
	print("player %d, %.0f fps, ping %d ms, round %d, table %s, results %s" % [vs.my_id(), frames * 1000.0 / (Time.get_ticks_msec() - t), net.rtt_ms, m.round_no,
		m.ranking().map(func(f: Dictionary) -> Array: return [f.id, f.wins, f.falls]), m.taken.values().map(func(v: Array) -> Dictionary: return v[1])])
	await create_timer(11.0).timeout
	print("after the match: screen %s, room of %d, match runs %s" % [current_scene.menu.screen, net.player_count(), vs.match_node != null and is_instance_valid(vs.match_node)])
	quit()
