extends SceneTree
## Starts a stage of the real game, puts enemies or a boss there, takes pictures.
##   godot -s tools/foto/play.gd -- <out.jpg prefix> key=value ...
##   stage=7 x=900 foes=archer,brute boss=3 modes=bankai,gear style=fist acts=attack,skill_1 shots=3 wait=0.6 zoom=
var o := {"stage": "1", "x": "", "foes": "", "modes": "", "style": "sword", "acts": "", "shots": "1", "wait": "0.5", "warm": "1.0", "boss": "", "god": "1", "path": "", "gap": "120", "bosses": "", "place": "", "state": "", "clean": "", "y": ""}


func _initialize() -> void:
	_go()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	for s in a.slice(1):
		o[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var gs: Node = root.get_node("GameState")
	await process_frame
	gs.show_title = false
	gs.stage = int(o.stage)
	gs.best_stage = maxi(gs.best_stage, 20)
	gs.difficulty = "normal"
	gs.style = o.style
	for sk: String in load("res://data/skill_data.gd").SKILLS:
		if not gs.has_skill(sk):
			gs.skills.append(sk)
	if o.place == "village":
		gs.start_village()
	elif o.place == "prologue":
		gs.start_prologue()
	change_scene_to_file("res://scenes/main.tscn")
	for i in 20:
		await process_frame
	var main: Node = current_scene
	var p: Node2D = main.get("player")
	if o.god == "1":
		p.hp = 1e9
	if o.x != "":
		p.position = Vector2(float(o.x), load("res://data/map_gen.gd").floor_at(float(o.x)) - 2.0)
		if o.y != "":
			p.position.y = float(o.y)
		var cam := root.get_camera_2d()
		if cam:
			cam.reset_smoothing()
	if o.clean != "":
		for n: CanvasLayer in [main.tutorial, main.hud]:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			n.visible = false
	var k := 0
	for f: String in o.foes.split(",", false):
		k += 1
		var e = load("res://scripts/enemies/enemy.gd").new()
		e.setup(f, 1.0)
		e.position = p.position + Vector2(150.0 + float(o.gap) * k, -4)
		e.home = e.position
		e.awake = false
		e.facing = -1.0
		main.get_node("Stage" if main.has_node("Stage") else ".").add_child(e)
		if o.state != "":
			e.ready.connect(func() -> void: e.ai = int(o.state))
			e.ai = int(o.state)
			e._t = 0.2
	for f: String in o.bosses.split(",", false):
		k += 1
		var b = load("res://scripts/enemies/boss.gd").new()
		b.setup("boss", 1.0)
		b.def = load("res://data/boss_data.gd").BOSSES[int(f)]
		b.position = p.position + Vector2(float(o.gap) * k, -4)
		b.arena = Vector2(p.position.x - 3000, p.position.x + 3000)
		b.facing = -1.0
		main.add_child(b)
		b.set_physics_process(false)
	if o.modes != "":
		p.skills.modes.assign(o.modes.split(","))
		p.skills.ssj_stage = 2
		p.skills.mode = o.modes.split(",")[0]
	if o.modes != "":
		p.skills.mode_time = 60.0
		p.skills.mode_duration = 60.0
	await create_timer(float(o.warm)).timeout
	var acts: PackedStringArray = o.acts.split(",", false)
	for i in int(o.shots):
		if i < acts.size():
			for q in acts[i].split("+"):
				Input.action_press(q)
		await create_timer(float(o.wait)).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s_%d.jpg" % [a[0], i], 0.92)
		if i < acts.size():
			for q in acts[i].split("+"):
				Input.action_release(q)
	print("DONE ", p.position, " calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tex MB ", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6)
	quit()
