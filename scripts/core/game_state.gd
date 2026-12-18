extends Node
## Autoload "GameState": everything that survives scene reloads:
## current stage, player level / XP and the build (chosen upgrade cards).
## The build is kept across stages and reset on game over.

signal leveled_up(new_level: int)

var stage := 1
var level := 1
var xp := 0
## upgrade id -> how many times it was taken
var build := {}
var k_skill := "energy_shot"
var l_skill := "shockwave"
var evolution := ""          # mode id for U ("" = generic overdrive)
var flags := {}              # shunpo, armament, fusions ...
## Level-ups not yet turned into a card choice (e.g. gained after the boss).
var pending_levels := 0
## Shows the title screen once per app start.
var show_title := true
## Run statistics (for the game over screen).
var kills := 0


func enemy_mult() -> float:
	return 1.0 + EnemyData.STAGE_SCALING * (stage - 1)


func reset() -> void:
	stage = 1
	level = 1
	xp = 0
	build = {}
	k_skill = "energy_shot"
	l_skill = "shockwave"
	evolution = ""
	flags = {}
	pending_levels = 0
	kills = 0


func xp_needed() -> int:
	return SkillData.xp_for_level(level)


## Adds XP and returns how many levels were gained.
func add_xp(amount: int) -> int:
	xp += amount
	var gained := 0
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		gained += 1
		leveled_up.emit(level)
	return gained


## Path level = number of cards taken from that path.
func path_level(path: String) -> int:
	var n := 0
	for id: String in build:
		var u := SkillData.find(id)
		if u.get("path", "") == path:
			n += int(build[id])
	return n


## The path with the most cards (for visuals). "" if none.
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


## Full stat sheet: core player stats + build bonuses.
func compute_stats() -> Dictionary:
	var s: Dictionary = PlayerData.STATS.duplicate()
	s.merge(SkillData.BASE_STATS)
	for id: String in build:
		var u := SkillData.find(id)
		if u.get("kind", "") != "passive":
			continue
		for key: String in u.stats:
			s[key] = s.get(key, 0.0) + float(u.stats[key]) * int(build[id])
	return s


# ---------------------------------------------------------------------------
# Level-up cards
# ---------------------------------------------------------------------------

func _available(u: Dictionary) -> bool:
	if int(build.get(u.id, 0)) >= int(u.max):
		return false
	if u.kind == "active" and (k_skill == u.skill or l_skill == u.skill):
		return false
	if u.has("requires"):
		for p: String in u.requires:
			if path_level(p) < int(u.requires[p]):
				return false
	return true


## Picks `count` different cards, weighted by kind.
func roll_cards(count := 3) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for u: Dictionary in SkillData.UPGRADES:
		if _available(u):
			pool.append(u)
	var picks: Array[Dictionary] = []
	while picks.size() < count and not pool.is_empty():
		var total := 0.0
		for u in pool:
			total += float(SkillData.WEIGHTS.get(u.kind, 1.0))
		var r := randf() * total
		for u in pool:
			r -= float(SkillData.WEIGHTS.get(u.kind, 1.0))
			if r <= 0.0:
				picks.append(u)
				pool.erase(u)
				break
	while picks.size() < count:
		picks.append(SkillData.HEAL_CARD)
	return picks


## Applies a chosen card to the build.
func apply_card(u: Dictionary) -> void:
	if u.kind == "heal":
		return  # handled by the player directly
	build[u.id] = int(build.get(u.id, 0)) + 1
	match u.kind:
		"active":
			var skill: Dictionary = SkillData.SKILLS[u.skill]
			if skill.slot == "K":
				k_skill = u.skill
			else:
				l_skill = u.skill
		"modifier", "fusion":
			flags[u.flag] = true
		"evolution":
			evolution = u.mode


## Skill actually used on K (fusions can upgrade it).
func effective_k() -> String:
	if has_flag("getsuga_kamehameha"):
		return "getsuga_kamehameha"
	return k_skill
