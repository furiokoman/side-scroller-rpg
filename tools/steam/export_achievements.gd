extends SceneTree
## Lists all achievements the way Steamworks asks for them (one per line:
## API name, hidden, name, text, separated by tabs), and draws their icons,
## 256 x 256, one for unlocked and one for locked.
##
##   godot --headless --path . --script res://tools/steam/export_achievements.gd
##   xvfb-run godot --rendering-driver opengl3 --path . --script res://tools/steam/export_achievements.gd -- icons <folder>

const Toast := preload("res://scripts/ui/achievement_toast.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var data: GDScript = load("res://data/achievement_data.gd")
	for a: Dictionary in data.LIST:
		print("\t".join([a.id, "hidden" if a.get("hidden", false) else "", a.name, a.desc]))
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "icons":
		for got: bool in [true, false]:
			await _icon(got, args[1].path_join("achievement%s.png" % ("" if got else "_locked")))
	quit()


func _icon(got: bool, path: String) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var c := Control.new()
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(0, 0, 256, 256), Color(0.06, 0.07, 0.12))
		Toast.draw_medal(c, Vector2(128, 128), got, 104.0))
	view.add_child(c)
	root.add_child(view)
	for i in 3:
		await process_frame
	view.get_texture().get_image().save_png(path)
	view.queue_free()
