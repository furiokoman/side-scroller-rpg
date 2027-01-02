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
	load("res://foto/enemy_look.gd").owl(ci, at, dir, fly, t, k)
