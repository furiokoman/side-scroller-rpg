extends Node2D
## Shadow clone (Schattendoppelgänger). Runs to the nearest enemy and attacks
## on its own until its time runs out. Damage goes through the player's
## deal_damage(), so all upgrades apply. With the Haki-Doppelgänger fusion its
## hits also stun.

var player
var lifetime := 6.0
var facing := 1.0
var damage := 7.0

var _t := 0.0
var _attack_cd := 0.3
var _swing := 0.0
var _vy := 0.0


func _ready() -> void:
	z_index = 5


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or player == null:
		return
	_t += delta
	_attack_cd -= delta
	_swing = maxf(0.0, _swing - delta)

	var target = _nearest_enemy()
	var goal_x: float = player.global_position.x + 50.0 * -facing
	if target:
		var tx: float = target.global_position.x
		facing = signf(tx - global_position.x) if tx != global_position.x else facing
		goal_x = tx - facing * 55.0
		if absf(tx - global_position.x) < 85.0 and _attack_cd <= 0.0:
			_attack(target)
	var dx := goal_x - global_position.x
	global_position.x += clampf(dx, -420.0 * delta, 420.0 * delta)
	# Stay on the ground line of the player (no own physics needed)
	global_position.y = lerpf(global_position.y, player.global_position.y if player.is_on_floor() else global_position.y, 0.2)

	if _t >= lifetime:
		GameFeel.hit_spark(global_position + Vector2(0, -40), 1.0, Color(1, 1, 1, 0.7), 1.2)
		queue_free()
	queue_redraw()


func _nearest_enemy():
	var best = null
	var bd := 600.0
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		var d: float = absf(e.global_position.x - global_position.x)
		if d < bd:
			bd = d
			best = e
	return best


func _attack(e) -> void:
	_attack_cd = 0.45
	_swing = 0.15
	player.deal_damage(e, damage, Vector2(facing * 160.0, -60.0), "clone")
	if GameState.has_flag("haki_clones"):
		e.stunned = maxf(e.stunned, 0.6)


func _draw() -> void:
	var a := clampf((lifetime - _t) / 0.4, 0.0, 1.0) * 0.75
	var haki := GameState.has_flag("haki_clones")
	var body := Color(0.25, 0.2, 0.35, a) if haki else Color(0.9, 0.9, 1.0, a * 0.6)
	var hair := Color(1.0, 0.55, 0.15, a)
	var f := facing
	draw_line(Vector2(-5, -30), Vector2(-7, 0), body, 8.0)
	draw_line(Vector2(5, -30), Vector2(7, 0), body, 8.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13, -64), Vector2(13, -64), Vector2(16, -26), Vector2(-16, -26),
	]), body)
	draw_circle(Vector2(0, -76), 11.0, Color(1.0, 0.82, 0.66, a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-13 * f, -74), Vector2(-16 * f, -88), Vector2(-2 * f, -98), Vector2(13 * f, -92), Vector2(12 * f, -80),
	]), hair)
	var ang := 0.3 if _swing > 0.0 else -2.0
	var dir := Vector2(cos(ang) * f, sin(ang))
	draw_line(Vector2(8 * f, -50), Vector2(8 * f, -50) + dir * 56.0, Color(0.85, 0.9, 1.0, a), 4.0)
	if _swing > 0.0:
		draw_arc(Vector2(8 * f, -50), 46.0, -1.2 if f > 0 else PI - 1.2, 0.4 if f > 0 else PI - 0.4, 12, Color(1, 0.7, 0.3, a), 10.0)
