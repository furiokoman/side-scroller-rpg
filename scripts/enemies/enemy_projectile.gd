extends Node2D
## Enemy projectile. Moves in a straight line (optionally with gravity),
## hits the player's hurtbox, disappears after its lifetime.
## Styles: "kunai" (ninja), "orb" (boss energy ball), "wave" (ground shockwave),
## "cero" (big slow boss ball, jump over it).

var velocity := Vector2.ZERO
var damage := 5
var knockback := Vector2(200, -120)
var style := "kunai"
var lifetime := 2.5
var gravity := 0.0
## Player skills can reflect projectiles (Aura burst in step 3).
var reflected := false

var _t := 0.0


func _ready() -> void:
	add_to_group("enemy_projectiles")
	z_index = 20


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	velocity.y += gravity * delta
	position += velocity * delta
	if _t >= lifetime:
		queue_free()
		return

	if reflected:
		_hit_enemies()
	else:
		var player = get_tree().get_first_node_in_group("player")
		if player and player.is_alive() and _rect().intersects(player.hurtbox()):
			if player.take_hit(damage, knockback):
				GameFeel.hit_spark(global_position, signf(velocity.x), Color(1, 0.5, 0.5))
				queue_free()
				return
	queue_redraw()


## Sends the projectile back at enemies (used by deflect skills).
func reflect() -> void:
	if reflected:
		return
	reflected = true
	velocity.x = -velocity.x * 1.3
	knockback.x = -knockback.x
	_t = 0.0


func _hit_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		if e.hurtbox_rect().intersects(_rect()):
			e.take_hit(damage * 2, knockback, false)
			GameFeel.hit_spark(global_position, signf(velocity.x), Color(0.6, 0.9, 1.0))
			queue_free()
			return


func _rect() -> Rect2:
	if style == "cero":
		return Rect2(global_position - Vector2(30, 30), Vector2(60, 60))
	if style == "wave":
		return Rect2(global_position + Vector2(-18, -50), Vector2(36, 50))
	return Rect2(global_position - Vector2(12, 8), Vector2(24, 16))


func _draw() -> void:
	var d := signf(velocity.x) if velocity.x != 0.0 else 1.0
	var tint := Color(0.6, 0.9, 1.0) if reflected else Color.WHITE
	match style:
		"orb":
			var c := Color(0.85, 0.2, 0.4) * tint
			draw_circle(Vector2.ZERO, 16.0, Color(c, 0.3))
			draw_circle(Vector2.ZERO, 10.0, c)
			draw_circle(Vector2.ZERO, 5.0, Color(1, 0.9, 0.9))
			draw_line(Vector2.ZERO, Vector2(-d * 30.0, 0), Color(c, 0.4), 8.0)
		"cero":
			var c := Color(0.95, 0.15, 0.3) * tint
			var pulse := 1.0 + sin(_t * 25.0) * 0.08
			draw_circle(Vector2.ZERO, 46.0 * pulse, Color(c, 0.2))
			draw_circle(Vector2.ZERO, 32.0 * pulse, Color(c, 0.55))
			draw_circle(Vector2.ZERO, 18.0, Color(1, 0.85, 0.9))
			draw_line(Vector2.ZERO, Vector2(-d * 70.0, 0), Color(c, 0.35), 30.0)
		"wave":
			var k := 0.8 + sin(_t * 30.0) * 0.2
			draw_colored_polygon(PackedVector2Array([
				Vector2(-16, 0), Vector2(-4 * d, -46 * k), Vector2(16, 0),
			]), Color(0.9, 0.3, 0.4, 0.85) * tint)
			draw_line(Vector2(-20, 0), Vector2(20, 0), Color(1, 0.8, 0.8), 3.0)
		_:
			# Kunai with a purple chakra trail
			draw_line(Vector2(-d * 26.0, 0), Vector2(0, 0), Color(0.6, 0.3, 0.9, 0.4) * tint, 6.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(d * 14.0, 0), Vector2(0, -4), Vector2(-d * 6.0, 0), Vector2(0, 4),
			]), Color(0.8, 0.85, 0.9) * tint)
			draw_circle(Vector2(-d * 9.0, 0), 3.0, Color(0.4, 0.3, 0.3))
