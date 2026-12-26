extends Node
## Autoload "GameState": everything that survives scene reloads:
## current stage, player level / XP, skill points and the skill tree
## (learned ranks). The build is kept across stages and reset on game over.

signal leveled_up(new_level: int)
signal build_changed
## A discipline (style or skill) reached a new proficiency level.
signal prof_up(id: String, new_level: int)
## The progress was written to the save file.
signal saved

var stage := 1
var level := 1
var xp := 0
var skill_points := 0
## Mastery ranks gained after the whole tree is maxed (endless leveling).
var mastery := 0
## node id -> learned rank
var build := {}
var evolution := ""          # mode id used by U ("" = generic overdrive)
var flags := {}              # shunpo, armament, fusions ...
## Proficiency XP per discipline ("sword", "fist", skill ids). Never capped.
var prof := {}
## Fighting style for the basic combo: "sword" or "fist".
var style := "sword"
## Free skill fusions: [[skill_a, skill_b], ...] (slots 7 / 8).
var skill_fusions: Array = []
## Free evolution fusions: ["bankai+gear", ...] (selectable for U).
var evo_fusions: Array = []
## Elements put into the Mahlstrom (Mahlstrom tree), any number at once.
var ras_elements: Array = []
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
const SAVE_VERSION := 2


func _ready() -> void:
	if Demo.on():
		print("Demo version")   # tests/run_export.sh looks for this line
	load_progress()


func enemy_mult() -> float:
	return 1.0 + EnemyData.STAGE_SCALING * (power_stage() - 1)


## Stage that decides how strong and clever enemies are. Only the daily
## random stage looks like another stage than it is strong.
func power_stage() -> int:
	return int(StageData.daily.get("power", stage))


## Story stage for the save file: the daily stage doesn't touch it.
func saved_stage() -> int:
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
	challenges = {}
	runs = 1
	best_stage = 1
	demo_done = false
	difficulty = ""
	stage = 1
	level = 1
	xp = 0
	skill_points = 0
	mastery = 0
	build = {}
	evolution = ""
	flags = {}
	prof = {}
	style = "sword"
	skill_fusions = []
	evo_fusions = []
	ras_elements = []
	memories = []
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


## Adds XP and returns how many levels were gained. Every level gives skill
## points; once the tree is complete it gives mastery instead.
func add_xp(amount: int) -> int:
	if level_capped():
		return 0
	xp += amount
	var gained := 0
	while xp >= xp_needed() and not level_capped():
		xp -= xp_needed()
		level += 1
		gained += 1
		if tree_complete():
			mastery += 1
		else:
			skill_points += SkillData.POINTS_PER_LEVEL
			if level % SkillData.BONUS_POINT_EVERY == 0:
				skill_points += 1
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


func rank(id: String) -> int:
	return int(build.get(id, 0))


## All ranks a tree has.
func path_ranks(path: String) -> int:
	if not _path_ranks.has(path):
		var n := 0
		for u: Dictionary in SkillData.UPGRADES:
			if u.path == path:
				n += int(u.max)
		_path_ranks[path] = maxi(n, 1)
	return _path_ranks[path]


## Size of each tree. The tree never changes while the game runs.
var _path_ranks := {}


## Points spent in one tree.
func path_level(path: String) -> int:
	var n := 0
	for id: String in build:
		var u := SkillData.find(id)
		if u.get("path", "") == path:
			n += int(build[id])
	return n


## The tree with the largest share learned (for visuals). "" if none.
## Share, not points: the trees differ in size.
## Worked out once per frame: the player, every partner and every shadow
## clone ask for it while they draw.
func dominant_path() -> String:
	var frame := Engine.get_process_frames()
	if frame == _dominant_frame:
		return _dominant
	var best := ""
	var best_n := 0.0
	for p: String in SkillData.PATHS:
		var n := float(path_level(p)) / path_ranks(p)
		if n > best_n:
			best = p
			best_n = n
	_dominant = best
	_dominant_frame = frame
	return best


var _dominant := ""
var _dominant_frame := -1


func has_flag(f: String) -> bool:
	return flags.has(f)


## Learned in the tree, or unlocked by a mastery (SKILLS[...].unlock).
func has_skill(skill: String) -> bool:
	var req: Dictionary = SkillData.SKILLS.get(skill, {}).get("unlock", {})
	if req.is_empty():
		return rank(skill) > 0
	for d: String in req:
		if prof_level(d) < int(req[d]):
			return false
	return true


## Is the node's tier open (enough points in its tree / both trees)?
func tier_open(u: Dictionary) -> bool:
	if u.kind == "fusion":
		for p: String in u.requires:
			if path_level(p) < int(u.requires[p]):
				return false
		return true
	return path_level(u.path) >= SkillData.tier_points(u.path, int(u.tier))


func prof_ok(u: Dictionary) -> bool:
	if u.has("needs_skill") and not has_skill(String(u.needs_skill)):
		return false
	var req: Dictionary = u.get("prof", {})
	for d: String in req:
		if prof_level(d) < int(req[d]):
			return false
	return true


## Shown in the tree: learned, or acquirable (tier open + proficiency met).
func node_visible(u: Dictionary) -> bool:
	return rank(u.id) > 0 or (tier_open(u) and prof_ok(u))


func can_learn(u: Dictionary) -> bool:
	return skill_points > 0 and rank(u.id) < int(u.max) and tier_open(u) and prof_ok(u)


func learn(id: String) -> bool:
	var u := SkillData.find(id)
	if u.is_empty() or not can_learn(u):
		return false
	skill_points -= 1
	build[id] = rank(id) + 1
	match u.kind:
		"modifier", "fusion":
			flags[u.flag] = true
		"evolution":
			if evolution == "":
				evolution = u.mode
		"element":
			if rank(id) == 1 and not ras_elements.has(u.element):
				ras_elements.append(u.element)
	# Points left over after finishing the tree become mastery.
	if tree_complete() and skill_points > 0:
		mastery += skill_points
		skill_points = 0
	build_changed.emit()
	save_progress()
	return true


func tree_complete() -> bool:
	for u: Dictionary in SkillData.UPGRADES:
		if rank(u.id) < int(u.max):
			return false
	return true


## Full stat sheet: core player stats + learned passives + mastery.
func compute_stats() -> Dictionary:
	var s: Dictionary = PlayerData.STATS.duplicate()
	s.merge(SkillData.BASE_STATS)
	for id: String in build:
		var u := SkillData.find(id)
		if u.get("kind", "") != "passive":
			continue
		for key: String in u.stats:
			s[key] = s.get(key, 0.0) + float(u.stats[key]) * int(build[id])
	for key: String in SkillData.MASTERY_STATS:
		s[key] = s.get(key, 0.0) + float(SkillData.MASTERY_STATS[key]) * mastery
	s.max_energy += MasteryData.energy_max_bonus(prof_level("energy_mastery"))
	s.energy_regen_mult += MasteryData.energy_regen_bonus(prof_level("energy_mastery"))
	s.dodge = minf(s.dodge, 0.5)
	return s


# ---------------------------------------------------------------------------
# Proficiency
# ---------------------------------------------------------------------------

## Level from the stored XP (curve: MasteryData.prof_xp_for).
func prof_level(id: String) -> int:
	return MasteryData.prof_level_at(int(prof.get(id, 0)))


## 0..1 progress to the next level.
func prof_progress(id: String) -> float:
	var x := int(prof.get(id, 0))
	var lvl := MasteryData.prof_level_at(x)
	return float(x - MasteryData.prof_xp_total(lvl)) / float(MasteryData.prof_xp_for(lvl))


## Has the mastery of `id` unlocked this ability (MasteryData.PERKS)?
func has_perk(id: String, key: String) -> bool:
	var need := MasteryData.perk_level(id, key)
	return need >= 0 and prof_level(id) >= need


func prof_mult(id: String) -> float:
	return 1.0 + MasteryData.PROF_DAMAGE_PER_LEVEL * prof_level(id)


func add_prof(id: String, amount: int) -> void:
	if prof_capped(id):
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
		for l in range(before + 1, after + 1):
			prof_up.emit(id, l)
		save_progress()


## Disciplines the player has (for the proficiency tab).
func disciplines() -> Array:
	var out := ["sword", "fist", "flight", "energy_mastery"]
	if "super_saiyan" in learned_evolutions():
		out.append("super_saiyan")
	for b: Array in SkillData.SKILL_BUTTONS:
		if has_skill(b[1]):
			out.append(b[1])
	return out


## Energy was spent (skills, beams): trains Energieniveau.
func spend_energy(amount: float) -> void:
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

## Rank of an element node (0 = not learned).
func ras_element_rank(element: String) -> int:
	return rank("ras_" + element)


## Puts a learned element into the Mahlstrom or takes it out.
func toggle_ras_element(element: String) -> void:
	if ras_element_rank(element) <= 0:
		return
	if ras_elements.has(element):
		ras_elements.erase(element)
	else:
		ras_elements.append(element)
	build_changed.emit()
	save_progress()


# ---------------------------------------------------------------------------
# Free fusions
# ---------------------------------------------------------------------------

func learned_actives() -> Array:
	var out := []
	for b: Array in SkillData.SKILL_BUTTONS:
		if has_skill(b[1]):
			out.append(b[1])
	return out


func learned_evolutions() -> Array:
	var out := []
	for u: Dictionary in SkillData.UPGRADES:
		if u.kind == "evolution" and rank(u.id) > 0:
			out.append(u.mode)
	return out


## Fusions are stored as sorted part lists, so [a, b] == [b, a].
static func fusion_key(parts: Array) -> Array:
	var p := parts.duplicate()
	p.sort()
	return p


func has_skill_fusion(parts: Array) -> bool:
	return skill_fusions.has(fusion_key(parts))


func can_fuse_skills(parts: Array) -> bool:
	if parts.size() < 2 or skill_fusions.size() >= SkillData.SKILL_FUSION_SLOTS:
		return false
	var seen := {}
	for p: String in parts:
		if seen.has(p) or not has_skill(p) or not SkillData.FUSION_TRAITS.has(p):
			return false
		seen[p] = true
	return not has_skill_fusion(parts) and skill_points >= SkillData.fusion_price(parts.size())


func fuse_skills(parts: Array) -> bool:
	if not can_fuse_skills(parts):
		return false
	skill_points -= SkillData.fusion_price(parts.size())
	skill_fusions.append(fusion_key(parts))
	build_changed.emit()
	save_progress()
	return true


## Dissolving gives half the price back (the rest is the cost of trying).
func remove_skill_fusion(index: int) -> void:
	if index >= 0 and index < skill_fusions.size():
		skill_points += SkillData.fusion_price(skill_fusions[index].size()) / 2
		skill_fusions.remove_at(index)
		build_changed.emit()
		save_progress()


## "bankai+gear+super_saiyan": sorted mode ids joined with "+".
func evo_key(parts: Array) -> String:
	var p := parts.duplicate()
	p.sort()
	return "+".join(p)


## Any 2 or more different learned evolutions, not fused like this before.
func can_fuse_evos(parts: Array) -> bool:
	if parts.size() < 2:
		return false
	var seen := {}
	for m: String in parts:
		if seen.has(m) or not m in learned_evolutions():
			return false
		seen[m] = true
	return not evo_fusions.has(evo_key(parts)) and skill_points >= SkillData.evo_fusion_price(parts.size())


func fuse_evos(parts: Array) -> bool:
	if not can_fuse_evos(parts):
		return false
	skill_points -= SkillData.evo_fusion_price(parts.size())
	var key := evo_key(parts)
	evo_fusions.append(key)
	evolution = key
	build_changed.emit()
	save_progress()
	return true


## Every U choice the player owns: single evolutions + fused ones.
func evolution_choices() -> Array:
	return learned_evolutions() + evo_fusions


func set_evolution(evo: String) -> void:
	if evo in evolution_choices():
		evolution = evo
		build_changed.emit()
		save_progress()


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
		or not cfg.get_value("progress", "build", {}).is_empty()


## Saves from before the choice were played on what is now "Mittel".
func config_difficulty(cfg: ConfigFile) -> String:
	var id := String(cfg.get_value("meta", "difficulty", DifficultyData.NORMAL if _config_progress(cfg) else ""))
	return id if DifficultyData.LEVELS.has(id) else ""


func save_progress() -> void:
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
	cfg.set_value("story", "ending_seen", ending_seen)
	cfg.set_value("stats", "stats", stats)
	cfg.set_value("meta", "tutorial", tutorial)
	cfg.set_value("meta", "demo_done", demo_done)
	cfg.set_value("meta", "difficulty", difficulty)
	# Current stage too, so closing the browser tab doesn't end the run.
	cfg.set_value("progress", "stage", saved_stage())
	cfg.set_value("progress", "level", level)
	cfg.set_value("progress", "challenges", challenges)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "skill_points", skill_points)
	cfg.set_value("progress", "mastery", mastery)
	cfg.set_value("progress", "build", build)
	cfg.set_value("progress", "evolution", evolution)
	cfg.set_value("progress", "prof", prof)
	cfg.set_value("progress", "style", style)
	cfg.set_value("progress", "skill_fusions", skill_fusions)
	cfg.set_value("progress", "evo_fusions", evo_fusions)
	cfg.set_value("progress", "ras_elements", ras_elements)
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
	skill_points = int(cfg.get_value("progress", "skill_points", 0))
	mastery = int(cfg.get_value("progress", "mastery", 0))
	evolution = String(cfg.get_value("progress", "evolution", ""))
	build = {}
	flags = {}
	var saved: Dictionary = cfg.get_value("progress", "build", {})
	var refund := 0
	# Update: Aura-Schub was merged into Wille der Wacht (haoshoku).
	if saved.has("aura_burst"):
		if int(saved.get("haoshoku", 0)) == 0:
			saved["haoshoku"] = 1
			refund -= 1   # the aura point now pays for Wille der Wacht
		saved.erase("aura_burst")
		refund += 1
	for id: String in saved:
		var u := SkillData.find(id)
		if u.is_empty():
			refund += int(saved[id])   # node removed in an update: give the points back
			continue
		var r := mini(int(saved[id]), int(u.max))
		refund += int(saved[id]) - r
		build[id] = r
		if u.kind in ["modifier", "fusion"]:
			flags[u.flag] = true
	skill_points += refund
	prof = cfg.get_value("progress", "prof", {})
	if prof.has("aura_burst"):
		prof["haoshoku"] = int(prof.get("haoshoku", 0)) + int(prof["aura_burst"])
		prof.erase("aura_burst")
	if int(cfg.get_value("meta", "version", 1)) < 2:
		for id: String in prof:
			prof[id] = MasteryData.prof_xp_from_v1(int(prof[id]))
	# Update: clones left the tree and come with the Energieniveau. Whoever had
	# learned them keeps them: lift the mastery to the unlock level if needed.
	if int(saved.get("clones", 0)) > 0:
		var clone_req: Dictionary = SkillData.SKILLS["clones"].unlock
		for d: String in clone_req:
			prof[d] = maxi(int(prof.get(d, 0)), MasteryData.prof_xp_total(int(clone_req[d])))
	style = String(cfg.get_value("progress", "style", "sword"))
	if not SkillData.STYLES.has(style):
		style = "sword"
	skill_fusions = []
	for f in cfg.get_value("progress", "skill_fusions", []):
		if not f is Array or f.size() < 2 or skill_fusions.size() >= SkillData.SKILL_FUSION_SLOTS:
			continue
		var parts := []
		for part in f:
			var id := "haoshoku" if String(part) == "aura_burst" else String(part)
			if SkillData.FUSION_TRAITS.has(id) and not parts.has(id):
				parts.append(id)
		if parts.size() >= 2:
			skill_fusions.append(fusion_key(parts))
		else:
			skill_points += SkillData.fusion_price(f.size())   # merged away: refund
	evo_fusions = []
	for e in cfg.get_value("progress", "evo_fusions", []):
		var ok := true
		for m in String(e).split("+"):
			ok = ok and SkillData.MODES.has(m)
		if ok:
			evo_fusions.append(String(e))
	for m in evolution.split("+"):
		if evolution != "" and not SkillData.MODES.has(m):
			evolution = ""
	ras_elements = []
	for e in cfg.get_value("progress", "ras_elements", []):
		if SkillData.RAS_ELEMENTS.has(String(e)) and ras_element_rank(String(e)) > 0:
			ras_elements.append(String(e))
	memories = []
	for m in cfg.get_value("story", "memories", []):
		if (m is int or m is float) and not memories.has(int(m)):
			memories.append(int(m))
	ending_seen = bool(cfg.get_value("story", "ending_seen", false))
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


## The ending can be watched again (also by whoever got past it before it
## existed).
func ending_unlocked() -> bool:
	return ending_seen or best_stage > EndingData.STAGE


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
	return level > 1 or runs > 1 or not build.is_empty()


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
	for key: String in ["build", "prof"]:
		for v in cfg.get_value("progress", key, {}).values():
			if not v is int:
				return false
	for key: String in ["evo_fusions", "ras_elements"]:
		for v in cfg.get_value("progress", key, []):
			if not v is String:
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
	StageData.daily = {}   # the running daily stage belongs to the old save
	_apply(cfg)
	kills = 0
	_energy_spent = 0.0
	_prof_carry = {}
	build_changed.emit()
	save_progress()
