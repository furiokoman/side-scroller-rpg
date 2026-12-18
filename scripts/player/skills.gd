extends Node
## SkillRunner: lives under the Player and handles the specials
##   K = special_1 (projectile / beam), L = special_2 (AoE / clones / haki),
##   U = ultimate (evolution mode when the Overdrive bar is full),
## plus passive effects that tick on their own (Reiatsu pressure, Super-Gear).
## Which skill sits in K / L comes from GameState (chosen level-up cards);
## numbers come from SkillData.SKILLS.

signal mode_started(mode_name: String)
signal mode_ended

const PlayerProjectile := preload("res://scripts/player/player_projectile.gd")
const Clone := preload("res://scripts/player/clone.gd")
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const BeamFx := preload("res://scripts/fx/beam_fx.gd")

var player  # the Player (untyped: we use its script API)

## Active evolution mode ("" = none) and its remaining time.
var mode := ""
var mode_time := 0.0
var mode_duration := 1.0

var k_cd := 0.0
var l_cd := 0.0
var k_cd_max := 1.0
var l_cd_max := 1.0
var charge_t := -1.0          # >= 0 while charging a Kamehameha

var _aura_tick := 0.0
var _gear_tick := 0.0
var _sage_clone: Node2D


func _ready() -> void:
	player = get_parent()


## Extra stat value from the active evolution mode.
func mode_bonus(key: String) -> float:
	if mode == "":
		return 0.0
	return float(SkillData.MODES[mode].stats.get(key, 0.0))


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not player.is_alive():
		charge_t = -1.0
		return
	k_cd -= delta
	l_cd -= delta
	_tick_mode(delta)
	_tick_passives(delta)

	var can_act: bool = player.state == player.State.NORMAL or player.state == player.State.ATTACK
	# --- K ---
	var k := GameState.effective_k()
	if charge_t >= 0.0:
		charge_t += delta
		if not Input.is_action_pressed("special_1") or not can_act:
			_release_kamehameha()
	elif can_act and Input.is_action_just_pressed("special_1") and k_cd <= 0.0:
		if k == "kamehameha":
			charge_t = 0.0
			player.charging = true
			player.state = player.State.NORMAL
		else:
			_use_k(k)
	# --- L ---
	if can_act and charge_t < 0.0 and Input.is_action_just_pressed("special_2") and l_cd <= 0.0:
		_use_l(GameState.l_skill)
	# --- U ---
	if Input.is_action_just_pressed("ultimate") and can_act:
		_try_ultimate()


# ---------------------------------------------------------------------------
# K skills
# ---------------------------------------------------------------------------

func _pay(skill: Dictionary, cost_key := "cost") -> bool:
	var cost: float = skill[cost_key]
	if player.energy < cost:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Energie!", Color(0.5, 0.7, 1.0))
		Sfx.play("no", 1.0)
		return false
	player.energy -= cost
	return true


func _cooldown(base: float) -> float:
	return base * (1.0 - clampf(player.stat("cooldown_reduction"), 0.0, 0.6))


func _use_k(id: String) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	if not _pay(s):
		return
	k_cd_max = _cooldown(s.cd)
	k_cd = k_cd_max
	player.state = player.State.NORMAL
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 30.0, -48.0)
	match id:
		"energy_shot":
			Sfx.play("shot")
			_projectile("shot", origin, Vector2(f * 950.0, 0), s.damage, false, 0.9)
		"getsuga":
			Sfx.play("wave")
			_projectile("getsuga", origin, Vector2(f * 820.0, 0), s.damage, true, 1.1)
			GameFeel.shake(4.0)
		"rasengan":
			Sfx.play("aura", 1.6)
			var p := _projectile("rasengan", origin, Vector2(f * 420.0, 0), s.damage, true, 0.9)
			p.explode_damage = s.explode_damage
			p.tick_rate = 0.09
		"getsuga_kamehameha":
			_beam(origin, f, 1100.0, 110.0, s.damage, Color(0.15, 0.6, 1.0), Color(0.6, 0.0, 0.1))
			GameFeel.shake(12.0)
			GameFeel.hitstop(0.06)
	player.velocity.x -= f * 80.0  # small recoil


func _release_kamehameha() -> void:
	var s: Dictionary = SkillData.SKILLS["kamehameha"]
	var t := charge_t
	charge_t = -1.0
	player.charging = false
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 30.0, -48.0)
	if t < 0.25:
		# Tap: quick ki blast
		if _pay(s):
			Sfx.play("shot", 1.3)
			_projectile("ki", origin, Vector2(f * 1000.0, 0), s.damage, false, 0.9)
			k_cd_max = _cooldown(s.cd)
			k_cd = k_cd_max
		return
	if not _pay(s, "charge_cost"):
		return
	var k := clampf(t / float(s.charge_time), 0.25, 1.0)
	_beam(origin, f, 900.0, 40.0 + 40.0 * k, s.beam_damage * k, Color(0.4, 0.8, 1.0), Color(1, 1, 1))
	GameFeel.shake(4.0 + 8.0 * k)
	k_cd_max = _cooldown(1.0)
	k_cd = k_cd_max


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


# ---------------------------------------------------------------------------
# L skills
# ---------------------------------------------------------------------------

func _use_l(id: String) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	if not _pay(s):
		return
	l_cd_max = _cooldown(s.cd)
	l_cd = l_cd_max
	player.state = player.State.NORMAL
	var center: Vector2 = player.global_position + Vector2(0, -44)
	match id:
		"shockwave":
			explode(center, s.radius, s.damage, Color(0.8, 0.9, 1.0), 350.0)
		"aura_burst":
			explode(center, s.radius, s.damage, Color(1.0, 0.85, 0.3), 650.0)
			player._iframes = maxf(player._iframes, 0.3)
			# Zanzoken: reflect enemy projectiles nearby
			for p in get_tree().get_nodes_in_group("enemy_projectiles"):
				if p.global_position.distance_to(center) < s.radius * player.stat("explosion_mult") + 60.0:
					p.reflect()
		"clones":
			Sfx.play("dash", 1.4)
			var n := int(player.stat("clone_count"))
			for i in n:
				_spawn_clone(s.duration, (i - (n - 1) * 0.5) * 60.0)
		"haoshoku":
			_haoshoku(s)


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


func _haoshoku(s: Dictionary) -> void:
	var center: Vector2 = player.global_position + Vector2(0, -44)
	for e in alive_enemies():
		if e.global_position.distance_to(center) > float(s.radius):
			continue
		var weak: bool = e.hp < e.max_hp * 0.4
		var stun: float = s.stun * (1.6 if weak else 1.0)
		if e.type_key == "boss":
			stun = 0.6
		e.stunned = maxf(e.stunned, stun)
		player.deal_damage(e, s.damage, Vector2.ZERO, "skill")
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
	mode = GameState.evolution if GameState.evolution != "" else "overdrive"
	var m: Dictionary = SkillData.MODES[mode]
	mode_duration = m.duration
	mode_time = mode_duration
	# Activation burst
	explode(player.global_position + Vector2(0, -44), 200.0, 20.0, m.color, 700.0)
	GameFeel.shake(14.0)
	GameFeel.hitstop(0.12)
	match mode:
		"gear":
			player.shield = 60.0
		"sage":
			_sage_clone = _spawn_clone(mode_duration, -50.0)
		"super_saiyan":
			player.energy = player.stats.max_energy
	player.refresh_stats()
	Sfx.play("aura", 1.0)
	GameInput.vibrate(150)
	mode_started.emit(m.name)


func _tick_mode(delta: float) -> void:
	if mode == "":
		return
	mode_time -= delta
	player.overdrive = 100.0 * clampf(mode_time / mode_duration, 0.0, 1.0)
	if mode_time <= 0.0:
		mode = ""
		player.overdrive = 0.0
		player.shield = 0.0
		mode_ended.emit()


## Called by the player at the start of every combo swing.
func on_swing(index: int) -> void:
	if mode == "bankai":
		# Bankai: every swing launches a black-red sword wave.
		var f: float = player.facing
		var dmg := 10.0 + index * 4.0
		_projectile("bankai_wave", player.global_position + Vector2(f * 40.0, -50.0), Vector2(f * 900.0, 0), dmg, true, 0.5)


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


# HUD helpers
func k_ready_ratio() -> float:
	return 1.0 - clampf(k_cd / maxf(k_cd_max, 0.01), 0.0, 1.0)


func l_ready_ratio() -> float:
	return 1.0 - clampf(l_cd / maxf(l_cd_max, 0.01), 0.0, 1.0)
