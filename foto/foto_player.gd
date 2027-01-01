extends "res://scripts/player/player.gd"
## The player of the photo test piece: the movement, combo and damage of the
## real game (player_body.gd), only the look is made of rendered pictures.

const Figure := preload("res://foto/figure.gd")
const Trail := preload("res://foto/trail.gd")

## Ground covered by one run cycle (two steps).
const STRIDE := 205.0

var fig := Figure.new("hero")
var _run := 0.0
var _shot_t := 99.0          # since a Leerenschnitt left
var _dead_t := 0.0
var _hurt_t := 0.0
var _was_charging := false
var _air := 0.0
var _land := 99.0
var trail: Node2D
var shade: Node2D


func _ready() -> void:
	super()
	shade = preload("res://foto/shade.gd").new()
	shade.who = self
	add_child(shade)
	trail = Trail.new()
	trail.who = self
	add_child(trail)
	# The sword shows the block; the drawn shield is only a hint here.
	guard.self_modulate.a = 0.2


func _physics_process(delta: float) -> void:
	super(delta)
	if delta <= 0.0:
		return
	_run += absf(velocity.x) * delta / STRIDE
	_shot_t += delta
	_hurt_t = _hurt_t + delta if state == State.HURT else 0.0
	_dead_t = _dead_t + delta if state == State.DEAD else 0.0
	if _was_charging and not charging and state == State.NORMAL:
		_shot_t = 0.0
	_was_charging = charging
	if is_on_floor():
		if _air > 0.25:
			_land = 0.0
			get_tree().call_group("foto_fx", "dust", global_position, 7)
		_air = 0.0
	else:
		_air += delta
	_land += delta


## Which picture: [animation, 0..1, loops].
func look() -> Array:
	if state == State.DEAD:
		return ["die", _dead_t / 0.9, false]
	if state == State.HURT:
		return ["hurt", _hurt_t / 0.28, false]
	if state == State.DASH:
		return ["dash", 0.0, false]
	if state == State.ATTACK:
		var m := _move()
		return ["atk%d" % (mini(_combo_index, 2) + 1), _attack_time / (m.startup + m.active + m.recovery), false]
	if guard and guard.active:
		return ["block", 0.0, false]
	if charging:
		return ["charge", _anim / 0.9, true]
	if _shot_t < 0.26:
		return ["atk1", 0.2 + 0.8 * _shot_t / 0.26, false]
	if not is_on_floor() and _air > 0.03:
		return ["jump", clampf(0.5 + velocity.y / 1300.0, 0.0, 0.99), false]
	if absf(velocity.x) > 30.0:
		return ["run", _run, true]
	return ["idle", _anim / 1.8, true]


func _draw() -> void:
	var col := Color.WHITE
	if _iframes > 0.0 and state != State.HURT and state != State.DEAD and not Settings.reduce_flashes:
		col.a = 0.62 + 0.3 * sin(_anim * 40.0)
	elif state == State.DASH:
		col = Color(0.86, 0.9, 1.15, 0.9)
	var l := look()
	fig.draw(self, l[0], l[1], facing < 0.0, col, l[2])


## The dash leaves copies of the real picture behind, not drawn figures.
func _spawn_afterimage() -> void:
	var g := Ghost.new()
	g.fig = fig
	g.flip = facing < 0.0
	g.position = global_position
	GameFeel.fx_root.add_child(g)


class Ghost extends Node2D:
	var fig: RefCounted
	var flip := false
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t > 0.2:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		fig.draw(self, "dash", 0.0, flip, Color(0.55, 0.62, 0.85, 0.3 * (1.0 - _t / 0.2)))
