extends RefCounted
## "Chronik" screen of the pause menu: every Erinnerungssplitter found so
## far, one tab per act. Drawn by menu_layer.gd with its own text and button
## tools. Acts nobody has reached yet are not shown, so nothing is spoiled.

const ROW_H := 74.0

## Act shown right now (from 1; the endless epilogue comes after the last).
var act := 1


## Starts with the act the player is in.
func opened() -> void:
	act = StoryData.memory_act(GameState.stage)


## Acts with a tab: all that were reached.
func last_act() -> int:
	return StoryData.memory_act(GameState.best_stage)


func turn(by: int) -> void:
	act = wrapi(act - 1 + by, 0, last_act()) + 1


func draw(menu: CanvasLayer, canvas: Control, vp: Vector2) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.93))
	menu._text(Vector2(vp.x * 0.5, 50), "CHRONIK", 38, Color(1, 0.85, 0.4), 8)

	# Tabs
	var n := last_act()
	var gap := 12.0
	var tw := minf(200.0, (vp.x - 32.0 - gap * (n - 1)) / n)
	var x := vp.x * 0.5 - (tw * n + gap * (n - 1)) * 0.5
	for a in range(1, n + 1):
		var on := a == act
		var list := StoryData.memory_list(a)
		var label := "%s  ·  %d / %d" % [StoryData.memory_act_short(a), _found(a), list.size()]
		menu._button("act_%d" % a, Rect2(x, 70, tw, 44), label, Color(1.0, 0.85, 0.35) if on else Color(0.5, 0.55, 0.75))
		x += tw + gap
	menu._text(Vector2(vp.x * 0.5, 144), StoryData.memory_act_name(act), 22, Color(0.9, 0.9, 1.0), 4)

	# The memories of this act
	var w := minf(vp.x - 80.0, 1000.0)
	var left := vp.x * 0.5 - w * 0.5
	var top := 160.0
	var rows := StoryData.memory_list(act)
	var h := minf(ROW_H, (vp.y - 76.0 - top) / rows.size())
	# Little room (options: bigger texts make the layout smaller): tighter rows.
	var tight := h < 60.0
	var up := 5.0 if tight else 12.0
	var down := 11.0 if tight else 14.0
	for i in rows.size():
		var y := top + h * i
		var has := GameState.memories.has(StoryData.memory_id(act, i))
		canvas.draw_rect(Rect2(left, y, w, h - 6.0), Color(0.55, 0.7, 1.0, 0.1 if has else 0.04))
		canvas.draw_rect(Rect2(left, y, 4, h - 6.0), Color(0.6, 0.85, 1.0, 0.9 if has else 0.2))
		_crystal(canvas, Vector2(left + 34.0, y + (h - 6.0) * 0.5), has)
		if has:
			menu._fit_text(Vector2(left + 66.0, y + h * 0.5 - up), rows[i][0], 12 if tight else 17, w - 82.0, Color(1.0, 0.88, 0.55))
			menu._fit_text(Vector2(left + 66.0, y + h * 0.5 + down), rows[i][1], 16 if tight else 21, w - 82.0, Color(0.94, 0.93, 1.0))
		else:
			menu._fit_text(Vector2(left + 66.0, y + h * 0.5 + 3.0), "Noch nicht gefunden", 18, w - 82.0, Color(0.7, 0.75, 0.9, 0.55))

	var by := vp.y - 62.0
	var row := [["chronicle_back", "Zurück", Color(0.6, 0.8, 1.0)]]
	if not Net.is_coop():
		row.append(["prologue", "Prolog spielen", Color(0.6, 0.9, 0.65)])
	if GameState.ending_unlocked():
		row.append(["ending", "Ende ansehen", Color(0.8, 0.65, 1.0)])
	var bx := vp.x * 0.5 - (232.0 * row.size() - 12.0) * 0.5
	for b: Array in row:
		menu._button(b[0], Rect2(bx, by, 220, 48), b[1], b[2])
		bx += 232.0


func _found(a: int) -> int:
	var n := 0
	for i in StoryData.memory_list(a).size():
		if GameState.memories.has(StoryData.memory_id(a, i)):
			n += 1
	return n


func _crystal(canvas: Control, c: Vector2, has: bool) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -17), c + Vector2(9, -3), c + Vector2(0, 15), c + Vector2(-9, -3)])
	if has:
		canvas.draw_circle(c, 20.0, Color(0.5, 0.75, 1.0, 0.15))
		canvas.draw_colored_polygon(pts, Color(0.55, 0.8, 1.0))
		canvas.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c]), Color(0.9, 0.97, 1.0))
	pts.append(pts[0])
	canvas.draw_polyline(pts, Color(1, 1, 1, 0.8 if has else 0.25), 2.0)
