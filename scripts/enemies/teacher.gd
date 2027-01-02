extends Boss
## Vael in the prologue. As the teacher he only walks ahead, talks and shows
## things, and nothing can hurt him. For the last lesson he becomes a normal
## boss with a practice sword (start_fight); once he has taken enough he
## lowers it (`beaten`), he never dies.

signal beaten

const WALK_SPEED := 300.0
## One hit takes at most / at least this share of his bar, so the lesson has
## the same length for a beginner and for a save that plays it again.
const HIT_MAX := 0.05
const HIT_MIN := 0.022

var fighting := false
var goal_x := NAN
var bowing := false

var _swing_t := 0.0
var _ghost_t := 0.0
var _bow := 0.0


func _ready() -> void:
	def = PrologueData.VAEL
	display_name = def.name
	super._ready()
	remove_from_group("enemies")
	collision_layer = 0
	facing = 1.0


func level() -> int:
	return GameState.level + 1


func walk_to(x: float) -> void:
	goal_x = x


func walking() -> bool:
	return not is_nan(goal_x)


## Pose for showing a skill.
func swing() -> void:
	_swing_t = 0.45


func show_clones() -> void:
	_ghost_t = 1.8


func start_fight(bounds: Vector2) -> void:
	goal_x = NAN
	fighting = true
	arena = bounds
	_gy = MapGen.floor_at(global_position.x)
	hp = max_hp
	add_to_group("enemies")
	collision_layer = 1 << 2
	_set_ai(AI.IDLE)


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if fighting:
		super.take_hit(clampi(amount, ceili(max_hp * HIT_MIN), ceili(max_hp * HIT_MAX)), knockback, crit)


func _die(_knockback: Vector2) -> void:
	if not fighting:
		return
	fighting = false
	remove_from_group("enemies")
	collision_layer = 0
	velocity = Vector2.ZERO
	stunned = 0.0
	slowed = 0.0
	rooted = 0.0
	_push_t = 0.0
	_bleed_t = 0.0
	_burn_t = 0.0
	_markers.clear()
	hp = 1.0
	_set_ai(AI.IDLE)
	beaten.emit()


func _physics_process(delta: float) -> void:
	if fighting:
		super._physics_process(delta)
		return
	_anim += delta
	_flash = maxf(0.0, _flash - delta)
	_ghost_t = maxf(0.0, _ghost_t - delta)
	_bow = move_toward(_bow, 1.0 if bowing else 0.0, delta * 2.0)
	if _swing_t > 0.0:
		_swing_t -= delta
		ai = AI.ATTACK if _swing_t > 0.0 else AI.IDLE
	velocity = Vector2.ZERO
	if walking():
		var way := goal_x - global_position.x
		facing = signf(way) if absf(way) > 1.0 else facing
		velocity.x = facing * WALK_SPEED
		global_position.x = move_toward(global_position.x, goal_x, WALK_SPEED * delta)
		if absf(way) < 2.0:
			goal_x = NAN
	elif _swing_t > 0.0:
		facing = 1.0   # shows it to the puppets, not to the player
	elif is_instance_valid(player):
		facing = signf(player.global_position.x - global_position.x + 0.01)
	# Up a step before he reaches it, down after it; over a pit in one bound.
	var x := global_position.x
	var goal_y := minf(MapGen.floor_at(x), MapGen.floor_at(x + facing * 45.0)) if walking() else MapGen.floor_at(x)
	if not is_finite(MapGen.ground_at(x)):
		goal_y -= 70.0
	global_position.y = move_toward(global_position.y, goal_y, 900.0 * delta)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.25))
	Ink.disc(self, Vector2.ZERO, 26.0, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO)
	if _ghost_t > 0.0:
		for side: float in [-1.0, 1.0]:
			draw_set_transform(Vector2(side * minf(1.0, (1.8 - _ghost_t) * 4.0) * 70.0, 0))
			if not FotoLook.boss_ghost(self, Vector2(side * minf(1.0, (1.8 - _ghost_t) * 4.0) * 70.0, 0), 0.45 * minf(1.0, _ghost_t * 3.0)):
				BossArt.draw(self, facing, 0.0, false, 0.45 * minf(1.0, _ghost_t * 3.0))
		draw_set_transform(Vector2.ZERO)
	if _bow > 0.0:
		# Leans forward from the feet, they stay where they are.
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-0.34 * facing * _bow, 1.0 - 0.1 * _bow), Vector2.ZERO))
	super._draw()
	draw_set_transform(Vector2.ZERO)
