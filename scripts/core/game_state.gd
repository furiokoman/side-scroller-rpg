extends Node
## Autoload "GameState": everything that survives scene reloads:
## current stage, player level / XP, skill points and the skill tree
## (learned ranks). The build is kept across stages and reset on game over.

signal leveled_up(new_level: int)
signal build_changed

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
## Shows the title screen once per app start.
var show_title := true
## Run statistics (for the game over screen).
var kills := 0
## Meta statistics (saved).
var runs := 1
var best_stage := 1

const SAVE_PATH := "user://save.cfg"
const SAVE_VERSION := 1


func _ready() -> void:
	load_progress()


func enemy_mult() -> float:
	return 1.0 + EnemyData.STAGE_SCALING * (stage - 1)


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
	stage = clampi(start_stage, 1, checkpoint())
	kills = 0
	runs += 1
	save_progress()


## Stage cleared: go on and remember the record.
func next_stage() -> void:
	stage += 1
	best_stage = maxi(best_stage, stage)
	save_progress()


## Wipes ALL progress (pause menu, needs a second tap).
func reset() -> void:
	runs = 1
	best_stage = 1
	stage = 1
	level = 1
	xp = 0
	skill_points = 0
	mastery = 0
	build = {}
	evolution = ""
	flags = {}
	kills = 0
	build_changed.emit()
	save_progress()


func xp_needed() -> int:
	return SkillData.xp_for_level(level)


## Adds XP and returns how many levels were gained. Every level gives skill
## points; once the tree is complete it gives mastery instead.
func add_xp(amount: int) -> int:
	xp += amount
	var gained := 0
	while xp >= xp_needed():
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
	if gained > 0:
		build_changed.emit()
		save_progress()
	return gained


func rank(id: String) -> int:
	return int(build.get(id, 0))


## Points spent in one tree.
func path_level(path: String) -> int:
	var n := 0
	for id: String in build:
		var u := SkillData.find(id)
		if u.get("path", "") == path:
			n += int(build[id])
	return n


## The tree with the most points (for visuals). "" if none.
func dominant_path() -> String:
	var best := ""
	var best_n := 0
	for p: String in SkillData.PATHS:
		var n := path_level(p)
		if n > best_n:
			best = p
			best_n = n
	return best


func has_flag(f: String) -> bool:
	return flags.has(f)


func has_skill(skill: String) -> bool:
	return rank(skill) > 0


## Is the node's tier open (enough points in its tree / both trees)?
func tier_open(u: Dictionary) -> bool:
	if u.kind == "fusion":
		for p: String in u.requires:
			if path_level(p) < int(u.requires[p]):
				return false
		return true
	return path_level(u.path) >= int(SkillData.TIER_POINTS.get(int(u.tier), 0))


func can_learn(u: Dictionary) -> bool:
	return skill_points > 0 and rank(u.id) < int(u.max) and tier_open(u)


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


## Total and spent points, for the tree screen.
func total_ranks() -> int:
	var n := 0
	for u: Dictionary in SkillData.UPGRADES:
		n += int(u.max)
	return n


func spent_ranks() -> int:
	var n := 0
	for id: String in build:
		n += int(build[id])
	return n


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
	s.dodge = minf(s.dodge, 0.5)
	return s


## Skill actually fired by a button (fusions can upgrade it).
func effective_skill(skill: String) -> String:
	if skill == "getsuga" and has_flag("getsuga_kamehameha"):
		return "getsuga_kamehameha"
	return skill


# ---------------------------------------------------------------------------
# Save / load
# ---------------------------------------------------------------------------

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", SAVE_VERSION)
	cfg.set_value("meta", "runs", runs)
	cfg.set_value("meta", "best_stage", best_stage)
	# Current stage too, so closing the browser tab doesn't end the run.
	cfg.set_value("progress", "stage", stage)
	cfg.set_value("progress", "level", level)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "skill_points", skill_points)
	cfg.set_value("progress", "mastery", mastery)
	cfg.set_value("progress", "build", build)
	cfg.set_value("progress", "evolution", evolution)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Speichern fehlgeschlagen: %d" % err)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	runs = int(cfg.get_value("meta", "runs", 1))
	best_stage = int(cfg.get_value("meta", "best_stage", 1))
	stage = maxi(1, int(cfg.get_value("progress", "stage", 1)))
	best_stage = maxi(best_stage, stage)
	level = int(cfg.get_value("progress", "level", 1))
	xp = int(cfg.get_value("progress", "xp", 0))
	skill_points = int(cfg.get_value("progress", "skill_points", 0))
	mastery = int(cfg.get_value("progress", "mastery", 0))
	evolution = String(cfg.get_value("progress", "evolution", ""))
	build = {}
	flags = {}
	var saved: Dictionary = cfg.get_value("progress", "build", {})
	var refund := 0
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
	if evolution != "" and not SkillData.MODES.has(evolution):
		evolution = ""


func has_progress() -> bool:
	return level > 1 or runs > 1 or not build.is_empty()
