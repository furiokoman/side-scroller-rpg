extends CharacterBody2D
## Training dummy: takes hits, flashes, gets knocked back, respawns when broken.
## It is the placeholder target for step 1; real enemies (melee, ranged, tank,
## boss) come in step 2 and will share the same take_hit() interface.

signal died(dummy: Node)

@export var max_hp := 300
@export var respawn_time := 1.5
## Heavier dummies fly less far (knockback is divided by this).
@export var weight := 1.0

const GRAVITY := 2000.0
const GROUND_FRICTION := 1800.0

var hp := 0
var _flash := 0.0
var _wobble := 0.0
var _wobble_vel := 0.0
var _hp_bar_shown := 0.0
var _dead := false
var _spawn_pos := Vector2.ZERO


func _ready() -> void:
	add_to_group("enemies")
	hp = max_hp
	_spawn_pos = global_position


## Shared damage interface: every enemy implements this.
func take_hit(damage: int, knockback: Vector2, crit: bool) -> void:
	if _dead:
		return
	hp -= damage
	_flash = 0.12
	_hp_bar_shown = 2.0
	velocity = knockback / weight
	_wobble_vel += signf(knockback.x) * (14.0 if crit else 8.0)
	GameFeel.damage_number(global_position + Vector2(randf_range(-10, 10), -110), damage, crit)
	if hp <= 0:
		_break()


func _break() -> void:
	_dead = true
	died.emit(self)
	GameFeel.shake(6.0)
	for i in 3:
		GameFeel.hit_spark(global_position + Vector2(randf_range(-20, 20), randf_range(-80, -10)),
			[-1.0, 1.0].pick_random(), Color(1.0, 0.6, 0.3), 1.5)
	visible = false
	collision_layer = 0
	await get_tree().create_timer(respawn_time).timeout
	hp = max_hp
	global_position = _spawn_pos
	velocity = Vector2.ZERO
	collision_layer = 1 << 2
	visible = true
	_dead = false
	_flash = 0.2


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _dead:
		return
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.x = move_toward(velocity.x, 0.0, GROUND_FRICTION * delta)
	move_and_slide()

	# Spring wobble so hits look like they land on something soft.
	_wobble_vel += (-_wobble * 120.0 - _wobble_vel * 10.0) * delta
	_wobble += _wobble_vel * delta
	_flash = maxf(0.0, _flash - delta)
	_hp_bar_shown = maxf(0.0, _hp_bar_shown - delta)
	queue_redraw()


func _draw() -> void:
	var white := _flash > 0.0
	var wood := Color(0.62, 0.42, 0.25) if not white else Color.WHITE
	var straw := Color(0.9, 0.78, 0.4) if not white else Color.WHITE
	var rope := Color(0.5, 0.3, 0.2) if not white else Color.WHITE

	# Base
	draw_rect(Rect2(-18, -6, 36, 6), Color(0.3, 0.2, 0.12))
	# Body tilts with the wobble around its base
	draw_set_transform(Vector2.ZERO, deg_to_rad(clampf(_wobble, -35, 35)), Vector2(_weight_scale(), 1.0))
	draw_line(Vector2(0, -6), Vector2(0, -30), wood, 8.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20, -30), Vector2(20, -30), Vector2(22, -78), Vector2(-22, -78),
	]), straw)
	draw_line(Vector2(-21, -45), Vector2(21, -45), rope, 3.0)
	draw_line(Vector2(-22, -66), Vector2(22, -66), rope, 3.0)
	draw_line(Vector2(-36, -70), Vector2(36, -70), wood, 6.0)  # arms
	draw_circle(Vector2(0, -94), 16.0, straw)
	# Target face
	draw_arc(Vector2(0, -94), 9.0, 0, TAU, 16, Color(0.8, 0.15, 0.15) if not white else Color.WHITE, 2.5)
	draw_circle(Vector2(0, -94), 3.0, Color(0.8, 0.15, 0.15) if not white else Color.WHITE)
	draw_set_transform(Vector2.ZERO)

	# HP bar (only shortly after being hit)
	if _hp_bar_shown > 0.0:
		var a := clampf(_hp_bar_shown, 0.0, 1.0)
		var w := 60.0
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		draw_rect(Rect2(-w / 2 - 2, -128, w + 4, 9), Color(0, 0, 0, 0.7 * a))
		draw_rect(Rect2(-w / 2, -126, w * ratio, 5), Color(0.95, 0.3, 0.3, a))


func _weight_scale() -> float:
	return clampf(weight, 1.0, 1.6)
