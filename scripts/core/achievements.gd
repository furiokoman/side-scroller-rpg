extends Node
## Autoload "Achievements": unlocks the entries of AchievementData, keeps the
## counters they need and saves both in their own file (they stay when the
## progress is wiped). Works everywhere; on Steam every unlock is also passed
## on to Steam (SteamBridge).
##
##   Achievements.add("kills")        counts up
##   Achievements.best("combo", 42)   keeps the highest value
##   Achievements.unlock("FIRST_WAVE") directly (normally the conditions do it)

signal unlocked(def: Dictionary)

const Toast := preload("res://scripts/ui/achievement_toast.gd")
const SAVE_PATH := "user://achievements.cfg"
## Conditions are looked at this often after something changed.
const CHECK_EVERY := 0.5
const MASTER_LEVEL := 100

## id -> unix time of the unlock.
var done := {}
var stats := {}

var _toast: CanvasLayer
var _dirty := false
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_toast = Toast.new()
	add_child(_toast)
	GameState.build_changed.connect(touch)
	GameState.leveled_up.connect(func(_l: int) -> void: touch())
	GameState.prof_up.connect(func(_id: String, _l: int) -> void: touch())
	GameState.saved.connect(_on_progress_saved)
	_load()
	# Whatever an older save already reached comes in one go, with one note.
	_catch_up(done.size())


## Unlocks what is already reached, with one note for everything since `before`.
func _catch_up(before: int) -> void:
	_check(true)
	if done.size() > before:
		_save()
		_toast.note(Lang.t("%d Errungenschaften nachgetragen") % (done.size() - before), "Pausenmenü: Errungenschaften")


func _process(delta: float) -> void:
	_wait -= delta
	if _dirty and _wait <= 0.0:
		_dirty = false
		_wait = CHECK_EVERY
		if VersusData.on():
			return   # GameState is borrowed
		_check(false)


## Something changed: look at the conditions soon.
func touch() -> void:
	_dirty = true


func add(stat: String, amount := 1) -> void:
	if VersusData.on():
		return
	stats[stat] = int(stats.get(stat, 0)) + amount
	touch()


func best(stat: String, value: int) -> void:
	if not VersusData.on() and value > int(stats.get(stat, 0)):
		stats[stat] = value
		touch()


func is_done(id: String) -> bool:
	return done.has(id)


## silent: no message on screen (already known from an older save or Steam).
func unlock(id: String, silent := false) -> void:
	var def := AchievementData.find(id)
	if def.is_empty() or done.has(id):
		return
	done[id] = int(Time.get_unix_time_from_system())
	SteamBridge.unlock(id)
	unlocked.emit(def)
	if silent:
		return
	_save()
	# Steam shows its own message.
	if not SteamBridge.on:
		_toast.note(String(def.name), String(def.desc), true)


func _check(silent: bool) -> void:
	if Demo.on():
		return   # Steam: only the full game has achievements; they come with the save
	for a: Dictionary in AchievementData.LIST:
		if done.has(a.id):
			continue
		var p := progress(a)
		if p.y > 0 and p.x >= p.y:
			unlock(a.id, silent)


## (reached, needed) for the condition of an entry; needed 0 = none.
func progress(a: Dictionary) -> Vector2i:
	var c: Dictionary = a["if"]
	if c.is_empty():
		return Vector2i.ZERO
	var kind: String = c.keys()[0]
	var v = c[kind]
	match kind:
		"beat":
			return Vector2i(maxi(GameState.best_stage - 1, int(stats.get("beaten", 0))), v)
		"level":
			return Vector2i(GameState.level, v)
		"runs":
			return Vector2i(GameState.runs, v)
		"prof":
			return Vector2i(GameState.prof_level(v[0]), v[1])
		"masters":
			var n := 0
			for id: String in GameState.prof:
				n += int(GameState.prof_level(id) >= MASTER_LEVEL)
			return Vector2i(n, v)
		"skill":
			return Vector2i(int(GameState.has_skill(v)), 1)
		"evo":
			return Vector2i(int(v in GameState.learned_evolutions()), 1)
		"evos":
			return Vector2i(GameState.learned_evolutions().size(), v)
		"crossings":
			return Vector2i(range(WeaveData.CROSSINGS.size()).filter(GameState.crossing_open).size(), v)
		"evo_fusions":
			return Vector2i(int(SkillData.evo_parts(GameState.evolution).size() > 1), v)
		"elements":
			var n := 0
			for e: String in SkillData.RAS_ELEMENTS:
				n += int(GameState.ras_element_rank(e) > 0)
			return Vector2i(n, v)
		"memories":
			return Vector2i(GameState.memories.size(), StoryData.memory_total())
		"tree":
			return Vector2i(int(range(WeaveData.CROSSINGS.size()).all(GameState.crossing_open)), 1)
		"stat":
			return Vector2i(int(stats.get(v[0], 0)), v[1])
	push_error("Achievement %s: unknown condition %s" % [a.id, kind])
	return Vector2i.ZERO


# ---------------------------------------------------------------------------
# Save / load
# ---------------------------------------------------------------------------

## For the save code: what another device has to know.
func to_data() -> Dictionary:
	return {"done": done, "stats": stats}


## Is this something to_data could have made?
static func valid_data(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key: String in ["done", "stats"]:
		var part: Variant = data.get(key, {})
		if not part is Dictionary:
			return false
		for name: Variant in part:
			if not name is String or not part[name] is int:
				return false
	return true


## Adds what was reached on another device. Nothing from here gets lost: the
## earlier unlock and the higher counter win, so the same code can come twice.
func merge(data: Dictionary) -> void:
	var before := done.size()
	var theirs: Dictionary = data.get("done", {})
	for id: String in theirs:
		unlock(id, true)   # ignores entries this version doesn't know
		if done.has(id):
			done[id] = mini(done[id], theirs[id])
	var counts: Dictionary = data.get("stats", {})
	for stat: String in counts:
		best(stat, counts[stat])
	_catch_up(before)
	_save()


func _on_progress_saved() -> void:
	touch()
	_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("achievements", "done", done)
	cfg.set_value("achievements", "stats", stats)
	var err := SaveFile.save_cfg(cfg, SAVE_PATH)
	if err != OK:
		push_warning("Errungenschaften nicht gespeichert: %d" % err)


func _load() -> void:
	var cfg := SaveFile.load_cfg(SAVE_PATH)
	if cfg == null:
		return
	done = cfg.get_value("achievements", "done", {})
	stats = cfg.get_value("achievements", "stats", {})
