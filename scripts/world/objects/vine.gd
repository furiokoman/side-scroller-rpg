extends Node2D
## A rope over a pit. Whoever jumps at its end holds on (player_body.gd,
## "hang"), swings with left / right and lets go with a jump. Every player
## swings on their own copy.

const GRAB := 46.0
const PULL := 7.5

var id := 0
var look := "vine"
var ground := Color(0.3, 0.3, 0.3)
var edge := Color(0.6, 0.6, 0.6)

var _angle := 0.1
var _speed := 0.0
var _wait := 0.0            # after letting go
var _pump := 0.0


func _ready() -> void:
	z_index = 2


func _top() -> Vector2:
	return Vector2(0, -160.0 - ObjectData.VINE_ROPE)


## Where the hands are (world).
func grip() -> Vector2:
	return global_position + _top() + Vector2(sin(_angle), cos(_angle)) * ObjectData.VINE_ROPE


## Speed of the grip, for the jump off.
func swing() -> Vector2:
	return Vector2(cos(_angle), -sin(_angle)) * _speed * ObjectData.VINE_ROPE


func pump(dir: float) -> void:
	_pump = dir


func let_go() -> void:
	_wait = 0.7


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null or absf(player.global_position.x - global_position.x) > 1400.0:
		return
	_wait = maxf(0.0, _wait - delta)
	var held: bool = player.hang == self
	if held:
		# Pushing with the swing makes it bigger, against it slows it down.
		_speed += _pump * 5.0 * delta
	_speed += -PULL * sin(_angle) * delta
	_speed *= 1.0 - (0.12 if held else 0.7) * delta
	_angle += _speed * delta
	if absf(_angle) > 1.05:
		_angle = signf(_angle) * 1.05
		_speed *= 0.5
	if not held:
		_speed += sin(Time.get_ticks_msec() * 0.0011 + id) * 0.12 * delta
		if _wait <= 0.0 and player.can_hang() and grip().distance_to(player.global_position + Vector2(0, -78)) < GRAB:
			_speed = clampf(_speed + player.velocity.x / ObjectData.VINE_ROPE * 0.9, -2.7, 2.7)
			player.grab_rope(self)
	_pump = 0.0
	queue_redraw()


func _draw() -> void:
	var b := MeshBrush.new()
	var top := _top()
	var end := grip() - global_position
	var c := Color(0.27, 0.42, 0.2) if look == "vine" else Color(0.6, 0.48, 0.3)
	# What it hangs from: a branch, or a beam between two posts far behind.
	var wood := Color(0.27, 0.19, 0.14).lerp(ground, 0.3)
	if look == "vine":
		b.draw_colored_polygon(PackedVector2Array([top + Vector2(-190, -30), top + Vector2(-60, -14), top + Vector2(130, -6), top + Vector2(-60, 8), top + Vector2(-190, 14)]), wood)
		for i in 7:
			b.draw_circle(top + Vector2(-170 + i * 48, -18 - (i % 3) * 9), 30 - (i % 2) * 8, Color(0.12, 0.26, 0.17).lightened(0.04 * (i % 3)))
	else:
		b.grad(Rect2(top.x - 130, top.y - 14, 260, 14), wood.lightened(0.1), wood.darkened(0.3))
		for s: float in [-1.0, 1.0]:
			b.draw_line(top + Vector2(s * 120, -8), top + Vector2(s * 60, -130), wood.darkened(0.35), 4.0)
		b.draw_circle(top + Vector2(0, -4), 9, Color(0.3, 0.3, 0.33))
	var prev := top
	for i in range(1, 11):
		var k := i / 10.0
		# Hangs through a little against the swing.
		var p := top.lerp(end, k) + Vector2(-_speed * 7.0 * sin(k * PI), 0)
		b.draw_line(prev, p, c.darkened(0.2 * (i % 2)), 6.0)
		if look == "vine" and i % 2 == 0:
			var s := 1.0 if i % 4 == 0 else -1.0
			b.draw_colored_polygon(PackedVector2Array([p, p + Vector2(s * 9, -7), p + Vector2(s * 20, 1), p + Vector2(s * 9, 6)]), c.lightened(0.15))
		prev = p
	b.draw_circle(end, 9.0, c.lightened(0.2))
	b.draw_line(end, end + Vector2(-_speed * 5.0, 22), c, 5.0)
	if _wait <= 0.0:
		b.glow(end, 34, 34, Color(1.0, 0.83, 0.4, 0.28))
	b.commit(self)
