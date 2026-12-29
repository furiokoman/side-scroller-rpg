extends Node
## Autoload "Versus": the room of the versus mode and everyone's setup, and
## what has to happen before and after a match. The match itself: match.gd.
##
## For a match GameState is borrowed: everybody gets the same level and the
## masteries the host has set, nothing of it is ever saved (begin / end).
##
## Messages in the lobby (over Net):
##   vhi     everyone -> all   my setup
##   vlobby  host -> all       mode, map, powers, bots, does a match run?
##   vstart  host -> all       the whole match (VersusData.running), go

signal changed

const FILE := "user://versus.cfg"
const BOT_LEVELS := ["Leicht", "Mittel", "Schwer"]
## Borrowed from GameState for a match.
const BORROWED := ["stage", "level", "xp", "skills", "evolution", "prof", "style", "skill_fusions", "ras_off", "kills", "stats", "tutorial", "show_title"]

## The versus screen is open or a match runs: the co-op stands aside.
var open := false
## What the host has chosen.
var room := {"mode": "all", "map": "square", "powers": VersusData.full_powers(), "bots": 3, "bot_level": 1, "clones": VersusData.CLONES_ROOM.duplicate()}
## Setup of every human player, player number -> setup.
var setups := {}
## Our own setup, kept for the next time.
var mine := VersusData.DEFAULT_SETUP.duplicate(true)
## The host's match runs without us (joined in the middle of it).
var match_runs := false
var match_node: Node      # match.gd while a match runs

var _kept := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	Net.message.connect(_on_message)
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(func(id: int) -> void:
		setups.erase(id)
		changed.emit())
	Net.host_changed.connect(func(_id: int) -> void: _on_new_host())
	Net.status_changed.connect(func() -> void: changed.emit())


# ---------------------------------------------------------------------------
# The room
# ---------------------------------------------------------------------------

func my_id() -> int:
	return maxi(1, Net.spieler) if Net.in_room() else 1


func is_host() -> bool:
	return not Net.is_guest()


## Player numbers of all humans in the room.
func humans() -> Array:
	var out := [my_id()]
	out.append_array(Net.peers.keys())
	out.sort()
	return out


## How many bots really join: the mode needs a minimum and has a maximum.
func bot_count() -> int:
	var m: Dictionary = VersusData.MODES[room.mode]
	var n := humans().size()
	return clampi(int(room.bots), maxi(0, int(m.min) - n), maxi(0, int(m.max) - n))


func fits() -> bool:
	return humans().size() <= int(VersusData.MODES[room.mode].max)


func enter() -> void:
	open = true
	setups[my_id()] = mine
	if Net.is_coop():
		_say_hi()


func leave() -> void:
	open = false
	match_runs = false
	setups.clear()
	if Net.in_room() or Net.state == Net.State.CONNECTING:
		Net.leave()


## The host changes something: everyone sees it.
func set_room(key: String, value: Variant) -> void:
	if not is_host():
		return
	room[key] = value
	var fits_mode := VersusData.maps_for(room.mode)
	if not room.map in fits_mode:
		room.map = VersusData.suggest_map(room.mode, humans().size() + bot_count())
	_save()
	send_lobby()
	changed.emit()


func set_power(id: String, percent: int) -> void:
	var p: Dictionary = room.powers.duplicate()
	for one: String in ([id] if id != "" else p.keys()):
		p[one] = clampi(percent, 0, VersusData.POWER_MAX)
	set_room("powers", p)


func set_clones(key: String, value: int) -> void:
	var c: Dictionary = room.clones.duplicate()
	c[key] = value
	set_room("clones", VersusData.clean_clones(c))


func set_mine(key: String, value: Variant) -> void:
	mine[key] = value
	setups[my_id()] = mine
	_save()
	_say_hi()
	changed.emit()


## Puts a Wacht on, the older one of the two goes.
func pick_ward(id: String) -> void:
	var w: Array = mine.wards.duplicate()
	if id in w:
		return
	w.append(id)
	set_mine("wards", w.slice(-2))


func send_lobby(to := 0) -> void:
	if not Net.is_host() or not open:
		return
	var m := {"t": "vlobby", "r": room, "run": VersusData.on()}
	if to > 0:
		m["an"] = to
	Net.send(m)


func _say_hi() -> void:
	Net.send({"t": "vhi", "su": mine})


func _on_peer_joined(id: int) -> void:
	if open:
		_say_hi.call_deferred()
		send_lobby.call_deferred(id)
	changed.emit()


## The old host is gone. A running match goes on without its bots: everyone
## knows the score, and the new host counts from there (match.gd).
func _on_new_host() -> void:
	if open:
		send_lobby()
	changed.emit()


func _on_message(m: Dictionary) -> void:
	var von := int(m.get("von", 0))
	match String(m.get("t", "")):
		"hello", "vhi":
			if not open:
				return
			if m.t == "vhi":
				setups[von] = VersusData.clean_setup(m.get("su"), VersusData.running.get("powers", {}))
				if match_node:
					match_node.on_setup(von)
			elif Net.is_host():
				send_lobby(von)
			changed.emit()
		"vlobby":
			if von != Net.host_id or not m.get("r") is Dictionary or Demo.on():
				return
			_read_room(m.r)
			match_runs = bool(m.get("run", false))
			if not open:
				enter()
				_to_title()
			changed.emit()
		"vstart":
			if von == Net.host_id and m.get("m") is Dictionary and open and not VersusData.on():
				_start_from(m.m)


func _read_room(r: Dictionary) -> void:
	if VersusData.MODES.has(str(r.get("mode"))):
		room.mode = str(r.mode)
	if VersusMaps.MAPS.has(str(r.get("map"))):
		room.map = str(r.map)
	room.powers = VersusData.clean_powers(r.get("powers"))
	room.clones = VersusData.clean_clones(r.get("clones"))
	room.bots = clampi(int(r.get("bots", 0)), 0, VersusData.MAX_FIGHTERS)
	room.bot_level = clampi(int(r.get("bot_level", 1)), 0, BOT_LEVELS.size() - 1)


# ---------------------------------------------------------------------------
# A match
# ---------------------------------------------------------------------------

## The host starts with everyone who is in the room.
func start() -> void:
	if not is_host() or not fits():
		return
	var run := {"mode": room.mode, "map": room.map, "powers": room.powers.duplicate(), "seed": randi() % 100000,
		"bot_level": room.bot_level, "clones": VersusData.clean_clones(room.get("clones")), "fighters": []}
	for id: int in humans():
		run.fighters.append({"id": id, "owner": id, "bot": false, "setup": VersusData.clean_setup(mine if id == my_id() else setups.get(id), room.powers)})
	for i in bot_count():
		run.fighters.append({"id": 101 + i, "owner": my_id(), "bot": true, "setup": _bot_setup(room.powers)})
	var order: Array = range(run.fighters.size())
	order.shuffle()
	if room.mode == "fires":
		# Teams by turns, so the bots are spread fairly too.
		for i in order.size():
			run.fighters[i]["team"] = i % 2
	for i in order.size():
		run.fighters[i]["spot"] = order[i]
		run.fighters[i]["color"] = i
	Net.send({"t": "vstart", "m": run})
	begin(run)


func _bot_setup(powers: Dictionary) -> Dictionary:
	var evos := VersusData.evolutions(powers)
	var parts := SkillData.FUSION_TRAITS.keys()
	parts.shuffle()
	var wards := VersusData.WARDS.keys()
	wards.shuffle()
	return VersusData.clean_setup({"style": SkillData.STYLES.keys().pick_random(), "evo": evos.pick_random() if not evos.is_empty() else "",
		"fusion": parts.slice(0, 2), "wards": wards.slice(0, 2)}, powers)


## A match from the host: only what makes sense is taken over.
func _start_from(m: Dictionary) -> void:
	if not VersusData.MODES.has(str(m.get("mode"))) or not VersusMaps.MAPS.has(str(m.get("map"))) or not m.get("fighters") is Array:
		return
	var run := {"mode": str(m.mode), "map": str(m.map), "powers": VersusData.clean_powers(m.get("powers")), "seed": int(m.get("seed", 0)),
		"bot_level": int(m.get("bot_level", 1)), "clones": VersusData.clean_clones(m.get("clones")), "fighters": []}
	for f: Variant in m.fighters.slice(0, VersusData.MAX_FIGHTERS):
		if f is Dictionary:
			run.fighters.append({"id": int(f.get("id", 0)), "owner": int(f.get("owner", 0)), "bot": bool(f.get("bot", false)), "team": clampi(int(f.get("team", 0)), 0, 1),
				"spot": int(f.get("spot", 0)), "color": int(f.get("color", 0)), "setup": VersusData.clean_setup(f.get("setup"), run.powers)})
	if run.fighters.any(func(f: Dictionary) -> bool: return f.id == my_id()):
		begin(run)


func begin(run: Dictionary) -> void:
	_kept = {}
	for key: String in BORROWED:
		var v: Variant = GameState.get(key)
		_kept[key] = v.duplicate(true) if v is Array or v is Dictionary else v
	var me: Dictionary = {}
	for f: Dictionary in run.fighters:
		if f.id == my_id():
			me = f.setup
	VersusData.running = run
	GameState.stage = int(VersusMaps.MAPS[run.map].stage)
	GameState.level = VersusData.LEVEL
	GameState.xp = 0
	GameState.ras_off = []
	GameState.show_title = false
	var prof := {}
	for p: Dictionary in VersusData.POWERS:
		prof[p.id] = MasteryData.prof_xp_total(int(run.powers[p.id]))
	GameState.prof = prof
	GameState.skills = SkillData.SKILLS.keys().filter(func(id: String) -> bool: return int(run.powers[id]) > 0)
	wear(me)
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


## Puts our own choice on.
func wear(setup: Dictionary) -> void:
	GameState.style = setup.style
	GameState.evolution = setup.evo
	GameState.skill_fusions = [setup.fusion.duplicate(), []]
	GameState.build_changed.emit()


## The match is over or left: everything is as it was before.
func end() -> void:
	if not VersusData.on():
		return
	VersusData.running = {}
	match_node = null
	for key: String in _kept:
		GameState.set(key, _kept[key])
	_kept = {}
	GameState.build_changed.emit()
	send_lobby.call_deferred()
	_to_title()


func _to_title() -> void:
	GameState.show_title = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------------------------------------------------------------------------

func _load() -> void:
	var c := ConfigFile.new()
	if c.load(FILE) != OK:
		return
	mine = VersusData.clean_setup(c.get_value("versus", "mine", {}))
	var r: Variant = c.get_value("versus", "room", {})
	if r is Dictionary:
		_read_room(r)


func _save() -> void:
	var c := ConfigFile.new()
	c.set_value("versus", "mine", mine)
	c.set_value("versus", "room", room)
	c.save(FILE)
