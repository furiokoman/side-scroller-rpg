extends SceneTree
## Pictures of every place of some stages: godot -s tools/foto/tour.gd -- <out dir> 1,2,3 [shots per stage]
func _initialize() -> void:
	_go()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var gs: Node = root.get_node("GameState")
	await process_frame
	gs.show_title = false
	gs.best_stage = 20
	gs.difficulty = "normal"
	var gen = load("res://data/map_gen.gd")
	for st: String in a[1].split(","):
		gs.stage = int(st)
		change_scene_to_file("res://scenes/main.tscn")
		for i in 12:
			await process_frame
		var main: Node = current_scene
		var p: Node2D = main.get("player")
		p.hp = 1e9
		p.invulnerable = true
		var spots: Array = []
		var seen := {}
		for q: Dictionary in gen.current.get("places", []):
			if not seen.has(q.get("kind", "")):
				seen[q.get("kind", "")] = true
				spots.append([q.get("kind", "?"), (float(q.x0) + float(q.x1)) * 0.5, float(q.get("y", 0.0))])
		var n := int(a[2]) if a.size() > 2 else 3
		var l: float = gen.current.length
		for i in maxi(1, n - spots.size()):
			spots.append(["way", l * (i + 0.5) / maxi(1, n - spots.size()), NAN])
		var k := 0
		for s: Array in spots.slice(0, n):
			p.position = Vector2(s[1], (gen.floor_at(s[1]) if is_nan(s[2]) else gen.floor_at(s[1], s[2] - 30.0)) - 4.0)
			p.velocity = Vector2.ZERO
			root.get_camera_2d().reset_smoothing()
			await create_timer(0.35).timeout
			for c: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
				if c.layer > 0:
					c.visible = false
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%d_%s.jpg" % [a[0], st.pad_zeros(2), k, s[0]], 0.9)
			k += 1
		print("STAGE ", st, " ", spots.slice(0, n).map(func(s: Array) -> String: return s[0]), " calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " MB ", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6)
	quit()
