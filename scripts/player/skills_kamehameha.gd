extends "res://scripts/player/skills_evolution.gd"
## Sonnenlanze: charging without a time limit, the light bolt on a tap, and
## the sustained beam with its mastery forms.

## How long the last lance was charged (real seconds).
var lance_seconds := 0.0


## Strength of the current charge (Leerenschnitt and Mahlstrom:
## SkillData.shot_power). Sonnenlanze: 0.35 at the start, 1.0 after one
## second, then keeps growing (+0.65 per second, no limit). Mastery makes
## the seconds count faster (MasteryData.kame_charge_rate).
func charge_power() -> float:
	if charge_t < 0.0:
		return 0.0
	if charge_skill in SkillData.CHARGED_SHOTS:
		return SkillData.shot_power(charge_amount)
	return 0.35 + 0.65 * charge_amount


## Sonnenlanze stage from mastery: 0 normal, 1 Super, 2 10×, 3 divine.
func kame_tier() -> int:
	return MasteryData.kame_tier(GameState.prof_level("kamehameha"))


## Sonnenlanze costs, already reduced by its mastery and by Energieniveau
## (so they go to _pay_amount with reduced = true).
func _kame_cost(key: String) -> float:
	return float(SkillData.SKILLS["kamehameha"][key]) * MasteryData.kame_cost_mult(GameState.prof_level("kamehameha")) * GameState.energy_cost_mult()


func _can_afford_beam() -> bool:
	return has_mode("super_saiyan") or player.energy >= _kame_cost("charge_cost")


func _ki_blast() -> void:
	if _pay_amount(_kame_cost("cost"), true):
		_fire("kamehameha", GameState.prof_mult("kamehameha"))
		_set_cooldown("kamehameha", SkillData.SKILLS["kamehameha"].cd)
		player.train("kamehameha", 1)


func _cancel_charge() -> void:
	charge_t = -1.0
	player.charging = false
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "Aufladen unterbrochen!", Color(1.0, 0.5, 0.4))
	Sfx.play("no", 0.8)


func _release_charge() -> void:
	if charge_skill in SkillData.CHARGED_SHOTS:
		_release_shot()
		return
	var t := charge_t
	var power := charge_power()
	lance_seconds = t
	charge_t = -1.0
	player.charging = false
	if t < SkillData.TAP_TIME or not _can_afford_beam():
		# Tap: quick light bolt (also when there's no energy for the beam).
		_ki_blast()
		return
	if not _pay_amount(_kame_cost("charge_cost"), true):
		return
	_start_beam(power)


## Leerenschnitt and Mahlstrom, see skills.gd.
func _release_shot() -> void:
	pass


func _beam_origin(f: float, a: float) -> Vector2:
	return player.global_position + Vector2(0, -48.0) + aim_dir(f, a) * 30.0


func _start_beam(power: float) -> void:
	var s: Dictionary = SkillData.SKILLS["kamehameha"]
	beam_on = true
	_beam_held = false
	_beam_left = float(s.short_beam)
	_beam_power = power
	_beam_tier = kame_tier()
	_beam_mult = GameState.prof_mult("kamehameha") * float(MasteryData.KAME_TIER_DAMAGE[_beam_tier])
	_beam_tick = BEAM_TICK
	_beam_net = 0.0
	_beam_hum = 0.3
	_beam_held_t = 0.0
	player.charging = true   # stand still while the beam runs
	player.state = player.State.NORMAL
	var f: float = player.facing
	aim = read_aim()
	var length := MasteryData.kame_length(_beam_tier, power)
	var height := MasteryData.kame_thickness(power)
	var origin := _beam_origin(f, aim)
	player.train("kamehameha", MasteryData.PROF_XP_SKILL + int(power))
	# Ignition: one heavy hit, then damage over time while it lasts.
	var burst := float(s.beam_burst) * power * _beam_mult
	hit_tag = "lance"
	_beam_hits(origin, f, aim, length, height, burst, 400.0)
	_beam_fx = _new_beam_fx()
	_update_beam_fx(_beam_fx, origin, f, aim, length, height)
	_send_beam(origin, f, aim, length, height, false)
	if GameState.has_perk("kamehameha", "twin"):
		# Opposite direction = other facing, mirrored elevation.
		var back := _beam_origin(-f, -aim)
		hit_tag = "lance_tick"
		_beam_hits(back, -f, -aim, length, height, burst * 0.5, 400.0)
		_beam_fx_back = _new_beam_fx()
		_update_beam_fx(_beam_fx_back, back, -f, -aim, length, height)
		_send_beam(back, -f, -aim, length, height, true)
	hit_tag = ""
	if GameState.has_perk("kamehameha", "blast"):
		explode(player.global_position + Vector2(0, -44), 170.0, 15.0 * GameState.prof_mult("kamehameha"), MasteryData.kame_colors(_beam_tier)[0], 800.0, true, ["kamehameha"])
	# Bigger charge = deeper, heavier sound and more shake.
	Sfx.play("beam", clampf(1.25 - 0.12 * power, 0.45, 1.25))
	if power >= 2.0 or _beam_tier >= 2:
		Sfx.play("explosion", clampf(1.0 - 0.08 * power, 0.5, 1.0))
	GameFeel.shake(minf(4.0 + 5.0 * power + 4.0 * _beam_tier, 22.0))
	if power >= 1.5:
		GameFeel.hitstop(minf(0.05 + 0.02 * power, 0.14))
	player.velocity -= aim_dir(f, aim) * minf(60.0 * power, 400.0) * Vector2(1.0, 0.5)


func _tick_beam(delta: float, can_act: bool) -> void:
	if not player.charging or not can_act:
		_end_beam()   # hit, dash, death, ...
		return
	var s: Dictionary = SkillData.SKILLS["kamehameha"]
	var pressed: bool = player.inp.is_action_pressed(_charge_action)
	if not _beam_held and pressed:
		# Second press (the key was up when the beam fired): keep it on.
		# Not just_pressed: a press during hitstop would be missed.
		_beam_held = true
	if _beam_held:
		if not pressed:
			_end_beam()
			return
		if not has_mode("super_saiyan"):
			if player.energy <= 0.0:
				GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Energie!", Color(0.5, 0.7, 1.0))
				_end_beam()
				return
			# Longer charged beams burn energy faster.
			var drain := (float(s.drain_base) + float(s.drain_per_power) * _beam_power) * MasteryData.kame_cost_mult(GameState.prof_level("kamehameha")) * GameState.energy_cost_mult()
			var used := minf(drain * delta, player.energy)
			player.energy -= used
			if not player.is_clone:
				GameState.spend_energy(used)
		_beam_held_t += delta
		if _beam_held_t >= 1.0:
			_beam_held_t -= 1.0
			player.train("kamehameha", 1)
	else:
		_beam_left -= delta
		if _beam_left <= 0.0:
			_end_beam()
			return
	var f: float = player.facing
	aim = read_aim()
	var length := MasteryData.kame_length(_beam_tier, _beam_power)
	var height := MasteryData.kame_thickness(_beam_power)
	var origin := _beam_origin(f, aim)
	_update_beam_fx(_beam_fx, origin, f, aim, length, height)
	var twin := is_instance_valid(_beam_fx_back)
	var back := _beam_origin(-f, -aim)
	if twin:
		_update_beam_fx(_beam_fx_back, back, -f, -aim, length, height)
	_along_beam(origin, aim_dir(f, aim), length, height, float(s.beam_dps) * _beam_power * _beam_mult, delta)
	_beam_tick -= delta
	if _beam_tick <= 0.0:
		_beam_tick += BEAM_TICK
		var dps := float(s.beam_dps) * _beam_power * _beam_mult
		# Nachglühen (mastery): enemies keep burning after the beam.
		var burn: float = dps * 0.2 * player.stat("damage_mult") if GameState.has_perk("kamehameha", "burn") else 0.0
		hit_tag = "lance_tick"
		_beam_hits(origin, f, aim, length, height, dps * BEAM_TICK, 120.0, burn)
		if twin:
			_beam_hits(back, -f, -aim, length, height, dps * BEAM_TICK * 0.5, 120.0, burn * 0.5)
		hit_tag = ""
	_beam_net -= delta
	if _beam_net <= 0.0:
		_beam_net = 0.12
		_send_beam(origin, f, aim, length, height, true)
		if twin:
			_send_beam(back, -f, -aim, length, height, true)
	_beam_hum -= delta
	if _beam_hum <= 0.0:
		_beam_hum = 0.3
		Sfx.play("charge", clampf(0.9 - 0.06 * _beam_power, 0.4, 0.9))
	if _beam_held and Engine.get_physics_frames() % 4 == 0:
		GameFeel.shake(minf(1.5 + _beam_power * 0.5, 6.0))


## A held beam lives in fx_root and only ends when told to. Whoever holds it
## leaves (a clone dies or is dismissed): let it go, or it stays forever.
func _exit_tree() -> void:
	for fx in [_beam_fx, _beam_fx_back]:
		if is_instance_valid(fx):
			fx.release()


func _end_beam() -> void:
	if not beam_on:
		return
	beam_on = false
	_beam_held = false
	player.charging = false
	for fx in [_beam_fx, _beam_fx_back]:
		if is_instance_valid(fx):
			fx.release()
	_beam_fx = null
	_beam_fx_back = null
	_set_cooldown("kamehameha", 1.0)


func _new_beam_fx() -> Node2D:
	var cols: Array = MasteryData.kame_colors(_beam_tier)
	var fx := BeamFx.new()
	fx.hold = true
	fx.set_meta("shooter", player.get_instance_id())
	fx.tier = _beam_tier
	fx.color = cols[0]
	fx.core = cols[1]
	GameFeel.fx_root.add_child(fx)
	return fx


func _update_beam_fx(fx: Node2D, origin: Vector2, f: float, a: float, length: float, height: float) -> void:
	if not is_instance_valid(fx):
		return
	fx.position = origin
	fx.facing = f
	fx.rotation = -a * f
	fx.length = length
	fx.height = height


## Partner sees the beam: a short-lived copy, refreshed while it lasts.
func _send_beam(origin: Vector2, f: float, a: float, length: float, height: float, quiet: bool) -> void:
	var cols: Array = MasteryData.kame_colors(_beam_tier)
	_send_fx({"k": "beam", "x": roundf(origin.x), "y": roundf(origin.y), "f": f, "len": roundf(length), "h": roundf(height),
		"c": (cols[0] as Color).to_html(false), "cc": (cols[1] as Color).to_html(false), "a": snappedf(a, 0.01),
		"t": _beam_tier, "l": 0.2 if quiet else BeamFx.LIFE, "q": quiet})
