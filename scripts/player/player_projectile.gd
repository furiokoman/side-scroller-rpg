extends Node2D
## Player projectile. Styles:
##   shot        : small energy bullet (default K)
##   ki          : Ki-Blast (tap Kamehameha)
##   getsuga     : big piercing crescent wave
##   bankai_wave : black-red wave launched by sword swings in Bankai
##   rasengan    : slow spinning ball, hits repeatedly, explodes at the end

var player            # owner, provides deal_damage()
var style := "shot"
var velocity := Vector2.ZERO
var damage := 10.0
var pierce := false
var lifetime := 1.0
var explode_damage := 0.0
var tick_rate := 0.0     # > 0: multi-hit on everything it touches

var _t := 0.0
var _hit: Array[Node] = []
var _tick := 0.0


func _ready() -> void:
	z_index = 30


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	position += velocity * delta
	if tick_rate > 0.0:
		_tick -= delta
		if _tick <= 0.0:
			_tick = tick_rate
			_hit.clear()       # allows hitting the same enemy again
	_check_hits()
	if _t >= lifetime:
		_finish()
	queue_redraw()


func _rect() -> Rect2:
	match style:
		"getsuga":
			return Rect2(global_position - Vector2(30, 60), Vector2(60, 120))
		"bankai_wave":
			return Rect2(global_position - Vector2(24, 45), Vector2(48, 90))
		"rasengan":
			return Rect2(global_position - Vector2(26, 26), Vector2(52, 52))
	return Rect2(global_position - Vector2(12, 10), Vector2(24, 20))


func _check_hits() -> void:
	if player == null:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if e in _hit or not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		if _rect().intersects(e.hurtbox_rect()):
			_hit.append(e)
			var kb := Vector2(signf(velocity.x) * (60.0 if tick_rate > 0.0 else 260.0), -100.0 if tick_rate > 0.0 else -140.0)
			player.deal_damage(e, damage, kb, "skill", false, _damage_kind())
			if not pierce:
				_finish()
				return


func _finish() -> void:
	if explode_damage > 0.0 and player:
		player.skills.explode(global_position, 95.0, explode_damage, Color(0.5, 0.8, 1.0))
		explode_damage = 0.0
	else:
		GameFeel.hit_spark(global_position, signf(velocity.x), _color(), 0.8)
	queue_free()


func _color() -> Color:
	match style:
		"getsuga":
			return Color(0.6, 0.85, 1.0)
		"bankai_wave":
			return Color(0.8, 0.05, 0.1)
		"rasengan":
			return Color(0.5, 0.8, 1.0)
		"ki":
			return Color(1.0, 0.85, 0.3)
	return Color(0.6, 0.85, 1.0)


func _draw() -> void:
	var d := signf(velocity.x) if velocity.x != 0.0 else 1.0
	var c := _color()
	var fade := clampf((lifetime - _t) / 0.15, 0.0, 1.0)
	match style:
		"getsuga", "bankai_wave":
			var h := 60.0 if style == "getsuga" else 45.0
			var inner := Color(1, 1, 1, 0.9 * fade) if style == "getsuga" else Color(0.05, 0.0, 0.05, 0.9 * fade)
			# Crescent made of two arcs
			var center := Vector2(-d * h * 0.6, 0)
			var a0 := -1.1 if d > 0 else PI - 1.1
			var a1 := 1.1 if d > 0 else PI + 1.1
			draw_arc(center, h, a0, a1, 20, Color(c, 0.35 * fade), 26.0)
			draw_arc(center, h, a0, a1, 20, Color(c, 0.9 * fade), 12.0)
			draw_arc(center, h, a0, a1, 20, inner, 4.0)
		"rasengan":
			draw_circle(Vector2.ZERO, 26.0, Color(c, 0.25))
			draw_circle(Vector2.ZERO, 18.0, Color(c, 0.7))
			for i in 4:
				var a := _t * 30.0 + i * PI * 0.5
				draw_arc(Vector2.ZERO, 14.0, a, a + 1.2, 8, Color(1, 1, 1, 0.9), 3.0)
			draw_circle(Vector2.ZERO, 6.0, Color.WHITE)
		_:
			draw_line(Vector2(-d * 30.0, 0), Vector2.ZERO, Color(c, 0.4), 10.0)
			draw_circle(Vector2.ZERO, 11.0, Color(c, 0.5))
			draw_circle(Vector2.ZERO, 6.0, Color(1, 1, 1, 0.95))


## Damage type of this projectile: blades cut, ki is energy.
func _damage_kind() -> String:
	if style in ["getsuga", "bankai_wave"]:
		return "cut"
	if style == "ki":
		return "energy"
	return ""
