extends "res://scripts/net/coop.gd"
## One running match (main.gd adds it instead of the co-op sync).
##
## Who decides what:
##   * every device plays its OWN figure (the host the bots as well), sends its
##     state ("vp", 20 x/s) and shows the others as puppets.
##   * whoever attacks finds out what is hit (strike) and sends the hit to the
##     device that plays the victim ("vh"). There guard.gd decides what becomes
##     of it (blocked, parried, ...) and answers ("vres").
##   * whoever falls says so ("vd"). The host counts, runs the clock, the fires
##     and the rift and tells everyone 3 x/s ("vs").

const Rival := preload("res://scripts/versus/rival.gd")
const Guard := preload("res://scripts/versus/guard.gd")
const BotBrain := preload("res://scripts/versus/bot_brain.gd")
const Arena := preload("res://scripts/versus/arena.gd")
const VersusHud := preload("res://scripts/versus/versus_hud.gd")
const CloneBrain := preload("res://scripts/player/clone_brain.gd")
const V := preload("res://data/versus_data.gd")

const SEND_STATE_EVERY := 1.0 / 3.0
const LOAD_TIME := 8.0
const END_TIME := 10.0
## Someone who is hit and falls or dies in the rift within this time was
## beaten by the last attacker.
const CREDIT_TIME := 6.0
## Kind of attack for the Wachten (VersusData.WARDS), by tag of the hit.
const KIND_OF := {"getsuga": "getsuga", "bankai_wave": "getsuga", "ki": "kamehameha", "lance": "kamehameha", "lance_tick": "kamehameha",
	"mahlstrom": "rasengan", "shadow": "clones", "core": "core", "map": "map"}
## Seconds a hit stuns (guard.gd limits the sum).
const STUN := {"melee": 0.2, "getsuga": 0.28, "ki": 0.08, "lance": 0.25, "lance_tick": 0.1, "mahlstrom": 0.12, "core": 0.35, "tide_wave": 0.35, "raw": 0.0}
## Messages of the co-op that mean the same here.
const FROM_COOP := ["fx", "obj"]
const MODE_BITS := ["bankai", "super_saiyan", "sage", "dusk", "gear"]
const EFFECT_EVERY := 80             # ms between two effects on the same figure
## Below this many pictures per second for SLOW_TIME seconds the device saves
## on effects for the rest of the match (GameFeel.light).
const SLOW_FPS := 45.0
const SLOW_TIME := 2.0
## A device that is behind may catch up this many steps per picture. More, and
## the steps themselves take so long that it never gets out of it again.
const MAX_STEPS := 4

## load -> count -> fight -> (pause -> count -> fight)* -> end
var phase := "load"
var phase_t := 0.0
## Seconds of fighting in this round.
var clock := 0.0
var round_no := 1
## Fighter number -> {id, owner, bot, team, setup, color, wins, falls, out, gone}
var fighters := {}
## Fighter number -> figure (player.tscn).
var figures := {}
var team_points := [0.0, 0.0]
## [team that holds it or -1, progress -1 .. 1 (1 = team 0)]
var fires: Array = []
## Winner of the round / the match (fighter or team number), -1 = nobody.
var winner := -1
## What just happened, newest last: [attacker or 0, victim, seconds left].
var feed: Array = []
var hud: CanvasLayer
var arena: Node2D

## What the figures of this device took so far, by kind of hit: tag ->
## [lives, {result: number}]. For tests/versus_bench.gd.
var taken := {}

var _ready_ids := {}
var _state_t := 0.0
var _slow_t := 0.0
var _steps_before := 8
var _caps := {}
var _effect_at := {}
var _respawn := {}         # fighter -> seconds
var _rivals_frame := -1
var _rivals := {}          # attacker -> rivals this frame
var _idle := CloneBrain.VirtualInput.new()
## Presses the buttons for the own fighter (autoplay), null = the player does.
var _auto: Node
var _watch: Node2D         # whom we look at when we are out
var _lay: Dictionary


func _enter_tree() -> void:
	Versus.match_node = self


func _ready() -> void:
	Net.coop = self
	Net.message.connect(_on_message)
	Net.peer_left.connect(_on_peer_left)
	_lay = StageData.layout(GameState.stage)
	for f: Dictionary in V.running.fighters:
		var d := f.duplicate(true)
		d.merge({"wins": 0, "falls": 0, "out": false, "gone": false, "place": 0})
		fighters[int(f.id)] = d
	for i in _lay.fires.size():
		fires.append([-1, 0.0])
	for id: int in fighters:
		_make_figure(id)
	arena = Arena.new()
	arena.match_node = self
	main.add_child(arena)
	hud = VersusHud.new()
	hud.match_node = self
	add_child(hud)
	_place_all()
	_ready_ids[Versus.my_id()] = true
	Net.send({"t": "vready"})
	_steps_before = Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = MAX_STEPS


func _exit_tree() -> void:
	Engine.max_physics_steps_per_frame = _steps_before
	GameFeel.light = false
	Settings.save_pixels = false
	if Net.message.is_connected(_on_message):
		Net.message.disconnect(_on_message)
	if Net.peer_left.is_connected(_on_peer_left):
		Net.peer_left.disconnect(_on_peer_left)


## Milliseconds of the game, not of the clock on the wall: a device that lags
## (or a test that runs faster) counts the same.
static func _now() -> int:
	return int(Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second)


func me() -> int:
	return Versus.my_id()


func is_host() -> bool:
	return not Net.is_guest()


func mode() -> String:
	return V.running.mode


func fighting() -> bool:
	return phase == "fight"


func is_local(id: int) -> bool:
	return fighters.has(id) and fighters[id].owner == me()


# ---------------------------------------------------------------------------
# Figures
# ---------------------------------------------------------------------------

func _make_figure(id: int) -> void:
	var f: Dictionary = fighters[id]
	var p: Node
	if id == me():
		p = main.player
	else:
		p = PlayerScene.instantiate()
		p.fighter = id
		if f.owner == me():
			p.setup = f.setup
			var brain := BotBrain.new()
			brain.name = "Brain"
			brain.match_node = self
			p.add_child(brain)
			p.inp = brain.vin
		else:
			p.puppet = true
			p.net_owner = id
		main.add_child(p)
	p.fighter = id
	figures[id] = p
	add_guard(p)
	if not p.puppet:
		p.died.connect(_on_died.bind(id))


## Every figure of a match has one, clones and puppets too.
func add_guard(p: Node) -> void:
	var g := Guard.new()
	g.name = "Guard"
	g.match_node = self
	if fighters.has(p.fighter) and not p.is_clone:
		g.wards = fighters[p.fighter].setup.wards.duplicate()
	p.add_child(g)
	p.guard = g


func same_side(a: int, b: int) -> bool:
	return a == b or (V.teams() and fighters.has(a) and fighters.has(b) and fighters[a].team == fighters[b].team)


func color_of(id: int) -> Color:
	if not fighters.has(id):
		return Color.WHITE
	if V.teams():
		return V.TEAMS[fighters[id].team].color
	return V.COLORS[int(fighters[id].color) % V.COLORS.size()]


func name_of(id: int) -> String:
	if not fighters.has(id):
		return ""
	return Lang.t("Bot %d") % (id - 100) if fighters[id].bot else (Lang.t("Du") if id == me() else Lang.t("Spieler %d") % id)


## All figures: fighters and clones, ours and the others'.
func all_figures() -> Array:
	var out := []
	for id: int in figures:
		var p = figures[id]
		if not is_instance_valid(p):
			continue
		out.append(p)
		for c in p.clones:
			if is_instance_valid(c) and not c.is_queued_for_deletion():
				out.append(c)
	for c in remote_clones.values():
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			out.append(c)
	return out


## The opponents of a figure, as the skills want them (rival.gd).
func foes_of(p: Node) -> Array:
	return _rivals_of(p.fighter)


## For things on the map: only who is played on this device.
func own_figures() -> Array:
	return _rivals_of(0).filter(func(r: Node) -> bool: return not r.figure.puppet)


## The same list for everyone who asks in this frame: don't change it.
func _rivals_of(by: int) -> Array:
	# (Figures disappear between two frames, never within one.)
	var frame := Engine.get_physics_frames() * 2 if Engine.is_in_physics_frame() else -2 - Engine.get_process_frames()
	if frame != _rivals_frame:
		_rivals_frame = frame
		_rivals.clear()
	if _rivals.has(by):
		return _rivals[by]
	var out := []
	if phase == "fight":
		for p in all_figures():
			if not p.is_alive() or (by != 0 and same_side(by, p.fighter)):
				continue
			var views: Dictionary = p.get_meta("rivals", {})
			var r: Node = views.get(by)
			if r == null:
				r = Rival.new()
				r.match_node = self
				r.figure = p
				r.by = by
				p.add_child(r)
				views[by] = r
				p.set_meta("rivals", views)
			out.append(r)
	_rivals[by] = out
	return out


var _threats_frame := -1
var _threats: Array = []


## What flies around: [node, fighter it belongs to, its player, place, velocity].
## Looked up once per frame for all bots.
func threats() -> Array:
	var frame := Engine.get_physics_frames()
	if frame == _threats_frame:
		return _threats
	_threats_frame = frame
	_threats = []
	for n in main.fx.get_children():
		if not ("player" in n) or n.player == null:
			continue
		var v: Vector2 = n.velocity if "velocity" in n else (n.dir * n.speed if "dir" in n else Vector2.ZERO)
		if v != Vector2.ZERO:
			_threats.append([n, n.player.fighter, n.player, n.global_position, v])
	return _threats


# ---------------------------------------------------------------------------
# Hits: attacker's side
# ---------------------------------------------------------------------------

func _tag(attacker: Node, source: String) -> String:
	if source == "melee":
		return "melee"
	var sk = attacker.skills
	if sk.core_hits > 0:
		return "core"
	return sk.hit_tag if V.HITS.has(sk.hit_tag) else "skill"


## A hit of the player's damage formula. Returns what the skills take for the
## damage (in thousandths of a life).
func strike(attacker: Node, rival: Node, _base: float, kb: Vector2, source: String, finisher: bool) -> int:
	var tag := _tag(attacker, source)
	var power: String = V.POWER_OF.get(tag, "")
	var share: float = V.HITS[tag][0]
	match tag:
		"melee":
			power = attacker.my_style()
			var sum := 0.0
			for m: Dictionary in attacker._combo():
				sum += float(m.damage)
			share *= float(attacker._move().damage) / sum
		"lance":
			share *= clampf(0.5 + 0.5 * attacker.skills.lance_seconds, 0.5, 2.2)
	var charged := 1.0
	if tag in ["getsuga", "mahlstrom"]:
		charged = minf(attacker.skills.hit_power, V.CHARGE_POWER_MAX)
		share *= charged
	var mult := V.power_mult(power)
	if tag == "core":
		mult = 0.0
		for part: String in attacker.my_fusion(0):
			mult += 0.5 * V.power_mult(part)
	if attacker.skills.mode != "":
		mult *= V.FORM_BONUS
	if attacker.is_clone:
		mult *= V.CLONE_PART * V.power_mult("clones")
	mult *= float(V.mode().harm)
	share = _capped(attacker.get_instance_id(), rival, tag, share * mult, mult * maxf(1.0, charged))
	if share <= 0.0:
		return 0
	var hit := {"g": tag, "f": KIND_OF.get(tag, ""), "s": share, "kx": kb.x, "ky": kb.y, "fin": finisher, "x": attacker.global_position.x,
		"st": STUN.get(tag, 0.12) + (0.2 if finisher else 0.0)}
	if attacker.is_clone:
		hit.f = "clones"
		hit["ac"] = attacker.clone_id
	elif tag == "core":
		hit["p"] = attacker.my_fusion(0)
	_deliver(attacker.fighter, rival.figure, hit)
	var n := maxi(1, int(share * V.LIFE))
	attacker.skills.on_damage(rival, n)
	attacker.hit_landed.emit(rival, n, false)
	return n


## Hits outside of the formula: shadows that repeat a hit, things on the map.
func raw_hit(rival: Node, n: int, kb: Vector2) -> void:
	var tag := "map" if rival.by == 0 else "raw"
	var share := clampf(n / V.LIFE, 0.0, V.HITS[tag][0])
	share = _capped(rival.by, rival, tag, share * float(V.mode().harm), float(V.mode().harm))
	if share > 0.0:
		_deliver(rival.by, rival.figure, {"g": tag, "f": KIND_OF.get(tag, ""), "s": share, "kx": kb.x, "ky": kb.y,
			"x": rival.figure.global_position.x - signf(kb.x) * 30.0, "st": 0.25 if tag == "map" else 0.0})


## What the same attack may still take from this opponent.
func _capped(by: int, rival: Node, tag: String, share: float, mult: float) -> float:
	var key := "%d:%d:%s" % [by, rival.figure.get_instance_id(), V.SAME.get(tag, tag)]
	var now := _now()
	var c: Array = _caps.get(key, [0, 0.0])
	if now - int(c[0]) > V.CAP_TIME * 1000.0:
		c = [now, 0.0]
	share = minf(share, float(V.HITS[tag][1]) * mult - float(c[1]))
	if share < 0.0005:
		return 0.0
	c[1] += share
	_caps[key] = c
	return share


func _deliver(by: int, figure: Node, hit: Dictionary) -> void:
	hit["a"] = by
	hit["v"] = figure.fighter
	hit["cl"] = figure.clone_id if figure.is_clone else 0
	if not figure.puppet:
		_receive(figure, hit)
	elif not figure.invulnerable:
		hit.merge({"t": "vh", "an": fighters[figure.fighter].owner, "s": snappedf(hit.s, 0.0001), "kx": roundf(hit.kx), "ky": roundf(hit.ky), "x": roundf(hit.x)}, true)
		Net.send(hit)


## Stun, slow, root, push: sent like hits, but not too many of them.
func effect(rival: Node, what: String, seconds: float, dir := Vector2.ZERO, kind := "") -> void:
	var p = rival.figure
	if not p.is_alive():
		return
	var attacker = figures.get(rival.by)
	if is_instance_valid(attacker) and kind == "":
		kind = attacker.skills.hit_tag
	if not p.puppet:
		p.guard.effect(what, seconds, dir, kind)
		_credit(p, rival.by)
		return
	var key := "%d:%s" % [p.get_instance_id(), what]
	var now := _now()
	if now - int(_effect_at.get(key, -1000)) < EFFECT_EVERY:
		return
	_effect_at[key] = now
	Net.send({"t": "ve", "an": fighters[p.fighter].owner, "a": rival.by, "v": p.fighter, "cl": p.clone_id if p.is_clone else 0,
		"w": what, "s": snappedf(seconds, 0.01), "x": roundf(dir.x), "y": roundf(dir.y), "f": kind})


# ---------------------------------------------------------------------------
# Hits: victim's side, and the answer
# ---------------------------------------------------------------------------

func _receive(p: Node, hit: Dictionary) -> void:
	if phase != "fight":
		return
	_credit(p, int(hit.a))
	var res: Dictionary = p.guard.receive(hit)
	if not taken.has(hit.g):
		taken[hit.g] = [0.0, {}]
	taken[hit.g][0] += float(res.d) / V.LIFE
	taken[hit.g][1][res.r] = taken[hit.g][1].get(res.r, 0) + 1
	if res.r == "miss":
		return
	res.merge({"v": hit.v, "cl": hit.cl, "g": hit.g})
	if hit.has("ac"):
		res["ac"] = hit.ac
	if res.r == "ward" and res.w == "mirror":
		_reflect(p, hit)
	if p == main.player and int(res.d) > 0:
		GameFeel.damage_number(p.global_position + Vector2(0, -100), int(res.d), false, Color(1.0, 0.35, 0.35))
	var by := int(hit.a)
	if by == 0:
		return
	if is_local(by):
		_on_result(by, res)
	elif fighters.has(by):
		res.merge({"t": "vres", "a": by, "an": fighters[by].owner})
		Net.send(res)


## Spiegelwacht: half of the lance goes back.
func _reflect(p: Node, hit: Dictionary) -> void:
	var attacker = figures.get(int(hit.a))
	if not is_instance_valid(attacker) or hit.f == "reflect":
		return
	_deliver(p.fighter, attacker, {"g": "lance_tick", "f": "reflect", "s": float(hit.s) * V.REFLECT, "kx": 0.0, "ky": 0.0, "x": p.global_position.x, "st": 0.0})


func _on_result(by: int, res: Dictionary) -> void:
	var attacker = figures.get(by)
	var victim = _figure(int(res.v), int(res.cl))
	if not is_instance_valid(attacker) or not is_instance_valid(victim):
		return
	var at: Vector2 = victim.global_position + Vector2(0, -50)
	var loud: bool = by == me()
	match String(res.r):
		"hit", "break":
			GameFeel.hit_spark(at, attacker.facing, Color(0.75, 0.9, 1.0), 1.0)
			if loud and int(res.d) > 0:
				GameFeel.damage_number(at + Vector2(0, -50), int(res.d), res.r == "break")
				Sfx.play("crit" if res.r == "break" else "hit")
				if res.r == "break":
					GameFeel.text_popup(at + Vector2(0, -80), "HALTUNG GEBROCHEN", Color(1.0, 0.85, 0.4))
		"block":
			GameFeel.hit_spark(at + Vector2(victim.facing * 34.0, 0), victim.facing, Color(0.8, 0.9, 1.0), 0.8)
			if loud:
				GameFeel.damage_number(at + Vector2(0, -50), int(res.d), false, Color(0.65, 0.68, 0.75))
				Sfx.play("hit", 0.7)
		"parry":
			var c = _figure(by, int(res.ac)) if res.has("ac") else null
			if is_instance_valid(c) and c.is_clone:
				c.vanish()
			elif res.g in ["melee", "dash"]:
				attacker.guard.parried()
		"ward":
			if loud:
				var w: Dictionary = V.WARDS[res.w]
				GameFeel.text_popup(at + Vector2(0, -80), Lang.t(w.name).to_upper(), w.color)
			match String(res.w):
				"clear":
					var c = _figure(by, int(res.get("ac", 0)))
					if is_instance_valid(c) and c.is_clone:
						c.vanish()
				"root":
					for b in main.fx.get_children():
						if b is RasenganBall and b.player == attacker:
							GameFeel.hit_spark(b.global_position, 0.0, Color(0.25, 0.85, 0.7), 1.8)
							b.queue_free()


func _figure(id: int, clone: int) -> Node:
	if clone == 0:
		return figures.get(id)
	var p = figures.get(id)
	if is_instance_valid(p):
		for c in p.clones:
			if is_instance_valid(c) and c.clone_id == clone:
				return c
	var r = remote_clones.get("%d:%d" % [id, clone])
	return r if is_instance_valid(r) else null


func _credit(p: Node, by: int) -> void:
	if by != 0 and not p.is_clone and not same_side(by, p.fighter):
		p.set_meta("last_hit", [by, _now()])


## Losreißen: whoever stands close is pushed away.
func burst_away(p: Node) -> void:
	for r in foes_of(p):
		var d: Vector2 = r.global_position - p.global_position
		if d.length() < 190.0:
			effect(r, "shove", 0.0, Vector2(signf(d.x if d.x != 0.0 else p.facing) * 620.0, -220.0), "burst")
	var ring := RingFx.new()
	ring.position = p.global_position + Vector2(0, -44)
	ring.radius = 190.0
	ring.color = Color(1.0, 0.75, 0.2)
	ring.thick = true
	main.fx.add_child(ring)
	Net.fx({"k": "ring", "x": roundf(ring.position.x), "y": roundf(ring.position.y), "r": 190.0, "c": "ffbf33", "th": true})
	Sfx.play("explosion", 1.2)


## Life lost to the map itself (the rift): nothing stops it.
func drain(p: Node, share: float) -> void:
	if p.state == p.State.DEAD:
		return
	p.hp -= share * V.LIFE
	if p.hp <= 0.0:
		p.hp = 0.0
		p.state = p.State.DEAD
		p.died.emit()


# ---------------------------------------------------------------------------
# Falling and coming back
# ---------------------------------------------------------------------------

func _on_died(id: int) -> void:
	var p = figures[id]
	p.skills.dismiss_clones()
	p.charging = false
	p.flying = false
	if p.skills.mode != "":
		p.skills._end_mode()
	var last: Array = p.get_meta("last_hit", [0, -100000])
	var by: int = last[0] if _now() - int(last[1]) < CREDIT_TIME * 1000.0 else 0
	p.remove_meta("last_hit")
	Net.send({"t": "vd", "v": id, "by": by})
	_note_fall(id, by)
	if mode() in ["all", "fires"]:
		_respawn[id] = V.RESPAWN
	if id == me():
		Sfx.play("gameover", 1.3)
		GameInput.vibrate(120)


func _note_fall(id: int, by: int) -> void:
	if not fighters.has(id):
		return
	feed.append([by, id, 5.0])
	if feed.size() > 5:
		feed.pop_front()
	if by == me() and id != me():
		main.hud.banner(Lang.t("%s BESIEGT") % name_of(id).to_upper(), "", 1.6)
		Sfx.play("enemy_die")
		if is_instance_valid(main.player) and main.player.is_alive():
			main.player.add_overdrive(20.0)
	if is_host() and phase == "fight":
		_count_fall(id, by)


## Where someone comes back: far from the others, in teams on their own side.
func spawn_for(id: int) -> Vector2:
	var spots: Array = _lay.spawns.duplicate()
	if V.teams():
		var half := spots.size() / 2
		spots = spots.slice(0, half) if fighters[id].team == 0 else spots.slice(half)
	var rated := []
	for s: Vector2 in spots:
		var near := INF
		for o: int in figures:
			if is_instance_valid(figures[o]) and figures[o].is_alive() and not same_side(id, o):
				near = minf(near, figures[o].global_position.distance_to(s))
		rated.append([near, s])
	rated.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return rated[randi() % mini(2, rated.size())][1] + Vector2(randf_range(-30.0, 30.0), -4.0)


## Player_body asks after a fall into a pit where to go on.
func after_fall(back: Vector2) -> Vector2:
	if mode() == "last":
		var r := rift(clock + 4.0)
		if back.x < r.x or back.x > r.y:
			var best := back
			for s: Vector2 in _lay.spawns:
				if s.x > r.x and s.x < r.y and (best.x < r.x or best.x > r.y or absf(s.x - back.x) < absf(best.x - back.x)):
					best = s
			if best.x < r.x or best.x > r.y:
				var x := (r.x + r.y) * 0.5
				best = Vector2(x, MapGen.floor_at(x))
			back = best
	return back


func _stand_up(id: int, at: Vector2) -> void:
	var p = figures[id]
	if not is_instance_valid(p) or p.puppet:
		return
	p.revive(at, 1.0)
	p._iframes = 1.5
	p.energy = p.stats.max_energy
	p.shield = 0.0
	p.invulnerable = false
	p._safe_pos = at
	p.guard.fresh()
	if id == me():
		wear_mine()
		main.camera.target = p
		main.camera.snap()


## The two Wachten can be changed while one is down.
func wear_mine() -> void:
	fighters[me()].setup.wards = Versus.mine.wards.duplicate()
	figures[me()].guard.wards = Versus.mine.wards.duplicate()


## A player chose something else in the middle of the match.
func on_setup(id: int) -> void:
	if fighters.has(id) and Versus.setups.has(id):
		fighters[id].setup.wards = Versus.setups[id].wards
		if is_instance_valid(figures.get(id)):
			figures[id].guard.wards = fighters[id].setup.wards.duplicate()


## Everybody to their place for the start of a round.
func _place_all() -> void:
	var spots: Array = _lay.spawns
	var seen := [0, 0]
	for id: int in fighters:
		var f: Dictionary = fighters[id]
		if f.gone:
			continue
		var at: Vector2
		if V.teams():
			var k: int = seen[f.team] % (spots.size() / 2)
			seen[f.team] += 1
			at = spots[k] if f.team == 0 else spots[spots.size() - 1 - k]
		else:
			var n: int = fighters.size()
			var spot: int = (int(f.spot) + round_no - 1) % n
			at = spots[int(round(float(spot) * (spots.size() - 1) / maxf(1.0, n - 1)))]
			if n > spots.size():
				at.x += (spot % 3 - 1) * 55.0
		var p = figures[id]
		if p.puppet:
			p.global_position = at
			continue
		_stand_up(id, at + Vector2(0, -4))
		p.overdrive = 0.0
		p.facing = 1.0 if at.x < _lay.length * 0.5 else -1.0
		p.skills.cooldowns.clear()
		p.skills.dismiss_clones()


# ---------------------------------------------------------------------------
# The clock
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	phase_t += delta
	if phase == "fight":
		clock += delta
	for e: Array in feed:
		e[2] -= delta
	feed = feed.filter(func(e: Array) -> bool: return e[2] > 0.0)
	_hold_still()
	_send(delta)
	_expire_clones()
	for id: int in _respawn.keys():
		_respawn[id] -= delta
		if _respawn[id] <= 0.0 or phase != "fight":
			_respawn.erase(id)
			if phase == "fight":
				_stand_up(id, spawn_for(id))
	if phase == "fight" and mode() == "last":
		_rift_hurts(delta)
	_look()
	if is_host():
		_host(delta)
	elif phase == "end" and phase_t > END_TIME + 3.0:
		Versus.end()   # the host's last word got lost


func _process(delta: float) -> void:
	if phase != "fight" or GameFeel.light:
		return
	# (delta can be long after a hiccup: one alone doesn't count for much.)
	_slow_t = maxf(0.0, _slow_t + (minf(delta, 0.1) if delta > 1.0 / SLOW_FPS else -2.0 * delta))
	if _slow_t > SLOW_TIME:
		GameFeel.light = true
		Settings.save_pixels = true


## Nobody moves before the start and after the end.
func _hold_still() -> void:
	var p = main.player
	if not is_instance_valid(p):
		return
	var free: bool = phase in ["fight", "pause"] and main.menu.screen == ""
	if _auto:
		p.inp = _auto.vin
	else:
		p.inp = Input if free else _idle


## The own fighter is played like a bot, too (tests).
func autoplay() -> void:
	if _auto:
		return
	_auto = BotBrain.new()
	_auto.name = "Brain"
	_auto.match_node = self
	main.player.add_child(_auto)


func _set_phase(name: String) -> void:
	phase = name
	phase_t = 0.0
	match name:
		"count":
			Sfx.play("pick", 0.8)
			if round_no == 1:
				var map: Dictionary = VersusMaps.MAPS[V.running.map]
				main.hud.story("%s  ·  %s" % [Lang.t(V.mode().name), Lang.t(map.name)], [Lang.t(V.mode().desc), Lang.t(map.desc)], 5.0)
		"fight":
			clock = 0.0
			main.hud.banner("KÄMPFT!", "", 1.2)
			Sfx.play("warning", 1.4)
		"pause":
			_show_round()
		"end":
			hud.show_result()
			main.touch.release_all()
			main.touch.visible = false
			Sfx.play("victory" if _i_won() else "gameover", 1.0)


func _i_won() -> bool:
	return winner >= 0 and winner == (int(fighters[me()].team) if V.teams() else me()) if fighters.has(me()) else false


func _show_round() -> void:
	main.hud.banner(Lang.t("RUNDE AN %s") % name_of(winner).to_upper() if winner > 0 else Lang.t("UNENTSCHIEDEN"), "", 2.2)


func time_left() -> float:
	return maxf(0.0, {"duel": V.DUEL_TIME, "all": V.ALL_TIME, "fires": V.FIRES_TIME, "last": V.LAST_TIME}[mode()] - clock)


## Letzte Wacht: what is left of the map at that time, x = left, y = right edge.
func rift(at: float) -> Vector2:
	var k := clampf((at - V.LAST_CALM) / (V.LAST_TIME - V.LAST_CALM), 0.0, 1.0)
	var mid: float = _lay.length * 0.5
	var half := lerpf(mid + 60.0, 0.0, k)
	return Vector2(mid - half, mid + half)


func _rift_hurts(delta: float) -> void:
	var r := rift(clock)
	for id: int in figures:
		var p = figures[id]
		if is_instance_valid(p) and not p.puppet and p.is_alive() and (p.global_position.x < r.x or p.global_position.x > r.y):
			drain(p, V.RIFT_HURT * delta)


## Out in Letzte Wacht: we watch someone who still stands.
func _look() -> void:
	if not is_instance_valid(main.player) or main.player.is_alive() or mode() != "last" or phase != "fight" or not fighters[me()].out:
		return
	if not is_instance_valid(_watch) or not _watch.is_alive():
		var by: int = fighters[me()].get("beaten_by", 0)
		_watch = figures.get(by) if is_instance_valid(figures.get(by)) and figures[by].is_alive() else null
		for id: int in figures:
			if _watch == null and is_instance_valid(figures[id]) and figures[id].is_alive():
				_watch = figures[id]
	if _watch:
		main.camera.target = _watch


# ---------------------------------------------------------------------------
# Host: counting
# ---------------------------------------------------------------------------

func _host(delta: float) -> void:
	_state_t -= delta
	match phase:
		"load":
			var all_in := fighters.values().all(func(f: Dictionary) -> bool: return f.bot or f.gone or _ready_ids.has(f.id))
			if (all_in and phase_t > 0.5) or phase_t > LOAD_TIME:
				_go("count")
		"count":
			if phase_t >= V.COUNTDOWN:
				_go("fight")
		"fight":
			if mode() == "fires":
				_count_fires(delta)
			_check_end()
		"pause":
			if phase_t >= V.ROUND_PAUSE:
				round_no += 1
				_place_all()
				_go("count")
		"end":
			if phase_t >= END_TIME:
				_send_state()
				Versus.end()
				return
	if _state_t <= 0.0:
		_send_state()


func _go(name: String) -> void:
	_set_phase(name)
	_send_state()


func _alive_ids() -> Array:
	return fighters.keys().filter(func(id: int) -> bool: return not fighters[id].out and not fighters[id].gone)


func _count_fall(id: int, by: int) -> void:
	fighters[id].falls += 1
	if by != 0 and fighters.has(by):
		if mode() != "duel":
			fighters[by].wins += 1
		if mode() == "fires":
			team_points[fighters[by].team] += 2.0
	if mode() in ["duel", "last"]:
		fighters[id].place = _alive_ids().size()
		fighters[id].out = true
		fighters[id]["beaten_by"] = by


func _count_fires(delta: float) -> void:
	for i in fires.size():
		var n := [0, 0]
		for id: int in figures:
			var p = figures[id]
			if is_instance_valid(p) and p.is_alive() and not fighters[id].gone:
				var d: Vector2 = p.global_position - arena.fire_at(i)
				if absf(d.x) < V.FIRE_REACH and absf(d.y) < 110.0:
					n[fighters[id].team] += 1
		var f: Array = fires[i]
		if (n[0] == 0) != (n[1] == 0):
			var dir := 1.0 if n[0] > 0 else -1.0
			f[1] = clampf(f[1] + dir * delta / V.FIRE_SECONDS * (1.0 + 0.25 * (maxi(n[0], n[1]) - 1)), -1.0, 1.0)
		if absf(f[1]) >= 1.0:
			f[0] = 0 if f[1] > 0.0 else 1
		elif f[0] >= 0 and signf(f[1]) != (1.0 if f[0] == 0 else -1.0):
			f[0] = -1
		if f[0] >= 0:
			team_points[f[0]] += 0.5 * delta


func _check_end() -> void:
	var here := fighters.values().filter(func(f: Dictionary) -> bool: return not f.gone)
	match mode():
		"duel":
			var alive := _alive_ids()
			if alive.size() > 1 and time_left() > 0.0:
				return
			winner = -1
			if alive.size() == 1:
				winner = alive[0]
			elif alive.size() == 2 and absf(figures[alive[0]].hp - figures[alive[1]].hp) >= 1.0:
				winner = alive[0] if figures[alive[0]].hp > figures[alive[1]].hp else alive[1]
			if winner >= 0:
				fighters[winner].wins += 1
			if here.size() < 2 or (winner >= 0 and fighters[winner].wins >= V.DUEL_WINS):
				_go("end")
				return
			for f: Dictionary in here:
				f.out = false
			_go("pause")
		"last":
			var alive := _alive_ids()
			if alive.size() > 1:
				return
			winner = alive[0] if alive.size() == 1 else -1
			for f: Dictionary in here:
				if winner < 0 and f.place == 1:
					winner = f.id   # both fell at once
			if winner >= 0:
				fighters[winner].place = 1
			_go("end")
		"fires":
			var sides := here.map(func(f: Dictionary) -> int: return f.team)
			var done: bool = maxf(team_points[0], team_points[1]) >= V.FIRES_GOAL or time_left() <= 0.0 or not (0 in sides and 1 in sides)
			if done:
				winner = -1 if int(team_points[0]) == int(team_points[1]) else (0 if team_points[0] > team_points[1] else 1)
				_go("end")
		_:
			if time_left() > 0.0 and here.size() > 1:
				return
			var list := ranking()
			winner = list[0].id if list.size() < 2 or list[0].wins != list[1].wins or list[0].falls != list[1].falls else -1
			_go("end")


## Everyone who took part, the best first.
func ranking() -> Array:
	var list := fighters.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if mode() == "last" and a.place != b.place:
			return a.place < b.place
		if a.wins != b.wins:
			return a.wins > b.wins
		if a.falls != b.falls:
			return a.falls < b.falls
		return a.id < b.id)
	return list


func _send_state() -> void:
	_state_t = SEND_STATE_EVERY
	if not Net.is_host():
		return
	var sc := []
	for f: Dictionary in fighters.values():
		sc.append([f.id, f.wins, f.falls, int(f.out), f.place])
	Net.send({"t": "vs", "ph": phase, "pt": snappedf(phase_t, 0.01), "tm": snappedf(clock, 0.01), "rn": round_no, "wi": winner, "sc": sc,
		"te": [int(team_points[0]), int(team_points[1])], "fi": fires.map(func(f: Array) -> Array: return [f[0], snappedf(f[1], 0.01)])})


func _apply_state(m: Dictionary) -> void:
	for s: Array in m.get("sc", []):
		if fighters.has(int(s[0])):
			var f: Dictionary = fighters[int(s[0])]
			f.wins = int(s[1])
			f.falls = int(s[2])
			f.out = int(s[3]) == 1
			f.place = int(s[4])
	winner = int(m.get("wi", -1))
	team_points = [float(m.te[0]), float(m.te[1])]
	for i in mini(fires.size(), m.fi.size()):
		fires[i] = [int(m.fi[i][0]), float(m.fi[i][1])]
	var r := int(m.get("rn", 1))
	if r != round_no:
		round_no = r
		_place_all()
	var ph := String(m.get("ph", phase))
	if ph != phase and ph in ["load", "count", "fight", "pause", "end"]:
		_set_phase(ph)
		phase_t = float(m.get("pt", 0.0))
	if absf(clock - float(m.tm)) > 0.4:
		clock = float(m.tm)


# ---------------------------------------------------------------------------
# Messages
# ---------------------------------------------------------------------------

func _on_message(m: Dictionary) -> void:
	var von := int(m.get("von", 0))
	var t := String(m.get("t", ""))
	if t in FROM_COOP:
		super(m)
		return
	match t:
		"vp":
			for a: Variant in m.get("f", []):
				if a is Array and a.size() >= 12:
					_apply_figure(von, a)
		"vready":
			_ready_ids[von] = true
			if is_host():
				_send_state()
		"vs":
			if von == Net.host_id and not is_host() and m.get("sc") is Array and m.get("te") is Array and m.get("fi") is Array and m.has("tm"):
				_apply_state(m)
		"vh":
			var p = _figure(int(m.get("v", 0)), int(m.get("cl", 0)))
			if is_instance_valid(p) and not p.puppet and fighters.has(int(m.get("a", 0))) and V.HITS.has(m.get("g")):
				m["net"] = true
				m["s"] = clampf(float(m.get("s", 0.0)), 0.0, 0.8)
				_receive(p, m)
		"vres":
			if is_local(int(m.get("a", 0))) and (not m.has("w") or V.WARDS.has(m.w)):
				_on_result(int(m.a), m)
		"ve":
			var p = _figure(int(m.get("v", 0)), int(m.get("cl", 0)))
			if is_instance_valid(p) and not p.puppet and phase == "fight":
				_credit(p, int(m.get("a", 0)))
				p.guard.effect(String(m.get("w", "")), float(m.get("s", 0.0)), Vector2(float(m.get("x", 0)), float(m.get("y", 0))), String(m.get("f", "")))
		"vd":
			_note_fall(int(m.get("v", 0)), int(m.get("by", 0)))
		"pcx":
			var c = remote_clones.get("%d:%d" % [int(m.get("fi", von)), int(m.get("cl", 0))])
			if is_instance_valid(c):
				c.vanish()


func send_fx(d: Dictionary) -> void:
	if Net.is_coop():
		d["t"] = "fx"
		Net.send(d)


func _on_peer_left(id: int) -> void:
	if not fighters.has(id):
		return
	main.hud.banner(Lang.t("SPIELER %d IST WEG") % id, "", 1.6)
	# With the host its bots go, too. Whoever is host now counts on.
	for f: int in fighters:
		if fighters[f].owner != id:
			continue
		fighters[f].gone = true
		fighters[f].out = true
		var p = figures.get(f)
		if is_instance_valid(p):
			p.queue_free()
		figures.erase(f)


# ---------------------------------------------------------------------------
# States, packed small: twelve players send 20 of them per second to each other
# ---------------------------------------------------------------------------

func _send(delta: float) -> void:
	if not Net.is_coop():
		return
	_send_p -= delta
	if _send_p > 0.0:
		return
	_send_p += SEND_PLAYER_EVERY
	_send_c -= 1.0
	var list := []
	for id: int in figures:
		var p = figures[id]
		if not is_instance_valid(p) or p.puppet:
			continue
		list.append(_pack(p))
		if _send_c <= 0.0:   # clones only every second time
			for c in p.clones:
				if is_instance_valid(c) and not c.is_queued_for_deletion():
					list.append(_pack(c))
	if _send_c <= 0.0:
		_send_c = 2.0
	Net.send({"t": "vp", "f": list})


func _pack(p: Node) -> Array:
	var sk = p.skills
	var bits: int = int(p.facing > 0.0) | int(p.state) << 1 | int(p.is_fist()) << 4 | int(p.flying) << 5 | int(p.is_on_floor()) << 6 \
		| int(p.invulnerable or p._iframes > 0.0) << 7 | (p.guard.state_bits() if p.guard else 0) << 8
	var modes := 0
	for i in MODE_BITS.size():
		modes |= int(MODE_BITS[i] in sk.modes) << i
	var a := [p.fighter, p.clone_id if p.is_clone else 0, int(p.global_position.x), int(p.global_position.y), int(p.velocity.x), int(p.velocity.y),
		bits, int(ceil(p.hp)), int(p.shield), int(p.guard.posture) if p.guard else 100, p._combo_index, int(p._attack_time * 100.0)]
	if modes > 0 or sk.charge_t >= 0.0 or sk.powering_up() or sk.beam_on:
		a.append_array([modes, sk.ssj_stage, sk.powerup_target if sk.powering_up() else 0, sk.shadow_count(), int(sk.aim * 100.0), int(sk.charge_t * 100.0), int(sk.charge_amount * 100.0),
			maxi(0, V.CHARGE_SKILLS.find(sk.charge_skill))])
	return a


func _apply_figure(von: int, a: Array) -> void:
	var id := int(a[0])
	if not fighters.has(id) or fighters[id].owner != von:
		return
	var p = figures.get(id)
	if int(a[1]) > 0:
		p = _clone_puppet(id, int(a[1]), Vector2(a[2], a[3]))
	if not is_instance_valid(p) or not p.puppet:
		return
	var bits := int(a[6])
	var more := a.size() >= 19
	var modes := []
	for i in MODE_BITS.size():
		if more and int(a[12]) & (1 << i):
			modes.append(MODE_BITS[i])
	p.net_apply({"x": a[2], "y": a[3], "vx": a[4], "vy": a[5], "f": 1.0 if bits & 1 else -1.0, "s": bits >> 1 & 7, "st": "fist" if bits & 16 else "sword",
		"fl": bits & 32 != 0, "og": bits & 64 != 0, "iv": bits & 128 != 0, "hp": a[7], "sh": a[8], "ci": a[10], "at": float(a[11]) / 100.0,
		"mhp": V.LIFE * (V.CLONE_LIFE if p.is_clone else 1.0), "m": modes, "lv": GameState.level, "fr": MasteryData.fist_reach(GameState.prof_level("fist")),
		"as": p.attack_speed_of(bits & 16 != 0), "sj": GameState.prof_level("super_saiyan"), "kt": MasteryData.kame_tier(GameState.prof_level("kamehameha")),
		"cs": V.CHARGE_SKILLS[clampi(int(a[19]) if a.size() > 19 else 0, 0, V.CHARGE_SKILLS.size() - 1)] if more and int(a[17]) >= 0 else "", "ss": a[13] if more else 0, "pu": a[14] if more else 0, "sd": a[15] if more else 1,
		"ka": float(a[16]) / 100.0 if more else 0.0, "ct": float(a[17]) / 100.0 if more else -1.0, "ca": float(a[18]) / 100.0 if more else 0.0})
	if p.guard:
		p.guard.show_state(bits >> 8, float(a[9]))


func _clone_puppet(id: int, clone: int, at: Vector2) -> Node:
	var key := "%d:%d" % [id, clone]
	_clone_seen[key] = Time.get_ticks_msec()
	var r = remote_clones.get(key)
	if is_instance_valid(r):
		return r
	r = PlayerScene.instantiate()
	r.puppet = true
	r.is_clone = true
	r.net_owner = id
	r.fighter = id
	r.clone_id = clone
	r.position = at
	main.add_child(r)
	add_guard(r)
	remote_clones[key] = r
	return r


## The host ends the match early: the score so far counts.
func stop() -> void:
	if is_host() and phase != "end":
		winner = -1
		_go("end")
