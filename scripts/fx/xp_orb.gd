extends Node2D
## XP / essence orb dropped by enemies. Pops out, falls to the ground, and is
## pulled to the player once inside the magnet radius.

signal collected(amount: int)

var amount := 1
## A Glutsplitter instead of essence.
var ember := false
var velocity := Vector2.ZERO
var _t := 0.0
var _pulled := false


func _ready() -> void:
	z_index = 25
	velocity = Vector2(randf_range(-160, 160), randf_range(-420, -260))


func pull() -> void:
	_pulled = true
	_t = maxf(_t, 0.35)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	var player = get_tree().get_first_node_in_group("player")
	if player and player.is_alive():
		var target: Vector2 = player.global_position + Vector2(0, -45)
		var dist := global_position.distance_to(target)
		if _t > 0.35 and (dist < player.stat("magnet") or _pulled):
			_pulled = true
			velocity = (target - global_position).normalized() * (500.0 + _t * 400.0)
			if dist < 24.0:
				collected.emit(amount)
				queue_free()
				return
	if not _pulled:
		velocity.y += 1400.0 * delta
		velocity.x = move_toward(velocity.x, 0.0, 200.0 * delta)
		var gy := MapGen.floor_at(position.x, position.y - 40.0) - 10.0
		if position.y > gy and velocity.y > 0.0:
			position.y = gy
			velocity.y = -velocity.y * 0.3
	position += velocity * delta
	queue_redraw()


func _draw() -> void:
	var r := 6.0 + minf(amount, 10) * 0.6
	var pulse := 1.0 + sin(_t * 10.0) * 0.15
	if ember:
		Ink.disc(self, Vector2.ZERO, 16.0 * pulse, Color(EconomyData.EMBER, 0.45))
		draw_set_transform(Vector2.ZERO, sin(_t * 3.0) * 0.4)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(6, -1), Vector2(1, 9), Vector2(-6, 2)]), EconomyData.EMBER)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(1, 9), Vector2(-6, 2)]), Color(1.0, 0.82, 0.5))
		draw_set_transform(Vector2.ZERO)
		return
	Ink.disc(self, Vector2.ZERO, r * 2.6 * pulse, Color(0.3, 1.0, 0.62, 0.35))
	Ink.disc(self, Vector2.ZERO, r * 1.2, Color(0.45, 1.0, 0.72, 0.54))
	Ink.disc(self, Vector2.ZERO, r * 0.6, Color(0.9, 1.0, 0.94, 0.54))
