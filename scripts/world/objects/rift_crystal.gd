extends "res://scripts/world/objects/map_object.gd"
## A crystal that holds the weight of things. A hit turns it off for a
## moment: every enemy around floats up helplessly, then it slams them down.

const REST := 12.0
const FLOATS := 1.0

var _lift := -1.0           # seconds left until the slam
var _held: Array = []
var _wave := 9.0


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-32, -112), Vector2(64, 100))


func trigger(_dir: float, _heavy: bool) -> void:
	_cool = REST
	_lift = FLOATS
	_wave = 0.0
	_held.clear()
	Sfx.play("aura", 1.5)
	var at := global_position + Vector2(0, -60)
	for e in foes():
		if e.hurtbox_rect().get_center().distance_to(at) < ObjectData.CRYSTAL_RADIUS:
			_held.append(e)
			stun(e, FLOATS + 0.5)


func _tick(delta: float) -> void:
	_wave += delta
	if _lift > 0.0:
		_lift -= delta
		if rules():
			for e in _held:
				if is_instance_valid(e) and e.ai != e.AI.DEAD and not is_boss(e):
					e.velocity.y = -150.0 * clampf(_lift / FLOATS * 1.6, 0.0, 1.0)
		if _lift <= 0.0:
			_slam()
	if _awake():
		queue_redraw()


func _slam() -> void:
	Sfx.play("explosion", 0.7)
	GameFeel.shake(7.0)
	for e in _held:
		if is_instance_valid(e) and e.ai != e.AI.DEAD:
			hurt(e, ObjectData.SHARE.crystal, Vector2(0, 900))
			GameFeel.hit_spark(e.global_position, 0.0, Color(0.75, 0.45, 1.0), 1.4)
	_held.clear()


func _paint(b: MeshBrush) -> void:
	var on := 1.0 if _cool <= 0.0 or _lift > 0.0 else 0.35
	var bob := sin(_t * 1.8) * 5.0 - (14.0 if _lift > 0.0 else 0.0)
	var c := Color(0.66, 0.4, 1.0)
	var pic := FotoThings.put(b, "claw", Vector2.ZERO, FotoThings.shade(ground))
	for s: float in [] if pic else [-1.0, 1.0]:
		b.draw_colored_polygon(PackedVector2Array([Vector2(s * 34, 0), Vector2(s * 12, 0), Vector2(s * 28, -26)]), ground.lightened(0.1))
	b.glow(Vector2(0, -60 + bob), 70, 80, Color(c, 0.35 * on))
	var at := Vector2(0, -60 + bob)
	if pic:
		FotoThings.put(b, "crystal", at + Vector2(0, 47), Color.WHITE.darkened(0.45 * (1.0 - on)))
	else:
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -44), at + Vector2(20, -12), at + Vector2(0, 40)]), c.darkened(0.45).lerp(c, on * 0.4))
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -44), at + Vector2(-20, -12), at + Vector2(0, 40)]), c.lerp(Color.WHITE, 0.25 * on).darkened(0.35 * (1.0 - on)))
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -44), at + Vector2(6, -14), at + Vector2(-20, -12)]), Color(0.95, 0.85, 1.0, 0.4 + 0.5 * on))
	for i in 4:
		var a := _t * 1.3 + i * TAU / 4.0
		b.draw_rect(Rect2(at + Vector2(cos(a) * 34 - 3, sin(a) * 9 + 6), Vector2(6, 6)), Color(ground.lightened(0.35), 0.5 + 0.5 * on))
	if _lift > 0.0:
		var r := ObjectData.CRYSTAL_RADIUS
		for i in 26:
			var x := -r + r * 2.0 * i / 25.0
			var y := -fposmod(_t * 340.0 + i * 97.0, 300.0)
			b.draw_line(Vector2(x, y), Vector2(x, y - 34), Color(c, 0.5), 2.5)
	if _wave < 0.5:
		b.draw_arc(at, ObjectData.CRYSTAL_RADIUS * _wave * 2.0, 0.0, TAU, 48, Color(c, 1.0 - _wave * 2.0), 6.0)
