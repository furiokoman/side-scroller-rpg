extends Node
## Autoload "GameState": everything that survives scene reloads:
## current stage, player level / XP, the learned base skills and the masteries.
## There is nothing to buy: what the player can do follows from the masteries
## (MasteryData.PERKS), and where two of them meet, from both (linked()).

signal leveled_up(new_level: int)
signal build_changed
## A base skill was learned (learn_skill).
signal skill_learned(id: String)
## A discipline (style or skill) reached a new proficiency level.
signal prof_up(id: String, new_level: int)
## The progress was written to the save file.
signal saved

var stage := 1
var level := 1
var xp := 0
## Base skills learned so far (keys of SkillData.SKILLS). Only learn_skill adds.
var skills: Array = []
var evolution := ""          # mode id used by U ("" = generic overdrive)
## Proficiency XP per discipline ("sword", "fist", skill ids). Never capped.
var prof := {}
## Fighting style for the basic combo: "sword" or "fist".
var style := "sword"
## What lies on the fusion buttons (SkillData.FUSION_BUTTONS): one sorted part
## list per slot, [] = empty.
var skill_fusions: Array = [[], []]
## Elements the player took out of the Mahlstrom; all others are in it as
## soon as the mastery has them.
var ras_off: Array = []
## Energy spent since the last Energieniveau XP point (not saved).
var _energy_spent := 0.0
## Fractions of mastery XP left over by PROF_XP_GAIN (not saved).
var _prof_carry := {}
## Shows the title screen once per app start.
var show_title := true
## Run statistics (for the game over screen).
var kills := 0
## Meta statistics (saved).
var runs := 1
var best_stage := 1
## Challenges and daily stage: see scripts/core/challenges.gd.
var challenges := {}
## Erinnerungssplitter found so far (StoryData.memory_id).
var memories: Array = []
## Secrets found per stage: {"7": bits}, one bit per entry of
## ObjectData.secrets().
var secrets := {}
## Scenes of the prologue (PrologueData.SCENES) already done.
var prologue := 0
## Has the ending (stage 20) been shown?
var ending_seen := false
## Counted over all runs, for the statistics of the ending. "time" in
## seconds, "combo" = longest hit streak, "late" = the save is older than
## these counters.
const NO_STATS := {"time": 0.0, "kills": 0, "deaths": 0, "bosses": 0, "combo": 0, "late": false}
var stats := NO_STATS.duplicate()
## Tutorial hints already done (ids from TutorialData.STEPS, saved).
var tutorial: Array = []
## Chosen before the game starts and fixed from then on: a key of
## DifficultyData.LEVELS, "" = not asked yet (new game).
var difficulty := ""
## Asked for right away on the title screen (new game in an empty slot).
var ask_difficulty := false
## Demo: its last boss is beaten. The full version then starts one stage later.
var demo_done := false

const SAVE_PATH := "user://save.cfg"
const DEMO_SAVE_PATH := "user://demo_save.cfg"
## 2: masteries stretched to level 100 (prof XP on a new curve).
## 3: no skill points any more, the masteries unlock everything (_from_tree).
const SAVE_VERSION := 3


func _ready() -> void:
	if Demo.on():
		print("Demo version")   # tests/run_export.sh looks for this line
	load_progress()


func enemy_mult() -> float:
	return 1.0 + EnemyData.STAGE_SCALING * (power_stage() - 1)


## Stage that decides how strong and clever enemies are. Only the daily
## random stage looks like another stage than it is strong.
func power_stage() -> int:
	return 1 if StageData.prologue else int(StageData.daily.get("power", stage))


## Story stage for the save file: the daily stage and the prologue don't touch it.
func saved_stage() -> int:
	if StageData.prologue:
		return _story_stage
	return Challenges.story_stage() if Challenges.daily_running() else stage


## Checkpoints: every CHECKPOINT_EVERY stages (1, 4, 7, ...) a new run can
## start from, once that stage has been reached. Keeps runs from always
## replaying the (by then trivial) first stages.
const CHECKPOINT_EVERY := 3


## Highest checkpoint stage reached so far (1 if none).
func checkpoint() -> int:
	var cp := 1
	while cp + CHECKPOINT_EVERY <= best_stage:
		cp += CHECKPOINT_EVERY
	return cp


## New run after death / "Neuer Run": the tree stays. Starts at stage 1 or
## at a checkpoint (see checkpoint()).
func new_run(start_stage := 1) -> void:
	best_stage = maxi(best_stage, stage)
	stage = clampi(start_stage, 1, best_stage)
	kills = 0
	runs += 1
	save_progress()


## Stage cleared: go on and remember the record.
func next_stage() -> void:
	if Demo.is_last_stage(stage):
		return
	stage += 1
	best_stage = maxi(best_stage, stage)
	save_progress()


## Last boss of the demo beaten.
func finish_demo() -> void:
	demo_done = true
	save_progress()


## Wipes ALL progress (pause menu, needs a second tap).
func reset() -> void:
	Challenges.stop_daily()
	stop_prologue()
	prologue = 0
	challenges = {}
	runs = 1
	best_stage = 1
	demo_done = false
	difficulty = ""
	stage = 1
	level = 1
	xp = 0
	skills = []
	evolution = ""
	prof = {}
	style = "sword"
	skill_fusions = [[], []]
	ras_off = []
	memories = []
	secrets = {}
	ending_seen = false
	stats = NO_STATS.duplicate()
	tutorial = []
	kills = 0
	_energy_spent = 0.0
	_prof_carry = {}
	build_changed.emit()
	save_progress()


## Fixes the difficulty of this save. Once chosen it stays.
func set_difficulty(id: String) -> void:
	if difficulty == "" and DifficultyData.LEVELS.has(id):
		difficulty = id
		save_progress()


func xp_needed() -> int:
	return SkillData.xp_for_level(level)


## Adds XP and returns how many levels were gained. Every level makes the
## player a bit stronger (SkillData.LEVEL_STATS).
func add_xp(amount: int) -> int:
	if level_capped() or VersusData.on():
		return 0
	xp += amount
	var gained := 0
	while xp >= xp_needed() and not level_capped():
		xp -= xp_needed()
		level += 1
		gained += 1
		leveled_up.emit(level)
	if level_capped():
		xp = 0
	if gained > 0:
		build_changed.emit()
		save_progress()
	return gained


## Demo only: no more levels.
func level_capped() -> bool:
	return Demo.on() and level >= Demo.MAX_LEVEL


## Demo only: this mastery doesn't grow any further.
func prof_capped(id: String) -> bool:
	return Demo.on() and prof_level(id) >= Demo.MAX_MASTERY


# ---------------------------------------------------------------------------
# What the player can do
# ---------------------------------------------------------------------------

## THE place where a base skill is learned one by one (prologue.gd).
func learn_skill(id: String) -> void:
	if not SkillData.SKILLS.has(id) or skills.has(id):
		return
	skills.append(id)
	skill_learned.emit(id)
	_wake_evolution()
	build_changed.emit()
	save_progress()


func has_skill(skill: String) -> bool:
	return skills.has(skill)


## Every base skill at once and without a word: whoever plays without the
## prologue (skipped, co-op, an older save) has them too.
func learn_all() -> void:
	if VersusData.on():
		return   # the host has chosen them
	var missing := SkillData.SKILLS.keys().filter(func(id: String) -> bool: return not has_skill(id))
	if missing.is_empty():
		return
	skills.append_array(missing)
	_wake_evolution()
	build_changed.emit()
	save_progress()


## Learned base skills in the order of their buttons.
func learned_actives() -> Array:
	return SkillData.SKILL_BUTTONS.map(func(b: Array) -> String: return b[1]).filter(has_skill)


## Evolutions that are awake: the mastery of their base skill is far enough.
func learned_evolutions() -> Array:
	return WeaveData.EVO_OF.values().filter(has_evolution)


func has_evolution(mode: String) -> bool:
	if VersusData.on():
		return mode in VersusData.evolutions(VersusData.running.powers)
	var skill := WeaveData.skill_of_evo(mode)
	return has_skill(skill) and prof_level(skill) >= WeaveData.EVO_LEVEL


## The first evolution goes on U by itself.
func _wake_evolution() -> void:
	var awake := learned_evolutions()
	if evolution == "" and not awake.is_empty():
		evolution = awake[0]


## Does the player have this strand of the Skilltree at all?
func has_strand(id: String) -> bool:
	if SkillData.SKILLS.has(id):
		return has_skill(id)
	return not SkillData.MODES.has(id) or has_evolution(id)


## Is this crossing of the Skilltree open (WeaveData.CROSSINGS)?
func linked(key: String) -> bool:
	return crossing_open(WeaveData.crossing(key))


func crossing_open(i: int) -> bool:
	if i < 0:
		return false
	var c: Array = WeaveData.CROSSINGS[i]
	var a: String = WeaveData.STRANDS[c[0]]
	var b: String = WeaveData.STRANDS[c[1]]
	return prof_level(a) >= int(c[2]) and prof_level(b) >= int(c[3]) and has_strand(a) and has_strand(b)


## How far a path is trained: 0..100 and beyond (for auras).
func path_level(path: String) -> int:
	if path == "":
		return 0   # nothing trained yet (dominant_path)
	var sum := 0
	for id: String in SkillData.PATH_MASTERIES[path]:
		sum += prof_level(id)
	return sum / SkillData.PATH_MASTERIES[path].size()


## The path trained the most (for visuals). "" in the beginning.
## Worked out once per frame: the player, every partner and every shadow
## clone ask for it while they draw.
func dominant_path() -> String:
	var frame := Engine.get_process_frames()
	if frame == _dominant_frame:
		return _dominant
	var best := ""
	var best_n := 4
	for p: String in SkillData.PATHS:
		var n := path_level(p)
		if n > best_n:
			best = p
			best_n = n
	_dominant = best
	_dominant_frame = frame
	return best


var _dominant := ""
var _dominant_frame := -1


## Full stat sheet: core player stats + player level + masteries.
func compute_stats() -> Dictionary:
	var s: Dictionary = PlayerData.STATS.duplicate()
	s.merge(SkillData.BASE_STATS)
	for key: String in SkillData.LEVEL_STATS:
		s[key] += float(SkillData.LEVEL_STATS[key]) * (level - 1) \
			+ float(SkillData.LEVEL_EARLY_STATS[key]) * (mini(level, SkillData.LEVEL_EARLY) - 1)
	var grown := MasteryData.passive_stats(prof_level)
	for key: String in grown:
		s[key] += float(grown[key])
	s.magnet = minf(s.magnet, SkillData.MAGNET_MAX)
	s.dodge = minf(s.dodge, 0.5)
	if VersusData.on():
		VersusData.level_stats(s)
	return s


# ---------------------------------------------------------------------------
# Proficiency
# ---------------------------------------------------------------------------

## Level from the stored XP (curve: MasteryData.prof_xp_for).
func prof_level(id: String) -> int:
	return MasteryData.prof_level_at(int(prof.get(id, 0)))


## The mastery the clones act on: in a versus match the host decides.
func clone_level() -> int:
	return VersusData.clone_level() if VersusData.on() else prof_level("clones")


## 0..1 progress to the next level.
func prof_progress(id: String) -> float:
	var x := int(prof.get(id, 0))
	var lvl := MasteryData.prof_level_at(x)
	return float(x - MasteryData.prof_xp_total(lvl)) / float(MasteryData.prof_xp_for(lvl))


## Has the mastery of `id` unlocked this ability (MasteryData.PERKS)?
func has_perk(id: String, key: String) -> bool:
	if VersusData.on() and key in VersusData.OFF_PERKS:
		return false
	var need := MasteryData.perk_level(id, key)
	return need >= 0 and prof_level(id) >= need


func prof_mult(id: String) -> float:
	return 1.0 + MasteryData.PROF_DAMAGE_PER_LEVEL * prof_level(id)


func add_prof(id: String, amount: int) -> void:
	if prof_capped(id) or StageData.prologue or VersusData.on():   # straw puppets train nobody
		return
	var before := prof_level(id)
	var gain := amount * MasteryData.PROF_XP_GAIN + float(_prof_carry.get(id, 0.0))
	_prof_carry[id] = gain - floorf(gain)
	prof[id] = int(prof.get(id, 0)) + int(gain)
	if prof_capped(id):
		prof[id] = MasteryData.prof_xp_total(Demo.MAX_MASTERY)
	var after := prof_level(id)
	if after > before:
		# One by one, so no unlock on the way is skipped.
		_wake_evolution()
		for l in range(before + 1, after + 1):
			prof_up.emit(id, l)
		save_progress()


## Masteries the player has.
func disciplines() -> Array:
	return ["sword", "fist", "flight", "energy_mastery"] + learned_actives() + learned_evolutions()


## Energy was spent (skills, beams): trains Energieniveau.
func spend_energy(amount: float) -> void:
	if VersusData.on():
		return
	_energy_spent += amount
	if _energy_spent >= MasteryData.ENERGY_PER_XP:
		var n := int(_energy_spent / MasteryData.ENERGY_PER_XP)
		_energy_spent -= n * MasteryData.ENERGY_PER_XP
		add_prof("energy_mastery", n)


## Energy cost multiplier from Energieniveau.
func energy_cost_mult() -> float:
	return MasteryData.energy_cost_mult(prof_level("energy_mastery"))


# ---------------------------------------------------------------------------
# Mahlstrom elements
# ---------------------------------------------------------------------------

## 1..3 = how strong an element is, 0 = not unlocked yet.
func ras_element_rank(element: String) -> int:
	var lvl := prof_level("rasengan")
	for p: Dictionary in MasteryData.PERKS.rasengan:
		if p.get("element", "") == element and lvl >= int(p.lvl):
			return mini(1 + (lvl - int(p.lvl)) / 25, 3)
	return 0


## The elements in the Mahlstrom right now.
func ras_elements() -> Array:
	return SkillData.RAS_ELEMENTS.keys().filter(func(e: String) -> bool: return not ras_off.has(e) and ras_element_rank(e) > 0)


## Takes an element out of the Mahlstrom or puts it back in.
func toggle_ras_element(element: String) -> void:
	if ras_element_rank(element) <= 0:
		return
	if ras_off.has(element):
		ras_off.erase(element)
	else:
		ras_off.append(element)
	build_changed.emit()
	save_progress()


# ---------------------------------------------------------------------------
# Fusions
# ---------------------------------------------------------------------------

## Fusions are stored as sorted part lists, so [a, b] == [b, a].
static func fusion_key(parts: Array) -> Array:
	var p := parts.duplicate()
	p.sort()
	return p


## Can these base skills, or these evolutions, become one? Every pair of them
## needs its crossing.
func can_fuse(parts: Array) -> bool:
	for i in parts.size():
		for k in i:
			var c := WeaveData.between(parts[i], parts[k])
			if c < 0 or not WeaveData.is_fusion(c) or not crossing_open(c):
				return false
	return parts.size() >= 2


## The fusion on a button, [] = none.
func skill_fusion(slot: int) -> Array:
	return skill_fusions[slot] if slot < skill_fusions.size() else []


## Puts a fusion of base skills on one of the fusion buttons ([] = clears it).
func set_skill_fusion(slot: int, parts: Array) -> bool:
	if not parts.is_empty() and (parts.any(func(id: String) -> bool: return SkillData.MODES.has(id)) or not can_fuse(parts)):
		return false
	var key := fusion_key(parts)
	for i in skill_fusions.size():
		if skill_fusions[i] == key:
			skill_fusions[i] = []
	skill_fusions[slot] = key
	build_changed.emit()
	save_progress()
	return true


## "bankai+gear+super_saiyan": sorted mode ids joined with "+".
func evo_key(parts: Array) -> String:
	return "+".join(fusion_key(parts))


## Puts an evolution on U: one mode, or a fusion of them ("a+b").
func set_evolution(evo: String) -> bool:
	var parts := SkillData.evo_parts(evo)
	if parts.is_empty() or not parts.all(has_evolution) or (parts.size() > 1 and not can_fuse(parts)):
		return false
	evolution = evo_key(parts)
	build_changed.emit()
	save_progress()
	return true


func set_style(s: String) -> void:
	if SkillData.STYLES.has(s):
		style = s
		save_progress()


# ---------------------------------------------------------------------------
# Save / load
# ---------------------------------------------------------------------------

## File of the slot in use. The demo has its own, so it can never overwrite
## the full game.
func save_path() -> String:
	return SaveSlots.path(SaveSlots.current())


## Puts the running game away and goes on with the one in another slot (a new
## one if it is empty). The caller reloads the scene.
func use_slot(slot: int) -> void:
	if slot == SaveSlots.current():
		return
	save_progress()
	SaveSlots.choose(slot)
	var cfg := SaveFile.load_cfg(save_path())
	if cfg:
		_take_over(cfg)
	else:
		reset()


## Has the game in this save been started?
func config_used(cfg: ConfigFile) -> bool:
	return String(cfg.get_value("meta", "difficulty", "")) != "" or _config_progress(cfg)


func _config_progress(cfg: ConfigFile) -> bool:
	return int(cfg.get_value("progress", "level", 1)) > 1 or int(cfg.get_value("meta", "runs", 1)) > 1 \
		or not cfg.get_value("progress", "build", {}).is_empty() or not cfg.get_value("progress", "skills", []).is_empty()


## Saves from before the choice were played on what is now "Mittel".
func config_difficulty(cfg: ConfigFile) -> String:
	var id := String(cfg.get_value("meta", "difficulty", DifficultyData.NORMAL if _config_progress(cfg) else ""))
	return id if DifficultyData.LEVELS.has(id) else ""


func save_progress() -> void:
	if VersusData.on():
		return   # everything here is borrowed (Versus.begin)
	var err := SaveFile.save_cfg(to_config(), save_path())
	if err != OK:
		push_warning("Speichern fehlgeschlagen: %d" % err)
	saved.emit()


## Everything that is saved.
func to_config() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("meta", "runs", runs)
	cfg.set_value("meta", "best_stage", best_stage)
	cfg.set_value("story", "memories", memories)
	cfg.set_value("story", "secrets", secrets)
	cfg.set_value("story", "ending_seen", ending_seen)
	cfg.set_value("story", "prologue", prologue)
	cfg.set_value("stats", "stats", stats)
	cfg.set_value("meta", "tutorial", tutorial)
	cfg.set_value("meta", "demo_done", demo_done)
	cfg.set_value("meta", "difficulty", difficulty)
	# Current stage too, so closing the browser tab doesn't end the run.
	cfg.set_value("progress", "stage", saved_stage())
	cfg.set_value("progress", "level", level)
	cfg.set_value("progress", "challenges", challenges)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "skills", skills)
	cfg.set_value("progress", "evolution", evolution)
	cfg.set_value("progress", "prof", prof)
	cfg.set_value("progress", "style", style)
	cfg.set_value("progress", "skill_fusions", skill_fusions)
	cfg.set_value("progress", "ras_off", ras_off)
	return cfg


func load_progress() -> void:
	var cfg := SaveFile.load_cfg(save_path())
	if cfg:
		_apply(cfg)
		return
	# First start of the full version: go on where the demo ended.
	cfg = null if Demo.on() or SaveSlots.any_used() else SaveFile.load_cfg(DEMO_SAVE_PATH)
	if cfg:
		_apply(cfg)
		save_progress()


## Takes over a save, also one from an older version.
func _apply(cfg: ConfigFile) -> void:
	runs = int(cfg.get_value("meta", "runs", 1))
	best_stage = int(cfg.get_value("meta", "best_stage", 1))
	stage = maxi(1, int(cfg.get_value("progress", "stage", 1)))
	demo_done = bool(cfg.get_value("meta", "demo_done", false))
	difficulty = config_difficulty(cfg)
	if demo_done and not Demo.on():
		# A finished demo came over (its file or its code): on to the next stage.
		stage = maxi(stage, Demo.STAGES + 1)
		demo_done = false
	if Demo.on():
		stage = mini(stage, Demo.STAGES)
		best_stage = mini(best_stage, Demo.STAGES)
	best_stage = maxi(best_stage, stage)
	level = int(cfg.get_value("progress", "level", 1))
	challenges = cfg.get_value("progress", "challenges", {})
	xp = int(cfg.get_value("progress", "xp", 0))
	evolution = String(cfg.get_value("progress", "evolution", ""))
	prof = cfg.get_value("progress", "prof", {})
	if prof.has("aura_burst"):   # merged into Wille der Wacht (haoshoku)
		prof["haoshoku"] = int(prof.get("haoshoku", 0)) + int(prof["aura_burst"])
		prof.erase("aura_burst")
	var version := int(cfg.get_value("meta", "version", 1))
	if version < 2:
		for id: String in prof:
			prof[id] = MasteryData.prof_xp_from_v1(int(prof[id]))
	skills = []
	for id in cfg.get_value("progress", "skills", []):
		if SkillData.SKILLS.has(String(id)) and not skills.has(String(id)):
			skills.append(String(id))
	style = String(cfg.get_value("progress", "style", "sword"))
	if not SkillData.STYLES.has(style):
		style = "sword"
	skill_fusions = [[], []]
	var slot := 0
	for f in cfg.get_value("progress", "skill_fusions", []):
		if not f is Array or slot >= skill_fusions.size():
			continue
		var parts := []
		for part in f:
			var id := "haoshoku" if String(part) == "aura_burst" else String(part)
			if SkillData.FUSION_TRAITS.has(id) and not parts.has(id):
				parts.append(id)
		if parts.size() >= 2:
			skill_fusions[slot] = fusion_key(parts)
		slot += 1
	ras_off = []
	for e in cfg.get_value("progress", "ras_off", []):
		if SkillData.RAS_ELEMENTS.has(String(e)):
			ras_off.append(String(e))
	if version < 3:
		_from_tree(cfg)
	for m in SkillData.evo_parts(evolution):
		if not SkillData.MODES.has(m):
			evolution = ""
	_wake_evolution()
	memories = []
	for m in cfg.get_value("story", "memories", []):
		if (m is int or m is float) and not memories.has(int(m)):
			memories.append(int(m))
	secrets = {}
	var found: Variant = cfg.get_value("story", "secrets", {})
	if found is Dictionary:
		for s: Variant in found:
			if found[s] is int or found[s] is float:
				secrets[str(s)] = int(found[s])
	ending_seen = bool(cfg.get_value("story", "ending_seen", false))
	# Whoever played before there was a prologue goes on without it.
	prologue = int(cfg.get_value("story", "prologue", PrologueData.SCENES.size() if has_progress() else 0))
	stats = NO_STATS.duplicate()
	stats.late = has_progress()   # overwritten by a save that has the counters
	var saved_stats: Dictionary = cfg.get_value("stats", "stats", {})
	for key: String in NO_STATS:
		var v: Variant = saved_stats.get(key)
		if key == "late":
			stats.late = v if v is bool else stats.late
		elif v is int or v is float:   # a save code turns 5.0 into 5
			stats[key] = float(v) if key == "time" else int(v)
	# Whoever played before there was a tutorial doesn't need it.
	tutorial = cfg.get_value("meta", "tutorial", TutorialData.ids() if has_progress() else [])


## Saves from the time of the old skill tree, where nodes were bought. What
## was learned there stays: a mastery that is not far enough for it yet is
## lifted to the level that unlocks it now.
const TREE_NODES := {
	"shunpo": {"getsuga": 25}, "armament": {"fist": 10},
	"evo_bankai": {"getsuga": 50}, "evo_ssj": {"kamehameha": 50}, "evo_sage": {"rasengan": 50}, "evo_gear": {"haoshoku": 50},
	"fusion_gk": {"getsuga": 14, "kamehameha": 14}, "fusion_sr": {"getsuga": 65, "rasengan": 65}, "fusion_sg": {"kamehameha": 65, "haoshoku": 65},
	"ras_wind": {"rasengan": 5}, "ras_fire": {"rasengan": 10}, "ras_lightning": {"rasengan": 15}, "ras_water": {"rasengan": 20}, "ras_earth": {"rasengan": 25},
}


func _from_tree(cfg: ConfigFile) -> void:
	var build: Dictionary = cfg.get_value("progress", "build", {})
	for id: String in SkillData.SKILLS:
		if int(build.get(id, 0)) > 0 and not skills.has(id):
			skills.append(id)
	if int(build.get("aura_burst", 0)) > 0 and not skills.has("haoshoku"):
		skills.append("haoshoku")
	for node: String in TREE_NODES:
		if int(build.get(node, 0)) > 0:
			for id: String in TREE_NODES[node]:
				prof[id] = maxi(int(prof.get(id, 0)), MasteryData.prof_xp_total(int(TREE_NODES[node][id])))
				if SkillData.SKILLS.has(id) and not skills.has(id):
					skills.append(id)
	var chosen: Array = cfg.get_value("progress", "ras_elements", [])
	for e: String in SkillData.RAS_ELEMENTS:
		if int(build.get("ras_" + e, 0)) > 0 and not chosen.has(e):
			ras_off.append(e)


# ---------------------------------------------------------------------------
# Story
# ---------------------------------------------------------------------------

## Takes the next Erinnerungssplitter: [act, index], or [] if there is none
## left for this act.
func find_memory() -> Array:
	var m := StoryData.next_memory(stage, memories)
	if not m.is_empty():
		memories.append(StoryData.memory_id(m[0], m[1]))
		save_progress()
	return m


## Secret number `no` of the running stage. true: found for the first time.
func find_secret(no: int) -> bool:
	if no < 0 or Challenges.daily_running() or StageData.prologue:
		return false
	var bits := int(secrets.get(str(stage), 0))
	if bits & (1 << no):
		return false
	secrets[str(stage)] = bits | (1 << no)
	save_progress()
	return true


## How many secrets of a stage were found.
func secrets_found(st: int) -> int:
	var bits := int(secrets.get(str(st), 0))
	var n := 0
	while bits > 0:
		n += bits & 1
		bits >>= 1
	return n


## The mastery that is the furthest, "" = none left to raise.
func best_mastery() -> String:
	var best := ""
	for id: String in prof:
		if not prof_capped(id) and prof_level(id) < 100 and (best == "" or int(prof[id]) > int(prof[best])):
			best = id
	return best


## The ending can be watched again (also by whoever got past it before it
## existed).
func ending_unlocked() -> bool:
	return ending_seen or best_stage > EndingData.STAGE


# ---------------------------------------------------------------------------
# Prologue
# ---------------------------------------------------------------------------

var _story_stage := 1   # to go back to after the prologue


## Does the story of this save still begin with the prologue? Not for somebody
## who got further in co-op without it.
func prologue_due() -> bool:
	return not PrologueData.done(prologue) and best_stage <= 1


## The caller reloads the scene. Also for watching it again.
func start_prologue() -> void:
	Challenges.stop_daily()
	if not StageData.prologue:
		_story_stage = stage
	StageData.prologue = true
	stage = StageData.PROLOGUE_STAGE


## Back to the story stage.
func stop_prologue() -> void:
	if StageData.prologue:
		StageData.prologue = false
		stage = _story_stage


## Scene it goes on with: a finished prologue starts over.
func prologue_from() -> int:
	return prologue if prologue_due() else 0


func prologue_scene_done(scenes: int) -> void:
	if scenes > prologue:
		prologue = scenes
		save_progress()


## Played to the end or skipped: on with the story, with every base skill.
func finish_prologue(played: bool) -> void:
	stop_prologue()
	prologue = PrologueData.SCENES.size()
	if played:
		for id: String in PrologueData.TAUGHT:
			if not tutorial.has(id):
				tutorial.append(id)
	learn_all()
	save_progress()


# ---------------------------------------------------------------------------
# Tutorial
# ---------------------------------------------------------------------------

## Is the introduction still going on?
func tutorial_running() -> bool:
	return TutorialData.ids(true).any(func(id: String) -> bool: return not tutorial.has(id))


func tutorial_mark(id: String) -> void:
	if not tutorial.has(id):
		tutorial.append(id)
		save_progress()


func tutorial_set(done: Array) -> void:
	tutorial = done.duplicate()
	save_progress()


func has_progress() -> bool:
	return level > 1 or runs > 1 or not skills.is_empty()


# ---------------------------------------------------------------------------
# Taking the save to another device
# ---------------------------------------------------------------------------

## The save that was here before a code replaced it (undo_import).
func _before_import() -> String:
	return SaveSlots.before_import_path(SaveSlots.current())


func save_code() -> String:
	var cfg := to_config()
	cfg.set_value("achievements", "data", Achievements.to_data())   # own file, see there
	return SaveFile.to_code(cfg)


## Checks a pasted text: {"cfg": ConfigFile} or {"error": text for the player}.
func check_code(text: String) -> Dictionary:
	var cfg := SaveFile.from_code(text)
	if cfg == null:
		return {"error": "Darin steckt kein vollständiger Spielstand-Code."}
	if int(cfg.get_value("meta", "version", 1)) > SAVE_VERSION:
		return {"error": "Der Code kommt aus einer neueren Version. Bitte erst das Spiel aktualisieren."}
	if not _same_shape(cfg):
		return {"error": "Mit diesem Code stimmt etwas nicht."}
	return {"cfg": cfg}


## Is every value of the kind this game would have saved?
func _same_shape(cfg: ConfigFile) -> bool:
	var ours := to_config()
	for section in ours.get_sections():
		for key in ours.get_section_keys(section):
			if cfg.has_section_key(section, key) and typeof(cfg.get_value(section, key)) != typeof(ours.get_value(section, key)):
				return false
	if int(cfg.get_value("progress", "level", 0)) < 1:
		return false
	if not Achievements.valid_data(cfg.get_value("achievements", "data", {})):
		return false
	for key: String in ["build", "prof"]:   # build: until version 2
		var ranks: Variant = cfg.get_value("progress", key, {})
		if not ranks is Dictionary or not ranks.values().all(func(v: Variant) -> bool: return v is int):
			return false
	for key: String in ["skills", "ras_off", "ras_elements"]:   # ras_elements: until version 2
		var names: Variant = cfg.get_value("progress", key, [])
		if not names is Array or not names.all(func(v: Variant) -> bool: return v is String):
			return false
	for f in cfg.get_value("progress", "skill_fusions", []):
		if not f is Array or not f.all(func(v: Variant) -> bool: return v is String):
			return false
	return true


## Replaces the progress with a save from check_code. The old one is kept.
func import_save(cfg: ConfigFile) -> bool:
	if SaveFile.save_cfg(to_config(), _before_import()) != OK:
		return false
	_take_over(cfg)
	Achievements.merge(cfg.get_value("achievements", "data", {}))   # stay after undo_import
	return true


func can_undo_import() -> bool:
	return FileAccess.file_exists(_before_import())


func undo_import() -> void:
	var cfg := SaveFile.load_cfg(_before_import())
	if cfg:
		_take_over(cfg)
		for end: String in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(_before_import() + end):
				DirAccess.remove_absolute(_before_import() + end)


func _take_over(cfg: ConfigFile) -> void:
	StageData.daily = {}   # the running daily stage or prologue belongs to the old save
	StageData.prologue = false
	_apply(cfg)
	kills = 0
	_energy_spent = 0.0
	_prof_carry = {}
	build_changed.emit()
	save_progress()
