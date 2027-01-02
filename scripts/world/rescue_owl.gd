extends Node2D
## Mira, the big owl of the village. When the player falls she comes down,
## takes them with everything they carry and flies off (main.gd,
## _on_player_died). That is why nothing is ever lost.

signal done

const COME := 0.6
const HOLD := 0.18
const LEAVE := 0.85
const TIME := COME + HOLD + LEAVE

var player: Node2D
var _t := 0.0
var _from := Vector2.ZERO
var _body := Vector2.ZERO
var _dir := 1.0


func _ready() -> void:
	z_index = 30
	_dir = -1.0 if player.facing > 0.0 else 1.0
	_body = player.global_position
	_from = _body + Vector2(-620.0 * _dir, -560.0)
	global_position = _from
	# From here on she decides where the player is.
	player.set_physics_process(false)
	Sfx.play("dash", 0.6)


func _process(delta: float) -> void:
	_t += delta
	var grab := _body + Vector2(0, -78)
	if _t < COME:
		var k := _t / COME
		k = 1.0 - (1.0 - k) * (1.0 - k)
		global_position = _from.lerp(grab, k) + Vector2(0, 90.0 * sin(k * PI))
	elif _t < COME + HOLD:
		global_position = grab
	else:
		var k := (_t - COME - HOLD) / LEAVE
		global_position = grab + Vector2(720.0 * _dir * k * k, -760.0 * k * k - 60.0 * k)
	if is_instance_valid(player) and _t >= COME:
		player.global_position = global_position + Vector2(0, 78)
	queue_redraw()
	if _t >= TIME:
		set_process(false)
		visible = false
		if is_instance_valid(player):
			player.visible = false
		done.emit()


func _draw() -> void:
	paint(self, Vector2.ZERO, _dir, 1.0, _t, 1.25)


## fly: 0 = sits with folded wings, 1 = wings spread and beating.
static func paint(ci: CanvasItem, at: Vector2, dir: float, fly: float, t: float, k: float) -> void:
	if load("res://foto/enemy_look.gd").owl(ci, at, dir, fly, t, k):
		return
	var body := Color(0.52, 0.41, 0.34)
	var light := Color(0.88, 0.8, 0.68)
	var dark := Color(0.32, 0.24, 0.22)
	ci.draw_set_transform(at, 0.0, Vector2(k * dir, k))
	if fly > 0.0:
		var beat := sin(t * 15.0)
		for s: float in [-1.0, 1.0]:
			var tip := Vector2(s * 88.0, -18.0 - beat * 40.0)
			var mid := Vector2(s * 46.0, -26.0 - beat * 16.0)
			Ink.poly(ci, PackedVector2Array([Vector2(s * 10, -16), mid, tip, Vector2(s * 44.0, 8.0 - beat * 10.0), Vector2(s * 10, 12)]), body.darkened(0.12 if s < 0.0 else 0.0))
			for i in 4:
				var a := mid.lerp(tip, i / 4.0)
				Ink.line(ci, a, a + Vector2(s * 3.0, 24.0 - i * 3.0), dark, 3.0)
		for s: float in [-8.0, 8.0]:
			Ink.line(ci, Vector2(s, 20), Vector2(s * 1.4, 36), Color(0.85, 0.65, 0.3), 4.0)
	Ink.disc(ci, Vector2(0, 2), 24.0, body)
	Ink.disc(ci, Vector2(0, 14), 20.0, body)
	Ink.disc(ci, Vector2(3, 8), 16.0, light)
	for i in 3:
		for j in 2 + i % 2:
			Ink.disc(ci, Vector2(-6 + j * 9 - (i % 2) * 3, 2 + i * 7), 1.8, dark)
	if fly <= 0.0:
		Ink.poly(ci, PackedVector2Array([Vector2(-22, -8), Vector2(-9, -6), Vector2(-12, 32), Vector2(-24, 14)]), dark)
		for s: float in [-6.0, 6.0]:
			Ink.disc(ci, Vector2(s, 33), 4.0, Color(0.85, 0.65, 0.3))
	# Head: ears, face, eyes
	var head := Vector2(3, -26 + sin(t * 1.7) * 1.0)
	Ink.disc(ci, head, 19.0, body)
	for s: float in [-1.0, 1.0]:
		Ink.poly(ci, PackedVector2Array([head + Vector2(s * 5, -16), head + Vector2(s * 16, -10), head + Vector2(s * 18, -28)]), dark)
		Ink.disc(ci, head + Vector2(s * 8, 0), 9.5, light)
		Ink.disc(ci, head + Vector2(s * 8, 0), 6.2, Color(1.0, 0.72, 0.2))
		if fmod(t, 4.3) > 0.16:
			Ink.disc(ci, head + Vector2(s * 8 + 1, 0), 3.6, Color(0.08, 0.06, 0.1))
	Ink.poly(ci, PackedVector2Array([head + Vector2(-3, 5), head + Vector2(3, 5), head + Vector2(0, 13)]), Color(0.85, 0.65, 0.3))
	ci.draw_set_transform(Vector2.ZERO)
