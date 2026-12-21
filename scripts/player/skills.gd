extends Node
## SkillRunner: lives under the Player and handles the learned skills
## (one button each, see SkillData.SKILL_BUTTONS), free skill fusions
## (keys 7 / 8), U = ultimate (evolution mode(s) when the Overdrive bar is
## full, two at once if fused), plus passive effects that tick on their own
## (Reiatsu pressure, Super-Gear). Numbers: SkillData.SKILLS.
## Every skill use trains its proficiency, which raises its damage.

signal mode_started(mode_name: String)
signal mode_ended

const PlayerProjectile := preload("res://scripts/player/player_projectile.gd")
const Clone := preload("res://scripts/player/clone.gd")
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const BeamFx := preload("res://scripts/fx/beam_fx.gd")
const FusionOrb := preload("res://scripts/player/fusion_orb.gd")

var player  # the Player (untyped: we use its script API)

## Active evolution mode ("" = none) and its remaining time. With a fused
## evolution `modes` holds both parts and `mode` is the first one.
var mode := ""
var modes: Array = []
var mode_time := 0.0
var mode_duration := 1.0

## skill id -> remaining cooldown / full cooldown
var cooldowns := {}
var cooldown_max := {}
var charge_t := -1.0          # >= 0 while charging a Kamehameha
var _charge_action := ""

var _aura_tick := 0.0
var _gear_tick := 0.0
var _sage_clone: Node2D
var _sage_tick := 0.0
var _shield_tick := 0.0
var _ssj_hits := 0


func _ready() -> void:
	player = get_parent()


## Extra stat value from the active evolution mode(s).
func mode_bonus(key: String) -> float:
	var v := 0.0
	for m: String in modes:
		v += float(SkillData.MODES[m].stats.get(key, 0.0))
	return v


func has_mode(m: String) -> bool:
	return m in modes


## 0..1, 1 = ready (for HUD / touch buttons).
func ready_ratio(skill: String) -> float:
	var cd: float = cooldowns.get(skill, 0.0)
	if cd <= 0.0:
		return 1.0
	return 1.0 - clampf(cd / maxf(float(cooldown_max.get(skill, 1.0)), 0.01), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not player.is_alive():
		charge_t = -1.0
		return
	for k in cooldowns:
		cooldowns[k] = float(cooldowns[k]) - delta
	_tick_mode(delta)
	_tick_passives(delta)

	var can_act: bool = player.state == player.State.NORMAL or player.state == player.State.ATTACK
	# Kamehameha charging: release the button to fire.
	if charge_t >= 0.0:
		charge_t += delta
		if not Input.is_action_pressed(_charge_action) or not can_act:
			_release_kamehameha()
	elif can_act:
		for b: Array in SkillData.SKILL_BUTTONS:
			var action: String = b[0]
			var skill: String = b[1]
			if not Input.is_action_just_pressed(action):
				continue
			if not GameState.has_skill(skill):
				GameFeel.text_popup(player.global_position + Vector2(0, -110), "Noch nicht gelernt", Color(0.8, 0.8, 0.9))
				Sfx.play("no", 1.0)
				break
			if float(cooldowns.get(skill, 0.0)) > 0.0:
				break
			if skill == "kamehameha":
				charge_t = 0.0
				_charge_action = action
				player.charging = true
				player.state = player.State.NORMAL
			else:
				_use(GameState.effective_skill(skill), skill)
			break
		for i in SkillData.FUSION_BUTTONS.size():
			if Input.is_action_just_pressed(SkillData.FUSION_BUTTONS[i][0]):
				_use_fusion(i)
	if Input.is_action_just_pressed("ultimate") and can_act:
		_try_ultimate()


# ---------------------------------------------------------------------------
# Skills
# ---------------------------------------------------------------------------

func _pay(skill: Dictionary, cost_key := "cost") -> bool:
	return _pay_amount(float(skill[cost_key]))


func _pay_amount(cost: float) -> bool:
	if has_mode("super_saiyan"):
		return true   # infinite ki
	if player.energy < cost:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Energie!", Color(0.5, 0.7, 1.0))
		Sfx.play("no", 1.0)
		return false
	player.energy -= cost
	return true


func _set_cooldown(skill: String, base: float) -> void:
	var cd := base * (1.0 - clampf(player.stat("cooldown_reduction"), 0.0, 0.6))
	cooldowns[skill] = cd
	cooldown_max[skill] = cd


## `id` = what fires (fusions may upgrade it), `button_skill` = whose
## cooldown it uses (and whose proficiency it trains).
func _use(id: String, button_skill: String) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	if not _pay(s):
		return
	_set_cooldown(button_skill, s.cd)
	player.state = player.State.NORMAL
	_fire(id, GameState.prof_mult(button_skill))
	GameState.add_prof(button_skill, SkillData.PROF_XP_SKILL)


## Fusion slot i (keys 7 / 8): launches the fusion core (fusion_orb.gd).
func _use_fusion(i: int) -> void:
	if i >= GameState.skill_fusions.size():
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Fusion auf %s" % SkillData.FUSION_BUTTONS[i][1], Color(0.8, 0.8, 0.9))
		Sfx.play("no", 1.0)
		return
	var key := "fusion_%d" % i
	if float(cooldowns.get(key, 0.0)) > 0.0:
		return
	var parts: Array = GameState.skill_fusions[i]
	if not _pay_amount(SkillData.fusion_energy(parts)):
		return
	_set_cooldown(key, SkillData.fusion_cooldown(parts))
	player.state = player.State.NORMAL
	# Proficiency: the average of the parts, and every part trains.
	var pm := 0.0
	for part: String in parts:
		pm += GameState.prof_mult(part)
		GameState.add_prof(part, SkillData.PROF_XP_SKILL)
	pm /= parts.size()
	var dmg := SkillData.fusion_damage(parts) * pm
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 40.0, -50.0)
	var speed := 760.0 if parts.has("getsuga") else 480.0
	_fusion_orb(parts, origin, Vector2(f * speed, 0), dmg, false)
	if parts.has("clones"):
		for dy in [-70.0, 34.0]:
			_fusion_orb(parts, origin + Vector2(-f * 20.0, dy), Vector2(f * speed * 0.9, 0), dmg * 0.45, true)
	if parts.has("aura_burst"):
		var center: Vector2 = player.global_position + Vector2(0, -44)
		explode(center, 140.0, dmg * 0.3, SkillData.FUSION_TRAITS.aura_burst.color, 600.0)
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
	o.parts = parts
	o.position = pos
	o.velocity = vel
	o.damage = dmg
	o.split = split
	o.lifetime = 1.2 if parts.has("getsuga") else 1.5
	GameFeel.fx_root.add_child(o)


## Beam from any point (used by fusion cores).
func beam_at(origin: Vector2, f: float, length: float, height: float, dmg: float, color: Color, core: Color) -> void:
	_beam(origin, f, length, height, dmg, color, core)


## The effect of a skill, without paying for it. `mult` scales damage.
func _fire(id: String, mult: float) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 30.0, -48.0)
	var center: Vector2 = player.global_position + Vector2(0, -44)
	match id:
		"getsuga":
			Sfx.play("wave")
			_projectile("getsuga", origin, Vector2(f * 820.0, 0), s.damage * mult, true, 1.1)
			GameFeel.shake(4.0)
		"rasengan":
			Sfx.play("aura", 1.6)
			var p := _projectile("rasengan", origin, Vector2(f * 420.0, 0), s.damage * mult, true, 0.9)
			p.explode_damage = s.explode_damage * mult
			p.tick_rate = 0.09
		"getsuga_kamehameha":
			_beam(origin, f, 1100.0, 110.0, s.damage * mult, Color(0.15, 0.6, 1.0), Color(0.6, 0.0, 0.1))
			GameFeel.shake(12.0)
			GameFeel.hitstop(0.06)
		"kamehameha":
			Sfx.play("shot", 1.3)
			_projectile("ki", origin, Vector2(f * 1000.0, 0), s.damage * mult, false, 0.9)
		"aura_burst":
			explode(center, s.radius, s.damage * mult, Color(1.0, 0.85, 0.3), 650.0)
			player._iframes = maxf(player._iframes, 0.3)
			# Zanzoken: reflect enemy projectiles nearby
			for p in get_tree().get_nodes_in_group("enemy_projectiles"):
				if p.global_position.distance_to(center) < s.radius * player.stat("explosion_mult") + 60.0:
					p.reflect()
		"clones":
			Sfx.play("dash", 1.4)
			var n := int(player.stat("clone_count"))
			for i in n:
				var c = _spawn_clone(s.duration, (i - (n - 1) * 0.5) * 60.0)
				c.damage = float(s.damage) * mult
		"haoshoku":
			_haoshoku(s, mult)
	if id in ["getsuga", "rasengan", "getsuga_kamehameha"]:
		player.velocity.x -= f * 80.0  # small recoil


func _release_kamehameha() -> void:
	var s: Dictionary = SkillData.SKILLS["kamehameha"]
	var t := charge_t
	charge_t = -1.0
	player.charging = false
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 30.0, -48.0)
	# Not enough energy for the beam: fire the quick blast instead of
	# wasting the charge.
	var pm := GameState.prof_mult("kamehameha")
	var can_beam: bool = player.energy >= float(s.charge_cost) or has_mode("super_saiyan")
	if t < 0.25 or not can_beam:
		# Tap: quick ki blast
		if _pay(s):
			_fire("kamehameha", pm)
			_set_cooldown("kamehameha", s.cd)
			GameState.add_prof("kamehameha", 1)
		return
	if not _pay(s, "charge_cost"):
		return
	var k := clampf(t / float(s.charge_time), 0.25, 1.0)
	GameState.add_prof("kamehameha", SkillData.PROF_XP_SKILL)
	_beam(origin, f, 900.0, 40.0 + 40.0 * k, s.beam_damage * k * pm, Color(0.4, 0.8, 1.0), Color(1, 1, 1))
	GameFeel.shake(4.0 + 8.0 * k)
	_set_cooldown("kamehameha", 1.0)


func _projectile(style: String, pos: Vector2, vel: Vector2, dmg: float, pierce: bool, life: float) -> Node2D:
	var p := PlayerProjectile.new()
	p.style = style
	p.position = pos
	p.velocity = vel
	p.damage = dmg
	p.pierce = pierce
	p.lifetime = life
	p.player = player
	GameFeel.fx_root.add_child(p)
	return p


## Instant long beam in front of the player.
func _beam(origin: Vector2, f: float, length: float, height: float, dmg: float, color: Color, core: Color) -> void:
	var rect := Rect2(origin + Vector2(0.0 if f > 0 else -length, -height * 0.5), Vector2(length, height))
	for e in alive_enemies():
		if rect.intersects(e.hurtbox_rect()):
			player.deal_damage(e, dmg, Vector2(f * 400.0, -150.0), "skill")
	Sfx.play("beam")
	var fx := BeamFx.new()
	fx.position = origin
	fx.facing = f
	fx.length = length
	fx.height = height
	fx.color = color
	fx.core = core
	GameFeel.fx_root.add_child(fx)


## Area damage around `center`, pushing enemies outward. Radius scales with
## the "explosion_mult" stat.
func explode(center: Vector2, radius: float, dmg: float, color: Color, push := 450.0) -> void:
	var r: float = radius * player.stat("explosion_mult")
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if c.distance_to(center) <= r + 20.0:
			var dir: float = signf(c.x - center.x) if c.x != center.x else player.facing
			player.deal_damage(e, dmg, Vector2(dir * push, -220.0), "skill")
	Sfx.play("explosion")
	var ring := RingFx.new()
	ring.position = center
	ring.radius = r
	ring.color = color
	GameFeel.fx_root.add_child(ring)
	GameFeel.shake(5.0)


func _haoshoku(s: Dictionary, mult := 1.0) -> void:
	var center: Vector2 = player.global_position + Vector2(0, -44)
	for e in alive_enemies():
		if e.global_position.distance_to(center) > float(s.radius):
			continue
		var weak: bool = e.hp < e.max_hp * 0.4
		var stun: float = s.stun * (1.6 if weak else 1.0)
		if e.type_key == "boss":
			stun = 0.6
		e.stunned = maxf(e.stunned, stun)
		player.deal_damage(e, s.damage * mult, Vector2.ZERO, "skill")
		GameFeel.text_popup(e.global_position + Vector2(0, -e.data.size.y - 30), "BETÄUBT", Color(0.8, 0.5, 1.0))
	var ring := RingFx.new()
	ring.position = center
	ring.radius = float(s.radius)
	ring.color = Color(0.5, 0.1, 0.7)
	ring.thick = true
	GameFeel.fx_root.add_child(ring)
	GameFeel.shake(10.0)
	GameFeel.hitstop(0.08)
	Sfx.play("aura", 0.6)


func _spawn_clone(duration: float, offset: float) -> Node2D:
	var c := Clone.new()
	c.player = player
	c.lifetime = duration
	c.position = player.global_position + Vector2(offset, 0)
	c.facing = player.facing
	player.get_parent().add_child(c)
	GameFeel.hit_spark(c.position + Vector2(0, -40), 1.0, Color(1, 1, 1, 0.8), 1.5)
	return c


# ---------------------------------------------------------------------------
# U: evolution / overdrive
# ---------------------------------------------------------------------------

func _try_ultimate() -> void:
	if mode != "":
		return
	if player.overdrive < 100.0:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Overdrive nicht voll", Color(1.0, 0.8, 0.4))
		return
	modes = SkillData.evo_parts(GameState.evolution)
	mode = modes[0]
	var dur := 0.0
	var col := Color(0, 0, 0)
	for m: String in modes:
		dur = maxf(dur, float(SkillData.MODES[m].duration))
		col += SkillData.MODES[m].color / modes.size()
	mode_duration = dur
	mode_time = mode_duration
	# Activation burst (bigger for fused evolutions)
	explode(player.global_position + Vector2(0, -44), 200.0 * (1.0 + 0.3 * (modes.size() - 1)), 20.0 * modes.size(), col, 700.0)
	GameFeel.shake(14.0)
	GameFeel.hitstop(0.12)
	for m: String in modes:
		match m:
			"gear":
				player.shield = 60.0
			"sage":
				_sage_clone = _spawn_clone(mode_duration, -50.0)
			"super_saiyan":
				player.energy = player.stats.max_energy
			"overdrive":
				player.heal(20.0)
	_ssj_hits = 0
	player.refresh_stats()
	Sfx.play("aura", 1.0)
	GameInput.vibrate(150)
	mode_started.emit(SkillData.evo_name(GameState.evolution))


func _tick_mode(delta: float) -> void:
	if mode == "":
		return
	mode_time -= delta
	player.overdrive = 100.0 * clampf(mode_time / mode_duration, 0.0, 1.0)
	# Sage: nature energy slows nearby enemies and heals you.
	if has_mode("sage"):
		player.heal(4.0 * delta)
		_sage_tick -= delta
		if _sage_tick <= 0.0:
			_sage_tick = 0.25
			for e in alive_enemies():
				if e.global_position.distance_to(player.global_position) < 280.0:
					e.slowed = maxf(e.slowed, 0.4)
	# Gear: the shield recharges.
	if has_mode("gear"):
		_shield_tick -= delta
		if _shield_tick <= 0.0:
			_shield_tick = 3.0
			player.shield = maxf(player.shield, 40.0)
	if mode_time <= 0.0:
		mode = ""
		modes = []
		player.overdrive = 0.0
		player.shield = 0.0
		mode_ended.emit()


## Called by the player at the start of every combo swing.
func on_swing(index: int) -> void:
	if has_mode("bankai"):
		# Bankai: every swing launches a black-red sword wave.
		var f: float = player.facing
		var dmg := (10.0 + index * 4.0) * GameState.prof_mult(GameState.style)
		_projectile("bankai_wave", player.global_position + Vector2(f * 40.0, -50.0), Vector2(f * 900.0, 0), dmg, true, 0.5)


## Called by the player for every melee hit that lands.
func on_melee_hit(target: Node, finisher: bool) -> void:
	if has_mode("super_saiyan"):
		_ssj_hits += 1
		if _ssj_hits % 3 == 0:
			var f: float = player.facing
			_projectile("ki", player.global_position + Vector2(f * 30.0, -48.0), Vector2(f * 1000.0, 0), 12.0 * GameState.prof_mult("kamehameha"), false, 0.7)
			Sfx.play("shot", 1.5)
	if has_mode("gear") and finisher and is_instance_valid(target):
		# Gear: the finisher sends a shockwave through the crowd.
		explode(target.global_position + Vector2(0, -40), 130.0, 18.0 * GameState.prof_mult(GameState.style), Color(1.0, 0.45, 0.55), 600.0)


# ---------------------------------------------------------------------------
# Passive effects
# ---------------------------------------------------------------------------

func _tick_passives(delta: float) -> void:
	# Reiatsu pressure: damage nearby enemies twice per second.
	var aura_dps: float = player.stat("aura_damage")
	if aura_dps > 0.0:
		_aura_tick -= delta
		if _aura_tick <= 0.0:
			_aura_tick = 0.5
			for e in alive_enemies():
				if e.global_position.distance_to(player.global_position) < 120.0:
					e.take_hit(maxi(1, int(round(aura_dps * 0.5))), Vector2.ZERO, false)
	# Super-Gear fusion: push enemies away and regenerate HP.
	if GameState.has_flag("super_gear"):
		player.heal(1.5 * delta)
		_gear_tick -= delta
		if _gear_tick <= 0.0:
			_gear_tick = 1.0
			for e in alive_enemies():
				var d: float = e.global_position.x - player.global_position.x
				if absf(d) < 110.0:
					player.deal_damage(e, 6.0, Vector2(signf(d) * 380.0, -120.0), "skill")


func alive_enemies() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD:
			out.append(e)
	return out


