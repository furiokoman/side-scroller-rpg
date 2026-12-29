extends "res://scripts/enemies/enemy_body.gd"
## The enemies of the stage stand on the map from the start, in groups
## (scripts/world/enemy_groups.gd). Asleep, they walk up and down a little
## until they notice a player. Awake, they fight on the stretch of ground they
## stand on (`arena`), and when the player is somewhere else they follow along
## the way of the map (MapGen `path`), over gaps, up ledges, through portals.
## On the way they take no part in physics, so they never get stuck.

## Speed on the way, and out of sight.
const RUN := [150.0, 260.0]
const RUN_FAR := 320.0
## A walker this far below the target can't jump to it.
const TOO_HIGH := 440.0
## Farther away it takes the way, also on open ground.
const TOO_FAR := 950.0

## Seen by the players from the start, but far from all of them: not there.
var dozing := false
## Too many fight already: it holds back.
var waiting := false
## The boss arena while it is locked and the enemy is in it, else empty.
var pen := Vector2.ZERO
## While the boss is fought: from here on it waits its turn (left and right).
var camp := Vector2.ZERO
## Where it stands while asleep, how far it strolls, and its point of the way.
var home := Vector2.ZERO
var stroll := 0.0
var way := -1
## > 0: seconds until it wakes, because its neighbour did.
var alarm := 0.0

var _stand := INF            # height of the ground it stood on last
var _reach := true           # the target is on the same stretch
var _look_t := randf() * 0.3
var _route: Array = []       # points of the way still to pass
var _last := -1              # the point it passed last
var _leg := -1               # the point it is running to
var _from := Vector2.ZERO
var _k := 0.0
var _runs := false
var _rest := 0.0
var _pace := randf_range(0.88, 1.12)
var _stuck_t := 0.0
var _stuck_x := 0.0
var _force := 0.0
var _gap := randf_range(560.0, 860.0)


func wake(hit := false) -> void:
	if awake or net_puppet or ai == AI.DEAD:
		return
	awake = true
	alarm = 0.0
	doze(false)
	_stand = home.y
	if ai == AI.IDLE:
		_set_ai(AI.CHASE)
	if hit:
		woke.emit(self)


## Back to sleep where it is (types that can't follow anybody).
func calm() -> void:
	awake = false
	home = global_position
	stroll = 0.0
	velocity = Vector2.ZERO
	_set_ai(AI.IDLE)


## Far from every player it costs nothing.
func doze(on: bool) -> void:
	if on == dozing:
		return
	dozing = on
	visible = not on
	set_physics_process(not on)
	collision_layer = 0 if on else 1 << 2
	if on:
		remove_from_group("enemies")
	else:
		add_to_group("enemies")


## Types that stay where they are.
func rooted_type() -> bool:
	return data.ai in ["turret", "grabber"]


func is_travelling() -> bool:
	return not _route.is_empty()


func is_buried() -> bool:
	return super.is_buried() and awake and _route.is_empty()


func _sleep(delta: float) -> bool:
	if awake:
		return false
	_anim += delta
	_spawn_t += delta
	_hp_bar = maxf(0.0, _hp_bar - delta)
	slowed = maxf(0.0, slowed - delta)
	if stunned > 0.0 or rooted > 0.0 or _burn_t > 0.0 or _bleed_t > 0.0:
		wake(true)
		return false
	if alarm > 0.0:
		alarm -= delta
		if alarm <= 0.0:
			wake()
			return false
	if _is_flyer():
		position = home + Vector2(sin(_anim * 0.7) * stroll, sin(_anim * 2.0) * 10.0)
	elif stroll > 0.0:
		# A few steps, a pause, back again.
		var t := fmod(_anim * 0.16 * _pace + _pace * 7.0, 1.0)
		var k := clampf(t * 4.0, 0.0, 1.0) if t < 0.5 else 1.0 - clampf((t - 0.5) * 4.0, 0.0, 1.0)
		var x := home.x + lerpf(-stroll, stroll, k)
		if absf(x - position.x) > 0.05:
			facing = signf(x - position.x)
		position.x = x
	if _in_picture():
		queue_redraw()
	return true


func _in_picture() -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam == null or absf(cam.get_screen_center_position().x - global_position.x) < 950.0


func _own_eye() -> float:
	return maxf(global_position.y, _stand if _stand < INF else -INF) - 10.0


# ---------------------------------------------------------------------------
# Awake
# ---------------------------------------------------------------------------

func _roam(delta: float) -> bool:
	if _leg < 0 and _route.is_empty() and is_on_floor():
		_stand = global_position.y
	if MapGen.fallen(global_position):
		global_position = MapGen.rescue(global_position) + Vector2(0, -2)
		velocity = Vector2.ZERO
		_stand = global_position.y
		_route.clear()
		_rest = 1.0
		_look_t = 0.0
	_rest = maxf(0.0, _rest - delta)
	_force = maxf(0.0, _force - delta)
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.3
		_survey()
	if stunned > 0.0 or _push_t > 0.0 or _lunge > 0.0 or _grab != null or not ai in [AI.IDLE, AI.CHASE] \
			or not is_instance_valid(player) or not player.is_alive():
		_stop()
		return false
	if waiting and _leg < 0 and (is_on_floor() or _is_flyer()) and _holds():
		_stop()
		velocity = Vector2.ZERO
		if pen != Vector2.ZERO:
			# Out of the way, to the edge of the boss's ground.
			var edge := pen.x + (_gap - 520.0) * 0.5 if global_position.x < (pen.x + pen.y) * 0.5 else pen.y - (_gap - 520.0) * 0.5
			var x := move_toward(global_position.x, edge, 240.0 * delta)
			velocity.x = (x - global_position.x) / delta
			global_position.x = x
		facing = signf(player.global_position.x - global_position.x) if player.global_position.x != global_position.x else facing
		if _in_picture():
			queue_redraw()
		return true
	if _reach and (_leg < 0 or (_runs and _k < 1.0)):
		_stop()
		return false
	if rooted_type() or rooted > 0.0 or _rest > 0.0 or (_leg < 0 and _route.is_empty() and not is_on_floor() and not _is_flyer()):
		return false
	return _travel(delta)


func _holds() -> bool:
	if camp != Vector2.ZERO:
		return global_position.x > camp.x - _gap * 0.5 and global_position.x < camp.y + _gap * 0.5 and absf(global_position.y) < 700.0
	return absf(player.global_position.x - global_position.x) < _gap and absf(player.global_position.y - global_position.y) < 500.0


func _stop() -> void:
	_route.clear()
	_leg = -1


## Where may it walk, and is the target there?
func _survey() -> void:
	if pen != Vector2.ZERO:
		arena = pen
		_reach = true
		return
	if _leg < 0 and not _is_flyer():
		# A leap to the side can end inside a step of the ground: up onto it.
		var top := MapGen.ground_at(global_position.x, global_position.y - 40.0)
		if top < global_position.y - 6.0 and top > global_position.y - 135.0:
			global_position.y = top - 1.0
	var at := Vector2(global_position.x, minf(_stand, global_position.y + 300.0) if _stand < INF else global_position.y)
	var here := MapGen.stretch(at)
	arena = Vector2(here.lo, here.hi) if not _is_flyer() else Vector2(-INF, INF)
	if not is_instance_valid(player):
		return
	_reach = _force <= 0.0 and _can_reach(here)
	# Something it can't walk past (sand, a closed way): around it.
	if absf(global_position.x - _stuck_x) > 14.0 or not _reach or ai != AI.CHASE or absf(player.global_position.x - global_position.x) < 260.0 or data.speed <= 0.0 or waiting:
		_stuck_x = global_position.x
		_stuck_t = 0.0
	else:
		_stuck_t += 0.3
		if _stuck_t > 1.4 and not data.has("keep_distance"):
			_stuck_t = 0.0
			_force = 2.0
			_reach = false
	if not _reach and not _route.is_empty():
		_plan(_route[0])


func _can_reach(here: Dictionary) -> bool:
	var t: Vector2 = player.global_position
	if _is_flyer():
		var mid := Vector2(0, -40)
		return t.distance_to(global_position) < 720.0 and not MapGen.covered(global_position + mid, t + mid)
	if absf(t.x - global_position.x) > TOO_FAR:
		return false
	var p := MapGen.piece_at(t.x, t.y - 40.0)
	if not p.is_empty() and here.pieces.any(func(g: Dictionary) -> bool: return is_same(g, p)):
		return t.x > here.lo - 5.0 and t.x < here.hi + 5.0 and t.y > _stand - TOO_HIGH
	return here.plat and t.x > here.lo - 90.0 and t.x < here.hi + 90.0 and absf(t.y - global_position.y) < 160.0


func _plan(from: int) -> void:
	_route = MapGen.route(from, MapGen.way_index(player.global_position, from))


## Along the way to the target. false = there is no nearer point.
func _travel(delta: float) -> bool:
	if _route.is_empty():
		var i := MapGen.way_index(global_position)
		_plan(i)
		if _route.size() < 2:
			_route.clear()
			return false
		# Not back to a point it is already past.
		var way_on: Vector2 = MapGen.current.path[_route[1]]
		if MapGen.runs(global_position, way_on) and not MapGen.leads_away(MapGen.current.path[i], way_on):
			_last = _route.pop_front()
	var goal: Vector2 = MapGen.current.path[_route[0]]
	var v := RUN_FAR
	if _in_picture():
		v = clampf(float(data.speed) * 1.25, RUN[0], RUN[1]) * _pace
		if slowed > 0.0:
			v *= 0.55
	if _leg != _route[0]:
		_leg = _route[0]
		_from = global_position
		_k = 0.0
		var door: Dictionary = MapGen.portal_between(MapGen.current.path[_last], goal) if _last >= 0 else {}
		if not door.is_empty():
			if not (door.has("open") if door.has("lock") else MapGen.leads_on(door)):
				_leg = -1
				velocity = Vector2.ZERO
				return true
			_k = 1.0
			GameFeel.hit_spark(goal + Vector2(0, -40), 0.0, Color(0.7, 0.5, 1.0), 1.4)
		_runs = not _is_flyer() and MapGen.runs(_from, goal)
	var air := Vector2(0, -90) if _is_flyer() else Vector2.ZERO
	var to := goal + air
	facing = signf(to.x - global_position.x) if absf(to.x - global_position.x) > 2.0 else facing
	var was := global_position
	if _runs and _k < 1.0:
		var x := move_toward(global_position.x, to.x, v * delta)
		var gy := MapGen.ground_at(x, global_position.y - 40.0)
		global_position = Vector2(x, gy if absf(gy - global_position.y) < 130.0 else lerpf(global_position.y, to.y, 0.2))
		if absf(x - to.x) < 2.0:
			_k = 1.0
	elif _k < 1.0:
		# In an arc over whatever lies between.
		var far := _from.distance_to(to)
		_k = minf(1.0, _k + delta * maxf(v, far * 0.8) / maxf(far, 90.0))
		var arc := 0.0 if _is_flyer() else 46.0 + maxf(0.0, _from.y - to.y) * 0.25 + minf(far, 400.0) * 0.12
		global_position = _from.lerp(to, _k) - Vector2(0, arc * 4.0 * _k * (1.0 - _k))
	velocity = ((global_position - was) / delta).limit_length(700.0)
	if _k >= 1.0:
		global_position = to
		_stand = goal.y
		_last = _route.pop_front()
		_leg = -1
		velocity = Vector2.ZERO
	if ai != AI.CHASE:
		_set_ai(AI.CHASE)
	_t = 0.0
	if _in_picture():
		queue_redraw()
	return true
