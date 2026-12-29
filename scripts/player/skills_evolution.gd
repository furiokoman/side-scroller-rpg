extends "res://scripts/player/skills_links.gd"
## U: evolution / overdrive. Evolution modes when the Overdrive bar is full
## (several at once if fused), how long they last, how their masteries grow,
## and Sonnenform with its stages and power-up.
## What the other modes do is in skills_forms.gd.

## U: tap = transform (Sonnenform: first stage), hold from normal form =
## charge up through the unlocked stages and release on the one you want.
## While transformed: tap = next Sonnenform stage, hold = power down.
const U_HOLD := 0.3
const U_POWER_DOWN := 0.6


func _tick_ultimate(delta: float, can_act: bool) -> void:
	if player.is_clone:
		# Clones: U = their evolution right away (never Sonnenform, so no
		# scream / stages, and never Zwielicht, which is made of clones).
		if player.inp.is_action_just_pressed("ultimate") and can_act:
			_try_ultimate()
		return
	if powering_up():
		_tick_powerup(delta)
		return
	if player.inp.is_action_just_pressed("ultimate"):
		_u_open = true
		_u_held = 0.0
		if mode == "" and not "super_saiyan" in free_forms():
			# Other evolutions: transform right away.
			_u_open = false
			if can_act:
				_try_ultimate()
			return
	if not _u_open:
		return
	if player.inp.is_action_pressed("ultimate"):
		_u_held += delta
		if mode == "" and _u_held >= U_HOLD and can_act and _can_transform(true):
			# Charge up from normal form: the target stage climbs.
			_u_open = false
			_begin_powerup(1, true)
		elif mode != "" and _u_held >= U_POWER_DOWN:
			_u_open = false
			power_down()
		return
	# Released before the hold threshold: a tap.
	_u_open = false
	if not can_act:
		return
	if mode == "":
		if _can_transform(false):
			_begin_powerup(1, false)
	elif has_mode("super_saiyan"):
		if ssj_stage < _ssj_max():
			_begin_powerup(ssj_stage + 1, false)
		else:
			var msg := "Höchste Stufe" if _ssj_max() >= MasteryData.SSJ_STAGES.size() else \
				Lang.t("%s ab Meisterung %d") % [Lang.t(MasteryData.SSJ_STAGES[ssj_stage].short), MasteryData.SSJ_STAGE_LEVELS[ssj_stage]]
			GameFeel.text_popup(player.global_position + Vector2(0, -120), msg, Color(1.0, 0.9, 0.4))


func _ssj_max() -> int:
	return MasteryData.ssj_max_stage(GameState.prof_level("super_saiyan"))


## The parts of the chosen evolution that no seal holds back (SealData).
func free_forms() -> Array:
	return SkillData.evo_parts(player.my_evolution()).filter(func(m: String) -> bool: return not SealData.locked_form(m))


## Does the player know that U does nothing here?
func forms_shown_sealed() -> bool:
	return free_forms().is_empty() and SkillData.evo_parts(player.my_evolution()).any(func(m: String) -> bool: return SealData.shown(SealData.skill_of(m)))


func _can_transform(quiet: bool) -> bool:
	if player.my_evolution() == "":
		if not quiet:
			GameFeel.text_popup(player.global_position + Vector2(0, -110), "Noch keine Evolution", Color(1.0, 0.8, 0.4))
			Sfx.play("no", 1.0)
		return false
	if player.overdrive < 100.0:
		if not quiet:
			GameFeel.text_popup(player.global_position + Vector2(0, -110), "Overdrive nicht voll", Color(1.0, 0.8, 0.4))
		return false
	if free_forms().is_empty():
		if not quiet:
			for m: String in SkillData.evo_parts(player.my_evolution()):
				fizzle(SealData.skill_of(m))
		return false
	return charge_t < 0.0 and not beam_on


## Scream pitch per target stage (higher stage = a bit more strained).
static func _scream_pitch(stage: int) -> float:
	return minf(1.0 + 0.05 * (stage - 1), 1.2)


var _form_xp := {}          # evolution -> fraction of a mastery point

const SCREAM_RISE := 0.06   # pitch gained per second


## Sonnenform transformation: the player stands, screams and the aura
## flares; at the end the stage changes with a burst.
func _begin_powerup(target: int, charging: bool) -> void:
	powerup_t = 0.0
	powerup_target = target
	powerup_charging = charging
	_powerup_len = MasteryData.SSJ_STEP_TIME if mode != "" else MasteryData.SSJ_POWERUP_TIME
	_scream = Sfx.play("scream", _scream_pitch(target))
	player.charging = true
	player.invulnerable = true
	player.velocity.x = 0.0
	GameFeel.shake(4.0)


func _tick_powerup(delta: float) -> void:
	powerup_t += delta
	if _scream and not _scream.playing:
		# Still holding U after a full breath: scream again.
		_scream = Sfx.play("scream", _scream_pitch(powerup_target))
	elif _scream:
		# The voice climbs while the power rises.
		_scream.pitch_scale += SCREAM_RISE * delta
	GameFeel.shake(2.0 + 2.0 * powerup_target)
	if int(powerup_t * 30.0) % 3 == 0:
		# Dust and rocks pulled up around the feet.
		var p: Vector2 = player.global_position + Vector2(randf_range(-70, 70), -4)
		GameFeel.hit_spark(p, 0.6, Color(1.0, 0.9, 0.5, 0.8), 1.0)
	if powerup_charging:
		var reached := 1 + int(powerup_t / MasteryData.SSJ_CHARGE_PER_STAGE)
		var top := mini(reached, _ssj_max())
		if top > powerup_target:
			powerup_target = top
			GameFeel.text_popup(player.global_position + Vector2(0, -130), MasteryData.SSJ_STAGES[top - 1].short, Color(1.0, 0.9, 0.3))
			GameFeel.shake(10.0)
			GameInput.vibrate(60)
		if not player.inp.is_action_pressed("ultimate") and powerup_t >= 0.25:
			_finish_powerup()
		return
	if powerup_t >= _powerup_len:
		_finish_powerup()


func _finish_powerup() -> void:
	# The scream rings out over the burst.
	Sfx.fade_out(_scream, "scream", 0.8)
	_scream = null
	powerup_t = -1.0
	powerup_charging = false
	player.charging = false
	player.invulnerable = false
	if mode == "":
		_try_ultimate(powerup_target)
	else:
		_set_ssj_stage(powerup_target)


func _set_ssj_stage(stage: int) -> void:
	ssj_stage = clampi(stage, 1, MasteryData.SSJ_STAGES.size())
	var col: Color = SkillData.MODES.super_saiyan.color
	explode(player.global_position + Vector2(0, -44), 160.0 + 40.0 * ssj_stage, 14.0 * ssj_stage, col, 650.0)
	GameFeel.shake(10.0 + 4.0 * ssj_stage)
	GameFeel.hitstop(0.1)
	Sfx.play("aura", 0.9 + 0.1 * ssj_stage)
	GameInput.vibrate(120)
	player.refresh_stats()
	mode_started.emit(mode_name())


## Banner name of the active mode, with the Sonnenform stage.
func mode_name() -> String:
	var names := []
	for m: String in modes:
		if m == "super_saiyan" and ssj_stage > 0:
			names.append(MasteryData.SSJ_STAGES[ssj_stage - 1].name)
		else:
			names.append(SkillData.MODES[m].name)
	return " × ".join(names)


func _try_ultimate(ssj := 1) -> void:
	if mode != "" or not _can_transform(false):
		return
	modes = free_forms()
	if player.is_clone:
		modes.erase("super_saiyan")   # Marcel: Sonnenform doesn't power up clones
		modes.erase("dusk")
		if modes.is_empty():
			return
	mode = modes[0]
	ssj_stage = clampi(ssj, 1, _ssj_max()) if has_mode("super_saiyan") else 0
	var dur := 0.0
	var col := Color(0, 0, 0)
	for m: String in modes:
		dur = maxf(dur, MasteryData.evo_duration(evo_level(m)))
		col += SkillData.MODES[m].color / modes.size()
	mode_duration = dur
	mode_time = mode_duration
	# Activation burst (bigger for fused evolutions and higher Sonnenform stages)
	explode(player.global_position + Vector2(0, -44), 200.0 * (1.0 + 0.3 * (modes.size() - 1) + 0.2 * maxi(0, ssj_stage - 1)), 20.0 * modes.size(), col, 700.0)
	GameFeel.shake(14.0)
	GameFeel.hitstop(0.12)
	for m: String in modes:
		player.train(m, MasteryData.EVO_XP_TRANSFORM)
		if m == "super_saiyan" and not player.burns_out():
			player.energy = player.stats.max_energy
		_start_form(m)
	player.refresh_stats()
	Sfx.play("aura", 1.0)
	if not player.is_clone:
		GameInput.vibrate(150)
	mode_started.emit(mode_name())


## Ends the mode early (U held). What is left of the bar stays.
func power_down() -> void:
	if mode == "":
		return
	var left: float = player.overdrive
	_end_mode()
	player.overdrive = left
	GameFeel.text_popup(player.global_position + Vector2(0, -110), "Verwandlung beendet", Color(1.0, 0.9, 0.6))
	Sfx.play("dash", 0.7)


func _end_mode() -> void:
	var ended := modes
	mode = ""
	modes = []
	ssj_stage = 0
	player.overdrive = 0.0
	player.shield = 0.0
	player.refresh_stats()
	for m: String in ended:
		_end_form(m)
	mode_ended.emit()


func _tick_mode(delta: float) -> void:
	if mode == "":
		return
	# The masteries grow with every second spent transformed (more in higher
	# stages).
	for m: String in modes:
		var stage := ssj_stage if m == "super_saiyan" else form_stage(m)
		var xp: float = float(_form_xp.get(m, 0.0)) + delta * MasteryData.EVO_XP_PER_SEC * stage
		_form_xp[m] = xp - int(xp)
		if xp >= 1.0:
			player.train(m, int(xp))
	# Higher Sonnenform stages burn through the time faster.
	var drain := 1.0
	if has_mode("super_saiyan") and ssj_stage > 0:
		drain = float(MasteryData.SSJ_STAGES[ssj_stage - 1].drain)
		if player.energy >= player.stats.max_energy * 0.9 and GameState.linked("endless_day"):
			drain *= 0.75
		if ssj_stage <= 2 and GameState.has_perk("super_saiyan", "calm"):
			drain *= 0.7
		if GameState.has_perk("super_saiyan", "aura"):
			_ssj_aura_tick -= delta
			if _ssj_aura_tick <= 0.0:
				_ssj_aura_tick = 0.5
				var burn_dmg: float = 5.0 * ssj_stage * GameState.prof_mult("super_saiyan") * player.stat("damage_mult")
				for e in alive_enemies():
					if e.global_position.distance_to(player.global_position) < 140.0:
						e.take_hit(maxi(1, int(round(burn_dmg))), Vector2.ZERO, false)
	if GameState.has_perk("energy_mastery", "master"):
		drain *= 0.7
	mode_time -= delta * drain
	player.overdrive = 100.0 * clampf(mode_time / mode_duration, 0.0, 1.0)
	_tick_forms(delta)
	if mode_time <= 0.0:
		_end_mode()
