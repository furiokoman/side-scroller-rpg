extends SceneTree
## Plays the photo test piece by script and takes pictures.
##   godot -s tools/foto/drive.gd -- <folder> <name of a run below>
const RUNS := {
	"look": [[0.6, ""], [0.0, "shot"], [1.1, "move_right"], [0.0, "shot"], [0.15, "move_right+jump"], [0.25, "move_right"], [0.0, "shot"], [0.9, "move_right"]],
	"fight": [[0.0, "at 1130"], [0.7, ""], [0.0, "shot"], [0.07, "attack"], [0.05, ""], [0.0, "shot"], [0.2, ""], [0.07, "attack"], [0.05, ""], [0.0, "shot"], [0.22, ""], [0.07, "attack"], [0.1, ""], [0.0, "shot"], [0.8, ""], [0.0, "shot"]],
	"rift": [[0.0, "at 2250"], [0.5, ""], [0.5, "skill_1"], [0.0, "shot"], [0.12, ""], [0.0, "shot"], [0.12, ""], [0.0, "shot"], [0.5, ""], [0.0, "shot"]],
	"dash": [[0.5, ""], [0.05, "move_right+dash"], [0.06, "move_right"], [0.0, "shot"], [0.5, "guard"], [0.0, "shot"]],
	"die": [[0.0, "at 2600"], [0.0, "weak"], [3.0, ""], [0.0, "shot"], [3.0, ""], [0.0, "shot"], [0.05, "ui_accept"], [1.5, ""], [0.0, "shot"]],
	"win": [[0.3, ""], [0.0, "kill"], [1.0, ""], [0.0, "shot"], [3.0, ""], [0.0, "shot"]],
	"end": [[0.0, "at 1960"], [0.6, ""], [0.0, "shot"], [0.0, "at 3300"], [0.5, ""], [0.0, "shot"]],
}


func _initialize() -> void:
	_go()


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	change_scene_to_file("res://foto/foto.tscn")
	for i in 5:
		await process_frame
	var n := 0
	for s: Array in RUNS[a[1]]:
		var k: String = s[1]
		var g: Node = current_scene
		if k == "shot":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [a[0], a[1], n], 0.92)
			n += 1
		elif k.begins_with("at "):
			g.player.position.x = float(k.substr(3))
			g.camera.snap()
		elif k == "weak":
			g.player.hp = 5.0
		elif k == "kill":
			for e: Node in get_nodes_in_group("enemies"):
				e.take_hit(99999, Vector2(200, -50), false)
		else:
			var keys := k.split("+", false)
			for x in keys:
				Input.action_press(x)
			await create_timer(s[0]).timeout
			for x in keys:
				Input.action_release(x)
	print("DONE hp %s left %s" % [current_scene.player.hp, current_scene.left])
	quit()
