extends Node
## Autoload "Challenges": watches the running stage for the challenges
## (ChallengeData.CHALLENGES), remembers which ones are done, and starts and
## ends the daily random stage.
##
## The record lives in GameState.challenges and is saved with everything else:
##   done      {"stage": [challenge ids]}
##   times     {"stage": best time in seconds}
##   daily     {day, cleared, best}: today's stage. `cleared` is kept, so the
##             stage doesn't change when the player beats a story stage.
##   last_day, streak, dailies: day of the last win, wins in a row, all wins
##
## Both are for playing alone: in co-op the partners would do the work.

signal challenge_done(id: String, stage: int)
## A daily stage was won for the first time that day.
signal daily_done(streak: int, total: int)

## Set by begin_stage: the running stage's player and director.
var player: Node
var director: Node

var _time := 0.0
var _hurt := false            # took damage in the boss fight
var _used_skill := false      # ... or used more than the basic combo
var _crystals := 0
var _in_boss := false
var _finished := false
## Story stage and kill count to go back to after the daily stage.
var _story_stage := 1
var _story_kills := 0


func _ready() -> void:
	GameState.saved.connect(_count_for_achievements)


## With every save, so a record from before the achievements or from a save
## code counts too. (Data: the "stat" conditions in data/achievement_data.gd.)
func _count_for_achievements() -> void:
	Achievements.best("flawless", count("flawless"))
	Achievements.best("full_stages", full_stages())
	Achievements.best("challenges", count())
	Achievements.best("dailies", dailies())
	Achievements.best("daily_streak", _num("streak"))


## A stage was loaded (main.gd).
func begin_stage(p: Node, d: Node) -> void:
	player = p
	director = d
	_time = 0.0
	_hurt = false
	_used_skill = false
	_crystals = 0
	_in_boss = false
	_finished = false
	player.damaged.connect(func(amount: int) -> void:
		if amount > 0 and _in_boss:
			_hurt = true)
	director.boss_spawned.connect(func(_boss: Node) -> void: _in_boss = true)


func _physics_process(delta: float) -> void:
	# Paused menus stop this node too, so they don't cost time.
	if _finished or GameState.show_title or not is_instance_valid(player) or not player.is_alive():
		return
	_time += delta
	if _in_boss and not _used_skill:
		# Things that go on by themselves once they were started.
		var sk: Node = player.skills
		_used_skill = sk.mode != "" or (not SealData.swingless(GameState.stage) and (sk.beam_on or not player.clones.is_empty()))


## The player (not a clone) paid for a skill (skills_base.gd).
func skill_used() -> void:
	if _in_boss and not SealData.swingless(GameState.stage):
		_used_skill = true


func crystal_taken() -> void:
	_crystals += 1


## Do challenges count right now?
func active() -> bool:
	return not daily_running() and not Net.is_coop()


## Is this challenge still possible in the running stage?
func open_now(id: String) -> bool:
	match id:
		"flawless":
			return not _hurt
		"pure":
			return not _used_skill
		"swift":
			return _time <= par_time(GameState.stage)
	return true


## For the HUD during the boss fight: [text, still possible] for the two that
## are decided there, without the ones already done.
func live_rows() -> Array:
	var out := []
	if not _in_boss or _finished or not active():
		return out
	for c: Dictionary in ChallengeData.CHALLENGES:
		if c.has("live") and not is_done(GameState.stage, c.id):
			out.append([c.swingless_live if c.id == "pure" and SealData.swingless(GameState.stage) else c.live, open_now(c.id)])
	return out


## The boss is beaten. Returns the result rows for the victory screen:
## [{id, name, desc, ok, new}], [] in co-op and in the daily stage.
func finish_stage() -> Array:
	if _finished:
		return []
	_finished = true
	if not active():
		return []
	var stage := GameState.stage
	var best := best_time(stage)
	if best <= 0.0 or _time < best:
		_dict("times")[str(stage)] = snappedf(_time, 0.1)
	var rows := []
	for c: Dictionary in ChallengeData.CHALLENGES:
		var ok := open_now(c.id)
		if c.id == "crystals":
			ok = _crystals >= (StageData.story_layout(stage).shards as Array).size()
		var fresh := ok and not is_done(stage, c.id)
		if fresh:
			var done := _dict("done")
			if not done.has(str(stage)):
				done[str(stage)] = []
			done[str(stage)].append(c.id)
			challenge_done.emit(c.id, stage)
		rows.append({"id": c.id, "name": c.name, "desc": desc(c.id, stage), "ok": ok or is_done(stage, c.id), "new": fresh})
	GameState.save_progress()
	return rows


func run_time() -> float:
	return _time


## XP for one challenge of a stage.
func reward(stage: int) -> int:
	return int(round(ChallengeData.CHALLENGE_XP * (1.0 + EnemyData.STAGE_SCALING * (stage - 1))))


# ---------------------------------------------------------------------------
# Record
# ---------------------------------------------------------------------------

func _dict(key: String) -> Dictionary:
	if not GameState.challenges.get(key) is Dictionary:
		GameState.challenges[key] = {}
	return GameState.challenges[key]


func _num(key: String) -> int:
	return int(GameState.challenges.get(key, 0))


func is_done(stage: int, id: String) -> bool:
	return id in _dict("done").get(str(stage), [])


## Challenges done in all stages; with an id only that one.
func count(id := "") -> int:
	var n := 0
	for list: Array in _dict("done").values():
		n += list.size() if id == "" else list.count(id)
	return n


## Stages with every challenge done.
func full_stages() -> int:
	var n := 0
	for list: Array in _dict("done").values():
		if list.size() >= ChallengeData.CHALLENGES.size():
			n += 1
	return n


## Seconds, 0 = never finished (since this is counted).
func best_time(stage: int) -> float:
	return float(_dict("times").get(str(stage), 0.0))


## Time limit of "swift": enemies that take longer to beat give more time.
func par_time(stage: int) -> float:
	return ChallengeData.par_time(stage) * maxf(1.0, DifficultyData.val("hp"))


func desc(id: String, stage: int) -> String:
	var c := ChallengeData.find(id)
	var text := Lang.t(c.swingless if id == "pure" and SealData.swingless(stage) else c.desc)
	return text % ChallengeData.time_text(par_time(stage)) if "%s" in text else text


# ---------------------------------------------------------------------------
# Daily stage
# ---------------------------------------------------------------------------

func daily_unlocked() -> bool:
	return GameState.best_stage >= ChallengeData.DAILY_FROM_STAGE


func daily_running() -> bool:
	return not StageData.daily.is_empty()


## Today's stage. Stays the same all day, whatever happens in the story.
func today() -> Dictionary:
	var rec := _dict("daily")
	var day := ChallengeData.today()
	if int(rec.get("day", -1)) != day:
		rec.clear()
		rec["day"] = day
		rec["cleared"] = maxi(GameState.best_stage - 1, 1)
		rec["best"] = 0.0
	return ChallengeData.daily(day, int(rec.cleared))


## Best time of today's stage in seconds, 0 = not beaten yet.
func today_best() -> float:
	today()
	return float(_dict("daily").best)


## Days in a row, up to today or yesterday.
func streak() -> int:
	return _num("streak") if ChallengeData.today() - _num("last_day") <= 1 else 0


func dailies() -> int:
	return _num("dailies")


## Switches to today's stage; the caller reloads the scene. The story waits
## where it is (GameState.saved_stage).
func start_daily() -> bool:
	if not daily_unlocked() or Net.in_room():
		return false
	if not daily_running():
		_story_stage = GameState.stage
		_story_kills = GameState.kills
	StageData.daily = today()
	GameState.stage = int(StageData.daily.look)
	GameState.kills = 0
	return true


## Back to the story stage; the caller reloads the scene.
func stop_daily() -> void:
	if not daily_running():
		return
	StageData.daily = {}
	GameState.stage = _story_stage
	GameState.kills = _story_kills


func story_stage() -> int:
	return _story_stage


## The daily boss is beaten: {time, best, record, xp, streak}. XP only for the
## first win of the day (and not for a clock that was set back).
func finish_daily() -> Dictionary:
	var rec := _dict("daily")
	var d: Dictionary = StageData.daily
	var out := {"time": _time, "record": false, "xp": 0}
	# Started before midnight: the day it was started counts.
	if int(rec.get("day", -1)) != int(d.day):
		rec.clear()
		rec["day"] = int(d.day)
		rec["cleared"] = int(d.power)
		rec["best"] = 0.0
	if float(rec.best) <= 0.0 or _time < float(rec.best):
		out.record = float(rec.best) > 0.0
		rec["best"] = snappedf(_time, 0.1)
	if int(d.day) > _num("last_day"):
		var row := _num("streak") + 1 if int(d.day) - _num("last_day") == 1 else 1
		var share := minf(ChallengeData.DAILY_XP + ChallengeData.DAILY_XP_STREAK * (row - 1), ChallengeData.DAILY_XP_MAX)
		out.xp = int(round(GameState.xp_needed() * share))
		GameState.challenges["streak"] = row
		GameState.challenges["last_day"] = int(d.day)
		GameState.challenges["dailies"] = dailies() + 1
		daily_done.emit(row, dailies())
	out.best = float(rec.best)
	out.streak = streak()
	GameState.save_progress()
	return out
