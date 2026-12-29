extends Node
## Online co-op sync (up to 8 players), one per stage scene (main.gd adds it).
##
## Who simulates what:
##   * every player simulates their OWN character and sends its state
##     ("p", 20 x/s); the partner shows it as a puppet Player.
##   * the HOST (player 1) runs waves, enemies, bosses and enemy projectiles
##     and sends snapshots ("snap", 15 x/s); the GUEST shows puppets.
##   * the guest's hits on puppets go to the host ("hit"), skill side effects
##     too ("eff": stun / slow / guard break, "refl": reflected projectile).
##   * enemies hitting the guest's puppet on the host -> "hurt" to the guest,
##     who applies it with their own dodge / armor.
##   * kills -> "kill": the guest plays the death and gets the XP itself.
##   * skill visuals of the partner -> "fx" (drawn only, no damage).
##   * something on the map was hit -> "obj": everyone runs its effect, only
##     the host's hurts enemies (world/objects/map_object.gd).
##   * arena walls / banners / boss warning -> "arena", "wave", "bwarn".
## Each player keeps their own progress (level, tree, mastery).

const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScript := preload("res://scripts/enemies/enemy.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const EnemyProjectile := preload("res://scripts/enemies/enemy_projectile.gd")
const PlayerProjectile := preload("res://scripts/player/player_projectile.gd")
const RasenganBall := preload("res://scripts/player/rasengan_ball.gd")
const BeamFx := preload("res://scripts/fx/beam_fx.gd")
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const FusionOrb := preload("res://scripts/player/fusion_orb.gd")
const GroundPatch := preload("res://scripts/fx/ground_patch.gd")

const SEND_PLAYER_EVERY := 0.05
const SEND_SNAP_EVERY := 1.0 / 15.0

var main            # main.gd
var remotes := {}   # player number -> puppet Player of that player
## "owner:clone_id" -> puppet of a partner's shadow clone
var remote_clones := {}
var _clone_seen := {}    # same key -> last update (ms)
const SEND_CLONES_EVERY := 0.1
var _send_c := 0.0

var _send_p := 0.0
var _send_snap := 0.0
var _enemies := {}       # guest: net_id -> puppet Enemy
var _projectiles := {}   # guest: net_id -> puppet projectile
var _welcomed := false
var _was_guest := false   # this stage is run by someone else


func _ready() -> void:
	Net.coop = self
	Net.message.connect(_on_message)
	Net.partner_changed.connect(_on_partner_changed)
	Net.peer_left.connect(_on_peer_left)
	Net.host_changed.connect(_on_host_changed)
	if Net.is_coop() and not Versus.open:
		_hello()


func _exit_tree() -> void:
	if Net.message.is_connected(_on_message):
		Net.message.disconnect(_on_message)
	if Net.partner_changed.is_connected(_on_partner_changed):
		Net.partner_changed.disconnect(_on_partner_changed)
	if Net.peer_left.is_connected(_on_peer_left):
		Net.peer_left.disconnect(_on_peer_left)
	if Net.host_changed.is_connected(_on_host_changed):
		Net.host_changed.disconnect(_on_host_changed)


## Living puppets of the other players.
func living_remotes() -> Array:
	var out := []
	for r in remotes.values():
		if is_instance_valid(r) and r.state != r.State.DEAD:
			out.append(r)
	return out


func all_remotes_dead() -> bool:
	return living_remotes().is_empty()


func _hello() -> void:
	Net.send({"t": "hello", "df": DifficultyData.current(), "stage": GameState.stage, "x": main.player.global_position.x})


func _on_partner_changed(present: bool) -> void:
	if Versus.open:
		return
	if present:
		main.hud.banner("MITSPIELER DA", Lang.t("Koop läuft  ·  Raum %s") % Net.code)
		Sfx.play("levelup", 1.2)
		if not _welcomed:
			_hello()
	else:
		main.hud.banner("ALLE MITSPIELER WEG", "Du spielst allein weiter")
		if _was_guest:
			main.restart_stage_solo()   # the host ran this stage
		else:
			main.coop_partner_lost()


## The host left: the server named a new one. The old host ran the enemies,
## so everyone starts the stage over under the new host.
func _on_host_changed(_id: int) -> void:
	if Net.partner and not Versus.open and main.mode != main.GameMode.MENU:
		main.hud.banner("NEUER GASTGEBER", "Die Stage startet neu")
		main.restart_stage_solo()


func _on_peer_left(id: int) -> void:
	if Versus.open:
		return
	var r = remotes.get(id)
	if is_instance_valid(r):
		r.queue_free()
	remotes.erase(id)
	if Net.partner:
		main.hud.banner(Lang.t("SPIELER %d IST WEG") % id, "")
	main.check_coop_wipe()


func _physics_process(delta: float) -> void:
	if not Net.is_coop() or Versus.open:
		return
	_was_guest = Net.is_guest()
	_send_p -= delta
	if _send_p <= 0.0 and is_instance_valid(main.player):
		_send_p = SEND_PLAYER_EVERY
		Net.send(main.player.net_state())
	_send_c -= delta
	if _send_c <= 0.0 and is_instance_valid(main.player):
		_send_c = SEND_CLONES_EVERY
		for c in main.player.clones:
			if is_instance_valid(c) and not c.is_queued_for_deletion():
				Net.send(c.net_state())
	_expire_clones()
	if Net.is_host():
		_send_snap -= delta
		if _send_snap <= 0.0:
			_send_snap = SEND_SNAP_EVERY
			_send_snapshot()
	else:
		_expire_puppets()


# ---------------------------------------------------------------------------
# Host -> guest
# ---------------------------------------------------------------------------

var _snap_n := 0


func _near_somebody(e: Enemy) -> bool:
	return e.awake and get_tree().get_nodes_in_group("targets").any(func(p: Node2D) -> bool:
		return absf(p.global_position.x - e.global_position.x) < 1100.0)


func _send_snapshot() -> void:
	var es := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.ai != e.AI.DEAD and not e.net_puppet:
			# Whoever sleeps or is far away is sent now and then only.
			if _snap_n % 6 == e.net_id % 6 or _near_somebody(e):
				es.append(e.net_state())
	_snap_n += 1
	var ps := []
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if "net_puppet" in p and not p.net_puppet:
			ps.append(p.net_state())
	Net.send({"t": "snap", "e": es, "p": ps, "n": main.director.groups.left()})


## Called by the director / main on the host.
func host_event(msg: Dictionary) -> void:
	if Net.is_host():
		Net.send(msg)


func on_enemy_killed(e: Enemy) -> void:
	if Net.is_host() and not e.net_puppet:
		# With what it was, for a guest who was too far away to know it.
		Net.send({"t": "kill", "id": e.net_id, "kx": e.velocity.x, "ky": e.velocity.y, "k": e.type_key, "lm": e.level_mult, "e": e.affix,
			"x": roundf(e.global_position.x), "y": roundf(e.global_position.y)})


# ---------------------------------------------------------------------------
# Messages
# ---------------------------------------------------------------------------

func _on_message(m: Dictionary) -> void:
	if Versus.open and not VersusData.on():
		return   # the room belongs to the versus mode (versus.gd)
	match String(m.get("t", "")):
		"p":
			_on_partner_state(m)
		"pc":
			_on_partner_clone(m)
		"pcx":
			var key := "%d:%d" % [int(m.get("von", 0)), int(m.get("cl", 0))]
			var rc = remote_clones.get(key)
			if is_instance_valid(rc):
				rc.vanish()
			remote_clones.erase(key)
		"hello":
			if Net.is_host():
				Net.send({"t": "welcome", "an": int(m.get("von", 0)), "stage": GameState.stage, "df": DifficultyData.current(),
					"x": main.player.global_position.x, "y": main.player.global_position.y,
					"arena": main.director.net_arena(), "run": main.director.net_run()})
			else:
				_host_difficulty(m)
				if not _welcomed:
					_hello()
		"welcome":
			_welcomed = true
			if Net.is_guest():
				_host_difficulty(m)
				var st := int(m.get("stage", GameState.stage))
				if st != GameState.stage:
					main.join_stage(st)
					return
				var hx := float(m.get("x", 0.0))
				var hy := float(m.get("y", main.player.global_position.y))
				main.director.net_set_run(m.get("run", []))
				if absf(hx - main.player.global_position.x) > 900.0 or absf(hy - main.player.global_position.y) > 500.0:
					main.player.global_position = Vector2(hx, MapGen.floor_at(hx, hy - 40.0) - 40.0)
				main.director.net_set_arena(m.get("arena", []))
		"snap":
			if Net.is_guest():
				_apply_snapshot(m)
		"hit":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e:
					e.take_hit(int(m.get("a", 0)), Vector2(float(m.get("kx", 0)), float(m.get("ky", 0))), bool(m.get("c", false)))
		"bleed":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e:
					e.apply_bleed(float(m.get("d", 0.0)), float(m.get("s", 0.0)))
		"push":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e:
					e.rasengan_push(Vector2(float(m.get("vx", 0)), float(m.get("vy", 0))), float(m.get("s", 0.2)))
		"shove":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e:
					e.shove(Vector2(float(m.get("vx", 0)), float(m.get("vy", 0))))
		"burn":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e:
					e.apply_burn(float(m.get("d", 0.0)), float(m.get("s", 0.0)))
		"wear":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e:
					e.wear_ward(clampf(float(m.get("n", 0.0)), 0.0, 5.0), false)
		"counter":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e and String(m.get("k", "")) in e.counters:
					e.counter(String(m.k), String(m.get("w", "")))
		"learn":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				if e is Boss:
					e.learn(String(m.get("k", "")))
		"eff":
			if Net.is_host():
				var e := _host_enemy(int(m.get("id", 0)))
				var k := String(m.get("k", ""))
				if e and k in ["stunned", "slowed", "rooted", "guard_broken"]:
					e.set(k, maxf(float(e.get(k)), float(m.get("v", 0.0))))
		"refl":
			if Net.is_host():
				for p in get_tree().get_nodes_in_group("enemy_projectiles"):
					if "net_id" in p and p.net_id == int(m.get("id", 0)):
						p.reflect()
		"hurt":
			if Net.is_host() or int(m.get("von", 0)) != Net.host_id:
				return   # only the host's enemies deal damage
			var who = main.player
			if m.has("cl"):
				who = null
				for c in main.player.clones:
					if is_instance_valid(c) and c.clone_id == int(m.get("cl", 0)):
						who = c
			if who:
				who.take_hit(int(m.get("a", 0)), Vector2(float(m.get("kx", 0)), float(m.get("ky", 0))))
		"est":
			if Net.is_guest():
				EnemyScript.apply_effect(main.player, String(m.get("w", "")), float(m.get("v", 0.0)))
		"kill":
			if Net.is_guest():
				var e: Enemy = _enemies.get(int(m.get("id", 0)))
				if not is_instance_valid(e) and m.has("x"):
					e = _spawn_puppet(m)
				if is_instance_valid(e):
					e.net_kill(Vector2(float(m.get("kx", 0)), float(m.get("ky", 0))))
				_enemies.erase(int(m.get("id", 0)))
		"arena":
			if Net.is_guest():
				main.director.net_set_arena(m.get("c", []))
		"met":
			if Net.is_guest():
				main.show_group(int(m.get("i", 0)))
		"bwarn":
			if Net.is_guest():
				main.on_boss_warning_remote()
		"bgift":
			if Net.is_guest():
				BossScript._apply_gift(main.player, String(m.get("w", "")), float(m.get("v", 0.0)))
		"next":
			if Net.is_guest():
				main.next_stage_remote()
		"beaten":
			if Net.is_guest():
				main.director.net_beaten(int(m.get("i", 0)))
				main._on_group_beaten(int(m.get("i", 0)))
		"obj":
			for o in get_tree().get_nodes_in_group("map_objects"):
				if o.id == int(m.get("i", -1)):
					o.trigger(signf(float(m.get("d", 1.0))), bool(m.get("h", false)))
		"fx":
			_on_fx(m)
		"wipe":
			if Net.is_guest():
				main.coop_wipe()


## The host's enemies set the difficulty for everyone. (A host with an older
## version sends none: it plays on "normal".)
func _host_difficulty(m: Dictionary) -> void:
	if int(m.get("von", 0)) == Net.host_id:
		DifficultyData.room = String(m.get("df", DifficultyData.NORMAL))


func _on_partner_state(m: Dictionary) -> void:
	var id := int(m.get("von", 0))
	if id <= 0 or id == Net.spieler or not Net.peers.has(id):
		return
	var r = remotes.get(id)
	if not is_instance_valid(r):
		r = PlayerScene.instantiate()
		r.puppet = true
		r.net_owner = id
		r.position = Vector2(float(m.get("x", 0)), float(m.get("y", 0)))
		main.add_child(r)
		remotes[id] = r
	r.net_apply(m)
	if r.state == r.State.DEAD:
		main.check_coop_wipe()


## A partner's shadow clone: shown as a puppet like the partner.
func _on_partner_clone(m: Dictionary) -> void:
	var id := int(m.get("von", 0))
	if id <= 0 or id == Net.spieler or not Net.peers.has(id):
		return
	var key := "%d:%d" % [id, int(m.get("cl", 0))]
	var r = remote_clones.get(key)
	if not is_instance_valid(r):
		r = PlayerScene.instantiate()
		r.puppet = true
		r.is_clone = true
		r.net_owner = id
		r.clone_id = int(m.get("cl", 0))
		r.position = Vector2(float(m.get("x", 0)), float(m.get("y", 0)))
		main.add_child(r)
		remote_clones[key] = r
		GameFeel.hit_spark(r.global_position + Vector2(0, -44), 0.0, Color(1, 1, 1, 0.8), 1.5)
	_clone_seen[key] = Time.get_ticks_msec()
	r.net_apply(m)


## A clone puppet not heard of for 1 s is gone (its pcx got lost, or the
## partner left).
func _expire_clones() -> void:
	var now := Time.get_ticks_msec()
	for key: String in remote_clones.keys():
		var r = remote_clones[key]
		if not is_instance_valid(r) or now - int(_clone_seen.get(key, 0)) > 1000:
			if is_instance_valid(r):
				r.vanish()
			remote_clones.erase(key)
			_clone_seen.erase(key)


func _host_enemy(id: int) -> Enemy:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.net_id == id and e.ai != e.AI.DEAD:
			return e
	return null


# ---------------------------------------------------------------------------
# Guest: mirror the host's enemies and projectiles
# ---------------------------------------------------------------------------

func _apply_snapshot(m: Dictionary) -> void:
	main.director.groups.net_left = int(m.get("n", -1))
	for d in m.get("e", []):
		var id := int(d.get("id", 0))
		var e: Enemy = _enemies.get(id)
		if not is_instance_valid(e):
			e = _spawn_puppet(d)
			if e == null:
				continue
		e.net_apply(d)
	var seen := {}
	for d in m.get("p", []):
		var id := int(d.get("id", 0))
		seen[id] = true
		var p = _projectiles.get(id)
		if not is_instance_valid(p):
			p = EnemyProjectile.new()
			p.net_puppet = true
			p.net_id = id
			p.style = String(d.get("s", "kunai"))
			p.scale_k = float(d.get("k", 1.0))
			p.blast_radius = float(d.get("b", 0.0))
			p.lifetime = 999.0
			p.position = Vector2(float(d.x), float(d.y))
			main.fx.add_child(p)
			_projectiles[id] = p
		p.net_apply(d)
	# Projectiles the host no longer has are gone (hit or expired).
	for id in _projectiles.keys():
		if not seen.has(id):
			var p = _projectiles[id]
			if is_instance_valid(p):
				if p.blast_radius > 0.0:
					var ring := RingFx.new()
					ring.position = p.global_position
					ring.radius = p.blast_radius
					ring.color = Color(1.0, 0.55, 0.2)
					main.fx.add_child(ring)
				p.queue_free()
			_projectiles.erase(id)


func _spawn_puppet(d: Dictionary) -> Enemy:
	var key := String(d.get("k", "grunt"))
	if not EnemyData.TYPES.has(key):
		return null
	var e: Enemy
	if key in ["boss", "decoy"]:
		e = BossScript.new()
		e.setup(key, float(d.get("lm", 1.0)))
		e.def = BossData.for_stage(GameState.stage)
		e.decoy = key == "decoy"
		e.bar_i = int(d.get("bi", 0))
		e.display_name = e.def.name
		e.title = e.def.title
	else:
		e = EnemyScript.new()
		e.setup(key, float(d.get("lm", 1.0)))
		e.theme_tint = EnemyData.enemy_tint(GameState.stage)
		if String(d.get("e", "")) != "":
			e.make_elite(String(d.e))
	e.net_puppet = true
	e.net_id = int(d.get("id", 0))
	e.position = Vector2(float(d.x), float(d.y))
	e.awake = bool(d.get("aw", true))
	if not d.get("nw", true):
		e._spawn_t = e.SPAWN_TIME   # it was there before we came close
	main.director.add_puppet(e)
	_enemies[e.net_id] = e
	if key == "boss":
		main.on_boss_spawned_remote(e)
	return e


## Safety net: a puppet the host hasn't mentioned for 1.5 s is gone.
func _expire_puppets() -> void:
	for id in _enemies.keys():
		var e: Enemy = _enemies[id]
		if not is_instance_valid(e):
			_enemies.erase(id)
		elif e.ai != e.AI.DEAD and e._net_seen > 1.5:
			e.queue_free()
			_enemies.erase(id)


# ---------------------------------------------------------------------------
# Skill visuals of the partner (no damage on this side)
# ---------------------------------------------------------------------------

## Local player used a skill: show it on the partner's screen too.
func send_fx(d: Dictionary) -> void:
	if Net.is_coop():
		d["t"] = "fx"
		Net.send(d)


func _on_fx(m: Dictionary) -> void:
	# A partner's clone fired it: mark it, so it vanishes with the clone.
	var shooter := 0
	if m.has("cl"):
		var rc = remote_clones.get("%d:%d" % [int(m.get("fi", m.get("von", 0))), int(m.get("cl", 0))])
		if is_instance_valid(rc):
			shooter = rc.get_instance_id()
	var pos := Vector2(float(m.get("x", 0)), float(m.get("y", 0)))
	match String(m.get("k", "")):
		"proj":
			var p := PlayerProjectile.new()
			p.style = String(m.get("s", "shot"))
			p.position = pos
			p.velocity = Vector2(float(m.get("vx", 0)), float(m.get("vy", 0)))
			p.lifetime = float(m.get("l", 1.0))
			p.pierce = true
			p.size_scale = float(m.get("sc", 1.0))
			p.tier = int(m.get("gt", 0))
			p.bankai = bool(m.get("bk", false))
			p.set_meta("shooter", shooter)
			p.returns = bool(m.get("rt", false))
			if VersusData.on():
				p.owner_color = Versus.match_node.color_of(int(m.get("fi", 0)))
			main.fx.add_child(p)   # player = null: drawn only
		"ras":
			var rb := RasenganBall.new()   # player = null: drawn only
			rb.position = pos
			rb.dir = Vector2(float(m.get("dx", 1.0)), float(m.get("dy", 0.0)))
			rb.speed = float(m.get("sp", MasteryData.RAS_SPEED))
			rb.range_px = float(m.get("rg", MasteryData.RAS_RANGE))
			rb.radius = float(m.get("r", MasteryData.RAS_RADIUS))
			rb.tier = int(m.get("tr", 0))
			for e in m.get("el", []):
				if SkillData.RAS_ELEMENTS.has(String(e)):
					rb.elements.append(String(e))
			rb.set_meta("shooter", shooter)
			main.fx.add_child(rb)
			Sfx.play("aura", 1.6)
		"beam":
			var b := BeamFx.new()
			b.position = pos
			b.facing = float(m.get("f", 1.0))
			b.rotation = -float(m.get("a", 0.0)) * b.facing
			b.length = float(m.get("len", 900.0))
			b.height = float(m.get("h", 60.0))
			b.color = Color.html(String(m.get("c", "66ccff")))
			b.core = Color.html(String(m.get("cc", "ffffff")))
			b.tier = int(m.get("t", 0))
			b.life = float(m.get("l", BeamFx.LIFE))
			b.set_meta("shooter", shooter)
			main.fx.add_child(b)
			if not bool(m.get("q", false)):
				Sfx.play("beam", 1.1)
		"ring":
			var r := RingFx.new()
			r.position = pos
			r.radius = float(m.get("r", 100.0))
			r.color = Color.html(String(m.get("c", "ffcc55")))
			r.thick = bool(m.get("th", false))
			main.fx.add_child(r)
		"patch":
			var g := GroundPatch.new()   # player = null: drawn only
			g.style = String(m.get("s", "ember"))
			g.position = pos
			g.width = float(m.get("w", 60.0))
			g.lifetime = float(m.get("l", 2.0))
			g.set_meta("shooter", shooter)
			main.fx.add_child(g)
		"orb":
			var o := FusionOrb.new()
			o.parts = m.get("parts", ["getsuga", "kamehameha"])
			o.position = pos
			o.velocity = Vector2(float(m.get("vx", 0)), 0)
			o.split = bool(m.get("sp", false))
			o.lifetime = float(m.get("l", 1.3))
			o.set_meta("shooter", shooter)
			main.fx.add_child(o)   # player = null: drawn only
