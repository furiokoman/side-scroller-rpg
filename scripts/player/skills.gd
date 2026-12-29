extends "res://scripts/player/skills_kamehameha.gd"
## SkillRunner: lives under the Player and handles the learned skills
## (one button each, see SkillData.SKILL_BUTTONS), the fusion cores, U =
## ultimate, plus passive effects that tick on their own. Numbers:
## SkillData.SKILLS. Every skill use trains its mastery, which raises its
## damage.
##
## This file reads the buttons and holds Leerenschnitt, Mahlstrom, Wille der Wacht, the
## shadow clones and the fusion cores. It is the top of six layers, see
## skills_base.gd for the map.

## Until then a held Leerenschnitt / Mahlstrom button does not stop the player.
const PLANT_TIME := 0.15
var _planted := false


func _physics_process(delta: float) -> void:
	if player.is_clone:
		GameFeel.quiet += 1
		_tick(delta)
		GameFeel.quiet -= 1
	else:
		_tick(delta)


func _tick(delta: float) -> void:
	if not player.is_alive():
		if not player.clones.is_empty():
			dismiss_clones()   # the player fell: the clones go with them
		charge_t = -1.0
		if beam_on:
			_end_beam()
		return
	if delta <= 0.0:
		return   # hitstop: frozen, keep charge / beam
	for k in cooldowns:
		cooldowns[k] = float(cooldowns[k]) - delta
	if not player.is_clone and player.inp.is_action_just_pressed("clones_dismiss") and not player.clones.is_empty():
		dismiss_clones()
	_check_seals()
	_tick_mode(delta)
	_tick_passives(delta)

	var can_act: bool = (player.state == player.State.NORMAL or player.state == player.State.ATTACK) \
		and not powering_up() and not (player.guard and (player.guard.active or player.guard.helpless()))
	# Charging (Sonnenlanze, Leerenschnitt, Mahlstrom): no time limit,
	# release the button to fire. Getting hit (player.charging cleared,
	# HURT state) breaks the charge without firing.
	if beam_on:
		_tick_beam(delta, can_act)
	elif charge_t >= 0.0:
		if (_planted and not player.charging) or player.state == player.State.HURT or player.state == player.State.DEAD:
			_cancel_charge()
		elif not player.inp.is_action_pressed(_charge_action) or not can_act:
			_release_charge()
		else:
			aim = read_aim()
			charge_t += delta
			charge_amount += delta * (MasteryData.kame_charge_rate(GameState.prof_level(charge_skill)) if charge_skill == "kamehameha" else 1.0)
			if not _planted and charge_t >= PLANT_TIME:
				_plant()
			_charge_sound -= delta
			if _charge_sound <= 0.0 and charge_t >= 0.25:
				# Rising hum: faster and higher the longer you charge.
				var pw := charge_power()
				_charge_sound = maxf(0.12, 0.3 - 0.02 * pw)
				Sfx.play("charge", minf(0.7 + 0.18 * pw, 3.0))
	elif can_act:
		for b: Array in SkillData.SKILL_BUTTONS:
			var action: String = b[0]
			var skill: String = b[1]
			if not player.inp.is_action_just_pressed(action):
				continue
			if not GameState.has_skill(skill):
				GameFeel.text_popup(player.global_position + Vector2(0, -110), "Noch nicht gelernt", Color(0.8, 0.8, 0.9))
				Sfx.play("no", 1.0)
				break
			if SealData.locked(skill):
				fizzle(skill)
				break
			if float(cooldowns.get(skill, 0.0)) > 0.0:
				break
			if skill == "clones":
				if player.is_clone:
					break   # clones don't summon clones
				if has_mode("dusk"):
					GameFeel.text_popup(player.global_position + Vector2(0, -110), "Die Klone sind schon in dir", Color(0.75, 0.73, 1.0))
					Sfx.play("no", 1.0)
					break
				if _live_clones() >= clone_limit():
					GameFeel.text_popup(player.global_position + Vector2(0, -110), "Alle Klone sind da", Color(0.9, 0.9, 1.0))
					Sfx.play("no", 1.0)
					break
			if skill == "kamehameha":
				if not _can_afford_beam():
					# Not enough energy for a beam: tap fires a light bolt right away.
					_ki_blast()
					break
				_start_charge(skill, action)
				_plant()
			elif skill in SkillData.CHARGED_SHOTS:
				if _can_afford_charged(skill):
					_start_charge(skill, action)
				else:
					_shoot(skill, 0.0)   # only enough for the small one (or not even that)
			else:
				_use(skill, skill)
			break
		for i in SkillData.FUSION_BUTTONS.size():
			if player.inp.is_action_just_pressed(SkillData.FUSION_BUTTONS[i]):
				_use_fusion(i)
	_tick_ultimate(delta, can_act)


var _seals_seen := -1

## Other attacks are sealed than before (SealData): what is going on with
## them ends.
func _check_seals() -> void:
	if _seals_seen == SealData.version():
		return
	_seals_seen = SealData.version()
	if SealData.locked("clones") and not player.clones.is_empty():
		dismiss_clones()
	if beam_on and SealData.locked("kamehameha"):
		_end_beam()
	if charge_t >= 0.0 and SealData.locked(charge_skill):
		_cancel_charge()
	if mode != "" and modes.any(SealData.locked_form):
		power_down()


func _start_charge(skill: String, action: String) -> void:
	charge_t = 0.0
	charge_amount = 0.0
	charge_skill = skill
	_charge_action = action
	_charge_sound = 0.0
	_planted = false
	aim = read_aim()


## From now on the player stands still for the charge. Leerenschnitt and
## Mahlstrom wait a moment with it: a tap must not stop a run.
func _plant() -> void:
	_planted = true
	player.charging = true
	player.state = player.State.NORMAL


func _can_afford_charged(skill: String) -> bool:
	return has_mode("super_saiyan") or player.energy >= float(SkillData.SKILLS[skill].charge_cost) * GameState.energy_cost_mult()


func _release_shot() -> void:
	var seconds := charge_amount
	charge_t = -1.0
	if _planted:
		player.charging = false
	_shoot(charge_skill, seconds)


## Leerenschnitt or Mahlstrom, held for `seconds`.
func _shoot(skill: String, seconds: float) -> void:
	var charged := seconds >= SkillData.TAP_TIME and _can_afford_charged(skill)
	if not _pay(SkillData.SKILLS[skill], "charge_cost" if charged else "cost"):
		return
	if not charged:
		seconds = 0.0
	var power := SkillData.shot_power(seconds)
	_set_cooldown(skill, SkillData.SKILLS[skill].cd * (0.7 if skill == "getsuga" and GameState.has_perk("getsuga", "quick") else 1.0))
	if player.state == player.State.ATTACK:
		player.state = player.State.NORMAL
	_fire(skill, GameState.prof_mult(skill), seconds)
	player.train(skill, MasteryData.PROF_XP_SKILL + int(power) if charged else 1)
	if power >= 2.0:
		GameFeel.hitstop(minf(0.03 + 0.01 * power, 0.1))


## `id` = what fires (fusions may upgrade it), `button_skill` = whose
## cooldown it uses (and whose proficiency it trains).
func _use(id: String, button_skill: String) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	if not _pay(s):
		return
	_set_cooldown(button_skill, s.cd)
	if button_skill == "clones" and not VersusData.on():
		cooldowns.clones = MasteryData.CLONE_COOLDOWN
		cooldown_max.clones = MasteryData.CLONE_COOLDOWN
	player.state = player.State.NORMAL
	_fire(id, GameState.prof_mult(button_skill))
	player.train(button_skill, MasteryData.PROF_XP_SKILL)


## Fusion slot i (keys 7 / 8): launches the fusion core (fusion_orb.gd).
func _use_fusion(i: int) -> void:
	var parts: Array = player.my_fusion(i)
	if parts.is_empty():
		GameFeel.text_popup(player.global_position + Vector2(0, -110), Lang.t("Keine Fusion auf %s") % SkillData.key_label(SkillData.FUSION_BUTTONS[i]), Color(0.8, 0.8, 0.9))
		Sfx.play("no", 1.0)
		return
	var sealed := parts.filter(SealData.locked)
	if not sealed.is_empty():
		for part: String in sealed:
			fizzle(part)
		return
	var key := "fusion_%d" % i
	if float(cooldowns.get(key, 0.0)) > 0.0:
		return
	if not _pay_amount(SkillData.fusion_energy(parts)):
		return
	_set_cooldown(key, SkillData.fusion_cooldown(parts))
	player.state = player.State.NORMAL
	# Proficiency: the average of the parts, and every part trains.
	var pm := 0.0
	for part: String in parts:
		pm += GameState.prof_mult(part)
		player.train(part, MasteryData.PROF_XP_SKILL)
	pm /= parts.size()
	var dmg := SkillData.fusion_damage(parts) * pm
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 40.0, -50.0)
	var speed := 760.0 if parts.has("getsuga") else 480.0
	_fusion_orb(parts, origin, Vector2(f * speed, 0), dmg, false)
	if parts.has("clones"):
		for dy in [-70.0, 34.0]:
			_fusion_orb(parts, origin + Vector2(-f * 20.0, dy), Vector2(f * speed * 0.9, 0), dmg * 0.45, true)
	if parts.has("haoshoku"):
		var center: Vector2 = player.global_position + Vector2(0, -44)
		core_hits += 1
		explode(center, 140.0, dmg * 0.3, SkillData.FUSION_TRAITS.haoshoku.color, 600.0, false, parts)
		core_hits -= 1
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if p.global_position.distance_to(center) < 220.0:
				p.reflect()
	player.velocity.x -= f * 120.0
	Sfx.play("aura", 1.0 + 0.1 * parts.size())
	GameFeel.text_popup(player.global_position + Vector2(0, -120), SkillData.FUSION_TITLES.get(parts.size(), "Kern"), SkillData.fusion_color(parts).lightened(0.4))
	GameFeel.shake(4.0 + parts.size())


func _fusion_orb(parts: Array, pos: Vector2, vel: Vector2, dmg: float, split: bool) -> void:
	var o := FusionOrb.new()
	o.player = player
	o.set_meta("shooter", player.get_instance_id())
	o.parts = parts
	o.position = pos
	o.velocity = vel
	o.damage = dmg
	o.split = split
	o.lifetime = 1.2 if parts.has("getsuga") else 1.5
	GameFeel.fx_root.add_child(o)
	_send_fx({"k": "orb", "parts": parts, "x": roundf(pos.x), "y": roundf(pos.y), "vx": roundf(vel.x), "sp": split, "l": o.lifetime})


## The effect of a skill, without paying for it. `mult` scales damage, `seconds`
## = how long a Leerenschnitt or Mahlstrom was held (damage and size).
func _fire(id: String, mult: float, seconds := 1.0) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	var f: float = player.facing
	match id:
		"getsuga":
			_fire_getsuga(s, mult, seconds)
		"rasengan":
			_fire_rasengan(s, mult, seconds)
		"kamehameha":
			Sfx.play("shot", 1.3)
			var a := read_aim()
			var o: Vector2 = player.global_position + Vector2(0, -48.0) + aim_dir(f, a) * 30.0
			var homing := GameState.has_perk("kamehameha", "homing")
			# Pfeilsalve: two weaker blasts fan out beside the main one.
			for spread: float in ([0.0, 0.14, -0.14] if GameState.has_perk("kamehameha", "salvo") else [0.0]):
				var p := _projectile("ki", o, aim_dir(f, a + spread) * 1000.0, s.damage * mult * (1.0 if spread == 0.0 else 0.5), false, 0.9)
				p.homing = homing
		"clones":
			_summon_clones()
		"haoshoku":
			_haoshoku()


## Leerenschnitt: aimable like the Sonnenlanze (up / down, with a
## direction = diagonal). Mastery makes the rift bigger and fly further and unlocks
## stronger forms (SkillData.getsuga_*); Schwarzglut turns it to embers.
func _fire_getsuga(s: Dictionary, mult: float, seconds := 1.0) -> void:
	var power := SkillData.shot_power(seconds)
	var f: float = player.facing
	var a := read_aim()
	var dir := aim_dir(f, a)
	var lvl := GameState.prof_level("getsuga")
	var tier := MasteryData.getsuga_tier(lvl)
	var bankai := has_mode("bankai")
	var size := _shot_scale(cut_size(), seconds)
	var reach := MasteryData.getsuga_range(lvl)
	var dmg := float(s.damage) * SkillData.charged_power(seconds) * float(MasteryData.GETSUGA_TIER_DAMAGE[tier])
	dmg = lerpf(SkillData.tap_damage(), dmg, SkillData.shot_blend(seconds)) * mult * _judge_mult()
	if bankai:
		reach *= float(MasteryData.GETSUGA_BANKAI.range)
		dmg *= float(MasteryData.GETSUGA_BANKAI.damage)
	var origin: Vector2 = player.global_position + Vector2(0, -48.0) + dir * 30.0
	_getsuga_wave(origin, dir, dmg, reach, size, tier, bankai, power)
	if GameState.has_perk("getsuga", "twin"):
		_second_getsuga(dir, dmg * 0.4, reach, size, tier, bankai, power)
	_after_cut(dir, dmg, power)
	Sfx.play("wave", maxf(0.45, 1.15 - 0.15 * power - 0.08 * tier - (0.12 if bankai else 0.0)))
	GameFeel.shake(minf(1.0 + 3.0 * power + 2.0 * tier + (2.0 if bankai else 0.0), 16.0))
	player.velocity -= dir * 80.0 * Vector2(1.0, 0.5)  # small recoil, away from the shot


## Size of a Leerenschnitt charged to x1.0.
func cut_size() -> float:
	var lvl := GameState.prof_level("getsuga")
	var size := MasteryData.getsuga_size(lvl) * float(MasteryData.GETSUGA_TIER_SIZE[MasteryData.getsuga_tier(lvl)])
	if has_mode("bankai"):
		size *= float(MasteryData.GETSUGA_BANKAI.size)
	return size * (VersusData.SLASH_SIZE if VersusData.on() else 1.0)


## Size of a Mahlstrom charged to x1.0.
func ball_size() -> float:
	var lvl := GameState.prof_level("rasengan")
	var size := MasteryData.ras_size(lvl) * float(MasteryData.RAS_TIER_SIZE[MasteryData.ras_tier(lvl)])
	for e: String in GameState.ras_elements():
		size *= 1.0 + float(SkillData.RAS_ELEMENTS[e].get("size", 0.0)) * GameState.ras_element_rank(e)
	return size


## What the charge makes of `base`, the size at x1.0. A tap is small and hardly
## grows with the mastery. In versus it stops growing at some point: one has to
## be able to jump over it.
func _shot_scale(base: float, seconds: float) -> float:
	var size := SkillData.shot_size(SkillData.charged_power(seconds))
	if VersusData.on():
		size = minf(size, VersusData.CHARGE_SIZE_MAX)
	return lerpf(SkillData.SHOT_TAP_SIZE * sqrt(base), base * size, SkillData.shot_blend(seconds))


## Size of the Leerenschnitt / Mahlstrom being charged right now.
func shot_preview() -> float:
	return _shot_scale(cut_size() if charge_skill == "getsuga" else ball_size(), charge_amount)


func _getsuga_wave(origin: Vector2, dir: Vector2, dmg: float, reach: float, size: float, tier: int, bankai: bool, power: float) -> void:
	var returns := GameState.has_perk("getsuga", "return")
	var p := _projectile("getsuga", origin, dir * MasteryData.GETSUGA_SPEED, dmg, true,
			MasteryData.GETSUGA_BASE_LIFE * reach, {"sc": snappedf(size, 0.01), "gt": tier, "bk": bankai, "rt": returns})
	p.size_scale = size
	p.power = power
	p.tier = tier
	p.bankai = bankai
	p.returns = returns
	p.deflects = GameState.has_perk("getsuga", "deflect")
	p.breaks_guard = GameState.has_perk("getsuga", "breaker")


## Doppelschnitt (mastery): a weaker rift follows the first one.
func _second_getsuga(dir: Vector2, dmg: float, reach: float, size: float, tier: int, bankai: bool, power: float) -> void:
	await get_tree().create_timer(0.16, false).timeout
	if player.is_alive():
		_getsuga_wave(player.global_position + Vector2(0, -48.0) + dir * 30.0, dir, dmg, reach, size, tier, bankai, power)


## Mahlstrom (rasengan_ball.gd): aimed like Leerenschnitt (up / down, with a
## direction = diagonal). Mastery: faster, further, bigger, end explosion, Großer Mahlstrom.
## The elements in it come from its mastery too.
func _fire_rasengan(s: Dictionary, mult: float, seconds := 1.0) -> void:
	var power := SkillData.shot_power(seconds)
	var charged := SkillData.charged_power(seconds)
	var blend := SkillData.shot_blend(seconds)
	var f: float = player.facing
	var dir := aim_dir(f, read_aim())
	var lvl := GameState.prof_level("rasengan")
	var tier := MasteryData.ras_tier(lvl)
	var elements: Array = GameState.ras_elements()
	var size := _shot_scale(ball_size(), seconds)
	var reach := MasteryData.ras_range(lvl)
	var dmg: float = float(s.damage) * charged * mult * float(MasteryData.RAS_TIER_DAMAGE[tier]) * player.stat("rasengan_damage")
	var tick: float = MasteryData.RAS_TICK / (1.0 + player.stat("rasengan_tick"))
	for e: String in elements:
		var r := GameState.ras_element_rank(e)
		var el: Dictionary = SkillData.RAS_ELEMENTS[e]
		dmg *= 1.0 + SkillData.RAS_ELEMENT_DAMAGE * r + float(el.get("damage", 0.0)) * r
		tick /= 1.0 + float(el.get("tick", 0.0)) * r
		reach *= 1.0 + float(el.get("range", 0.0)) * r
	if elements.size() >= 2 and GameState.has_perk("rasengan", "dual"):
		dmg *= 1.0 + SkillData.RAS_FUSION_BONUS   # Elementfusion
	# A tap: the damage of one light bolt, shared out over the hits of a flight.
	var flight := MasteryData.RAS_RANGE * reach / (MasteryData.RAS_SPEED * MasteryData.ras_speed(lvl))
	var tap_hit := SkillData.tap_damage() * mult * SkillData.SHOT_TAP_TICK / (flight + SkillData.SHOT_TAP_GRIND)
	dmg = lerpf(tap_hit, dmg, blend)
	tick = lerpf(SkillData.SHOT_TAP_TICK, tick, blend)
	var blast: float = float(s.explode_damage) * charged * float(MasteryData.RAS_TIER_DAMAGE[tier]) * player.stat("rasengan_damage") * (1.0 + player.stat("rasengan_finale"))
	blast = lerpf(SkillData.tap_damage() * SkillData.SHOT_TAP_BLAST, blast, blend) * mult
	var start: Vector2 = player.global_position + Vector2(0, -48.0) + dir * (30.0 + MasteryData.RAS_RADIUS * (size - 1.0) * 0.6)
	_rasengan_ball(start, dir, blast, 1.0, dmg, tick, size, reach, lvl, elements, power)
	if GameState.has_perk("rasengan", "twin"):
		# Zwillingsstrom: the second ball flies beside the first (above it when
		# thrown level).
		var side := dir.orthogonal()
		if side.y > 0.0:
			side = -side
		_rasengan_ball(start + side * MasteryData.RAS_RADIUS * size * 1.3, dir, blast, 0.6, dmg, tick, size, reach, lvl, elements, power)
	_after_ball(dir)
	Sfx.play("aura", maxf(0.6, 1.8 - 0.2 * power - 0.2 * tier))
	GameFeel.shake(minf(2.0 * power + 2.0 * tier, 14.0))
	player.velocity -= dir * 80.0 * Vector2(1.0, 0.5)  # small recoil


## One ball. `share` scales all its damage (second ball of Zwillingsstrom).
func _rasengan_ball(pos: Vector2, dir: Vector2, blast: float, share: float, dmg: float, tick: float,
		size: float, reach: float, lvl: int, elements: Array, power: float) -> void:
	var tier := MasteryData.ras_tier(lvl)
	var b := RasenganBall.new()
	b.player = player
	b.set_meta("shooter", player.get_instance_id())
	b.dir = dir
	b.position = pos
	b.speed = MasteryData.RAS_SPEED * MasteryData.ras_speed(lvl)
	b.range_px = MasteryData.RAS_RANGE * reach
	b.radius = MasteryData.RAS_RADIUS * size
	b.damage = dmg * share
	b.tick = tick
	b.power = power
	b.tier = tier
	b.elements = elements
	b.pull = GameState.has_perk("rasengan", "pull")
	b.explode_twice = GameState.has_perk("rasengan", "chain")
	b.stuns = GameState.linked("stun_whirl")
	b.roots = form_perk("sage", "roots")
	if lvl >= MasteryData.RAS_EXPLODE_LEVEL:
		var fin: float = 1.0 + player.stat("rasengan_finale")
		b.explode_damage = blast * share
		b.explode_radius = (minf(70.0, b.radius * 3.0) + b.radius) * fin
	GameFeel.fx_root.add_child(b)
	_send_fx({"k": "ras", "x": roundf(b.position.x), "y": roundf(b.position.y), "dx": snappedf(dir.x, 0.01), "dy": snappedf(dir.y, 0.01),
		"sp": roundf(b.speed), "rg": roundf(b.range_px), "r": roundf(b.radius), "el": elements, "tr": tier})


## Wille der Wacht (Aura-Schub + Lihins Wille): pressure wave around the player.
## No damage. What it does depends on the enemy's level against the player's
## level plus the Wille mastery (MasteryData.haki_edge): far weaker enemies are
## knocked out at once, equal ones stunned, far stronger ones don't care,
## with a linear transition in between. Bosses are never knocked out.
## echo = the weaker second wave (Nachbeben): trains nothing, no third wave.
func _haoshoku(echo := false) -> void:
	var center: Vector2 = player.global_position + Vector2(0, -44)
	var lvl := GameState.prof_level("haoshoku")
	var radius := MasteryData.haki_radius(lvl)
	var strength := 0.5 if echo else 1.0
	var hits := 0       # enemies in range
	var gripped := 0    # enemies that felt it
	var knocked := 0
	hit_tag = "haoshoku"
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if c.distance_to(center) > radius:
			continue
		hits += 1
		e._hp_bar = 2.5   # shows its level
		if e.wards_off(WILL, player.is_clone):
			e.ward_hit(WILL, player.is_clone)
			continue
		var popup_at: Vector2 = e.global_position + Vector2(0, -e.data.size.y - 46)
		var edge := MasteryData.haki_edge(GameState.level, lvl, e.level())
		var grip := MasteryData.haki_grip(edge) * strength
		if grip <= 0.0:
			if hits <= 4:
				GameFeel.text_popup(popup_at, "ZU STARK", Color(0.65, 0.68, 0.75))
			continue
		gripped += 1
		e.wear_ward(DefenseData.WEAR_SKILL, false)
		var boss: bool = e.type_key == "boss"
		var dir: float = signf(c.x - center.x) if c.x != center.x else player.facing
		var kb := Vector2(dir * (120.0 if boss else 520.0), -200.0)
		e.stunned = maxf(e.stunned, MasteryData.haki_stun(lvl, boss) * grip)
		if GameState.has_perk("haoshoku", "fear"):
			e.slowed = maxf(e.slowed, 3.0 * grip)
		if GameState.has_perk("haoshoku", "breaker"):
			e.guard_broken = maxf(e.guard_broken, 3.0 * grip)
			e.wear_ward(DefenseData.WEAR_BREAKER, false)
		if not boss and randf() < MasteryData.haki_ko_chance(edge) * strength:
			# Knocked out: enough to get through every damage reduction.
			knocked += 1
			e.take_hit(int(ceil(e.hp / 0.4)) + 1, kb, true)
			GameFeel.text_popup(popup_at, "AUSGESCHALTET", Color(1.0, 0.9, 0.6))
			continue
		e.shove(kb * grip)
		if hits <= 4:
			GameFeel.text_popup(popup_at, "BETÄUBT", Color(0.6, 0.92, 1.0))
	hit_tag = ""
	# Aura part: reflect enemy projectiles, short invulnerability.
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if p.global_position.distance_to(center) < radius + 40.0:
			p.reflect()
	player._iframes = maxf(player._iframes, 1.0 if GameState.has_perk("haoshoku", "ward") else 0.3)
	if GameState.has_perk("haoshoku", "drain"):
		player.add_energy(3.0 * gripped)
		player.add_overdrive(2.0 * gripped)
	if GameState.has_perk("haoshoku", "heal"):
		player.heal(player.stats.max_hp * 0.01 * mini(gripped, 10))
	if not echo:
		# Mastery grows faster the more enemies the wave catches.
		player.train("haoshoku", mini(hits, 6))
		_after_will()
		if GameState.has_perk("haoshoku", "echo"):
			get_tree().create_timer(0.5, false).timeout.connect(_haki_echo)
	var ring := RingFx.new()
	ring.position = center
	ring.radius = radius
	ring.color = Color(0.55, 0.9, 0.95)
	ring.thick = true
	GameFeel.fx_root.add_child(ring)
	_send_fx({"k": "ring", "x": roundf(center.x), "y": roundf(center.y), "r": roundf(radius), "c": "8ce6f2", "th": true})
	var inner := RingFx.new()
	inner.position = center
	inner.radius = radius * 0.45
	inner.color = Color(1.0, 0.85, 0.3)
	GameFeel.fx_root.add_child(inner)
	GameFeel.shake(8.0 + minf(lvl * 0.3, 8.0))
	GameFeel.hitstop(0.08 if knocked > 0 else 0.05)
	Sfx.play("aura", 0.6)


func _haki_echo() -> void:
	if player.is_alive():
		_haoshoku(true)


# ---------------------------------------------------------------------------
# Schattenwacht: clones are full copies of the player (player.tscn),
# steered by clone_brain.gd. They stay until they die, run out of energy
# (MasteryData.CLONE_TIME_*) or are dismissed (clones_dismiss). Count,
# strength, abilities and smarts come from the clone mastery
# (MasteryData.clone_*).
# ---------------------------------------------------------------------------

func clone_limit() -> int:
	return VersusData.clone_count() if VersusData.on() else MasteryData.clone_count(GameState.prof_level("clones"))


func _live_clones() -> int:
	var live := []
	for c in player.clones:
		if is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_alive():
			live.append(c)
	player.clones = live
	return live.size()


## Tops the squad up to the mastery's clone count.
func _summon_clones() -> void:
	var n := clone_limit() - _live_clones()
	if n <= 0:
		return
	Sfx.play("dash", 1.4)
	for i in n:
		_spawn_clone()


func _spawn_clone() -> void:
	var c: Node = load(PLAYER_SCENE).instantiate()
	c.is_clone = true
	c.clone_owner = player
	c.fighter = player.fighter
	c.setup = player.setup
	c.clone_power = MasteryData.clone_power(GameState.clone_level())
	_next_clone_id += 1
	c.clone_id = _next_clone_id
	var brain := CloneBrain.new()
	brain.name = "Brain"
	c.add_child(brain)
	c.inp = brain.vin
	c.facing = player.facing
	var k: int = player.clones.size()
	var side := -1.0 if k % 2 == 0 else 1.0
	c.position = player.global_position + Vector2(side * player.facing * (45.0 + 25.0 * (k / 2)), -2.0)
	player.get_parent().add_child(c)
	player.clones.append(c)
	if VersusData.on():
		Versus.match_node.add_guard(c)
	GameFeel.hit_spark(c.global_position + Vector2(0, -44), 0.0, Color(1, 1, 1, 0.85), 1.8)


## All clones go up in smoke (the dismiss key, or the player fell).
func dismiss_clones() -> void:
	for c in player.clones.duplicate():
		if is_instance_valid(c):
			c.vanish()
	player.clones = []
