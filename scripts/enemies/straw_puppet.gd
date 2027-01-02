extends Enemy
## Straw puppet of the prologue: every skill works on it like on any enemy,
## but it never breaks. It falls over when its lesson is done (topple()).
##   heavy : only the Mahlstrom moves it
##   roof  : too far away for anything but the charged Sonnenlanze
##   rolls : on wheels, comes at the player (Wille der Wacht)

signal struck(puppet: Enemy)

const HOME_AFTER := 2.0
const ROLL_SPEED := 150.0

var kind := ""
var rolls := false
var toppled := false

var _home := 0.0
var _away_t := 0.0
var _bump_cd := 0.0
var _wobble := 0.0
var _wobble_v := 0.0
var _fall := 0.0


func _ready() -> void:
	setup("puppet", 1.0)
	if kind == "heavy":
		data = data.duplicate()
		data.size = Vector2(76, 128)
		data.weight = 2.4
	super._ready()
	_home = position.x


func level() -> int:
	return 1


func take_hit(amount: int, knockback: Vector2, crit: bool) -> void:
	if toppled:
		return
	if kind == "roof" and not player.skills.beam_on:
		if _type_popup <= 0.0:
			_type_popup = 0.6
			GameFeel.text_popup(global_position + Vector2(0, -data.size.y - 24), "ZU SCHWACH", Color(0.8, 0.85, 1.0))
		return
	_flash = 0.1
	wobble(signf(knockback.x) * (14.0 if crit else 8.0))
	# (Wille der Wacht "knocks out" with an absurd number: not worth showing.)
	if amount < 9000:
		GameFeel.damage_number(global_position + Vector2(randf_range(-12, 12), -data.size.y - 20), amount, crit)
	struck.emit(self)


func _die(_knockback: Vector2) -> void:
	hp = max_hp   # fire and bleeding don't count


func wobble(v: float) -> void:
	_wobble_v += v


func topple() -> void:
	if toppled:
		return
	toppled = true
	rolls = false
	_wobble = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	velocity = Vector2.ZERO
	Sfx.play("hit", 0.6)


func _think(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
	if rolls:
		var dx: float = player.global_position.x - global_position.x
		if absf(dx) > 30.0:
			facing = signf(dx)
			velocity.x = facing * ROLL_SPEED * (0.55 if slowed > 0.0 else 1.0)
		elif _bump_cd <= 0.0 and hurtbox_rect().intersects(player.hurtbox()):
			_bump_cd = 1.4
			wobble(facing * 8.0)
			player.take_hit(4, Vector2(facing * 180.0, -120.0))
		return
	# Pushed away: somebody has put it back when nobody pushes any more.
	_away_t = _away_t + delta if absf(global_position.x - _home) > 12.0 else 0.0
	if _away_t > HOME_AFTER:
		velocity.x = clampf((_home - global_position.x) * 3.0, -260.0, 260.0)


func _physics_process(delta: float) -> void:
	if toppled:
		_fall = minf(1.0, _fall + delta * 2.5)
		if not is_on_floor():
			velocity.y += GRAVITY * delta
			move_and_slide()
		queue_redraw()
		return
	super._physics_process(delta)
	_spawn_t = SPAWN_TIME   # stands here, doesn't step out of a rift
	_bump_cd -= delta
	_wobble_v += (-_wobble * 120.0 - _wobble_v * 10.0) * delta
	_wobble += _wobble_v * delta


func _draw() -> void:
	FotoLook.puppet(self)


func _wheels() -> bool:
	return kind == "wheels"
