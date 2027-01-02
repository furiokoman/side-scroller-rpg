extends "res://scripts/world/objects/map_object.gd"
## A stone lamp in the dark. Struck once it burns for good, throws light and
## slows the enemies in it. When every lamp with the same `look` burns, the
## gates with the lock "lamps_<look>" open.

const LIGHT := 330.0
const WARM := Color(1.0, 0.78, 0.4)

var lit := false
var _flare := 0.0


func _ready() -> void:
	super()
	add_to_group("lamps")


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-34, -118), Vector2(68, 118))


func can_use() -> bool:
	return not lit


func trigger(_dir: float, _heavy: bool) -> void:
	if lit:
		return
	lit = true
	_flare = 1.0
	Sfx.play("levelup", 0.9)
	GameFeel.hit_spark(global_position + Vector2(0, -92), 0.0, WARM, 2.0)
	var all := get_tree().get_nodes_in_group("lamps").filter(func(l: Node) -> bool: return l.look == look)
	if all.all(func(l: Node) -> bool: return l.lit):
		get_tree().call_group("gate_lamps_%s" % look, "open")
	queue_redraw()


func _tick(delta: float) -> void:
	if not lit:
		return
	_flare = maxf(0.0, _flare - delta * 1.5)
	if _awake():
		queue_redraw()
		for e in foes():
			if e.get("slowed") != null and e.global_position.distance_to(global_position) < LIGHT and not is_boss(e):
				e.slowed = maxf(e.slowed, 0.2)


func _paint(b: MeshBrush) -> void:
	var c := ground.lightened(0.3)
	var pic := FotoThings.put(b, "lamp", Vector2.ZERO, FotoThings.shade(ground))
	if not pic:
		_paint_stone(b, c)
	if lit:
		var f := 1.0 + 0.07 * sin(_t * 9.0) + _flare
		b.glow(Vector2(0, -88), 210 * f, 190 * f, Color(WARM, 0.33))
		if pic:
			b.glow(Vector2(0, -84), 20, 22, Color(1.0, 0.6, 0.2, 0.9))
		else:
			b.draw_rect(Rect2(-15, -100, 30, 26), WARM)
		b.draw_colored_polygon(PackedVector2Array([Vector2(-8, -75), Vector2(8, -75), Vector2(sin(_t * 7.0) * 3.0, -99)]), Color(1, 0.97, 0.8))


func _paint_stone(b: MeshBrush, c: Color) -> void:
	b.grad(Rect2(-9, -62, 18, 62), c, c.darkened(0.3))
	b.draw_rect(Rect2(-22, -8, 44, 8), c.darkened(0.15))
	b.draw_colored_polygon(PackedVector2Array([Vector2(-26, -62), Vector2(26, -62), Vector2(20, -72), Vector2(-20, -72)]), c.lightened(0.1))
	b.draw_rect(Rect2(-18, -102, 36, 30), Color(0.06, 0.05, 0.05))
	b.draw_colored_polygon(PackedVector2Array([Vector2(-34, -102), Vector2(34, -102), Vector2(12, -120), Vector2(-12, -120)]), c)
