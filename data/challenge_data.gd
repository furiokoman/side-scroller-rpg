class_name ChallengeData
## The challenges of every stage and the daily random stage: what there is,
## what it asks for and how the stage of a day is put together. What the
## player has done so far is kept by the autoload Challenges
## (scripts/core/challenges.gd), the screen is scripts/ui/challenge_screen.gd.
##
## A new challenge needs an entry here and its check in Challenges.finish_stage.
## A new rule needs an entry in HARD or TWIST; its numbers are asked for with
## StageData.mod(key) at the place in the game they change.

## Every stage has the same four. Solo only, once each.
const CHALLENGES := [
	{"id": "flawless", "name": "Unberührt", "desc": "Besiege den Boss, ohne Schaden zu nehmen", "live": "Ohne Schaden"},
	{"id": "pure", "name": "Reine Technik", "desc": "Besiege den Boss nur mit deiner Kombo", "live": "Nur Kombo",
		"swingless": "Besiege den Boss, ohne dich zu verwandeln", "swingless_live": "Ohne Verwandlung"},   # where no swing counts (SealData)
	{"id": "swift", "name": "Eilmarsch", "desc": "Schaffe die Stage in höchstens %s"},
	{"id": "crystals", "name": "Turmsteiger", "desc": "Sammle alle Leerenkristalle der Stage"},
]
## XP for a challenge, before the stage's multiplier (a boss gives 60).
const CHALLENGE_XP := 60

## Time limit of "swift": running, fighting the waves, the boss.
const PAR_RUN_SPEED := 270.0   # px per second, with all the climbing
const PAR_PER_ENEMY := 1.8
const PAR_BOSS := 45.0
const PAR_PER_BAR := 10.0      # every life bar of the boss

## The daily stage opens once this stage is reached (= stage 1 is beaten).
const DAILY_FROM_STAGE := 2
const DAILY_WAVES := 5
## XP for the first win of a day: share of the current level, plus a bonus for
## every day in a row before it.
const DAILY_XP := 0.5
const DAILY_XP_STREAK := 0.1
const DAILY_XP_MAX := 1.0

## Two rules per day: one that makes it harder ...
const HARD := {
	"hunt": {"name": "Elitejagd", "desc": "Viel mehr Elite-Gegner", "mods": {"elite_add": 0.35}},
	"rush": {"name": "Eile", "desc": "Gegner sind 30 % schneller", "mods": {"enemy_speed": 1.3}},
	"horde": {"name": "Übermacht", "desc": "Viel mehr Gegner, die weniger aushalten", "mods": {"wave_size": 1.6, "enemy_hp": 0.65}},
	"no_rest": {"name": "Keine Rast", "desc": "Keine Heilung nach besiegten Gruppen", "mods": {"wave_heal": 0.0}},
	"drought": {"name": "Dürre", "desc": "Energie kommt nur halb so schnell zurück", "mods": {"energy_regen": 0.5}},
	"tough": {"name": "Zähe Haut", "desc": "Gegner halten 50 % mehr aus", "mods": {"enemy_hp": 1.5}},
	"seal": {"name": "Siegel", "desc": "Ein Teil deiner Attacken wirkt nicht", "mods": {}},   # which: SealData.daily_rule
}
## ... and one that makes it different.
const TWIST := {
	"glass": {"name": "Glasklinge", "desc": "Du teilst doppelt aus und steckst 50 % mehr ein", "mods": {"damage": 2.0, "hurt": 1.5}},
	"feather": {"name": "Federleicht", "desc": "Du springst viel höher und fällst langsamer", "mods": {"gravity": 0.6}},
	"surge": {"name": "Überfluss", "desc": "Energie kommt dreimal so schnell zurück", "mods": {"energy_regen": 3.0}},
	"fury": {"name": "Zorn", "desc": "Overdrive füllt sich doppelt so schnell", "mods": {"overdrive": 2.0}},
}


static func find(id: String) -> Dictionary:
	for c: Dictionary in CHALLENGES:
		if c.id == id:
			return c
	return {}


## Seconds "swift" allows for a stage, rounded to 10.
static func par_time(stage: int) -> float:
	var lay := StageData.story_layout(stage)
	var enemies := 0
	for w: Dictionary in lay.waves:
		enemies += (w.enemies as Array).size()
	var way := 0.0
	for i in range(1, lay.path.size()):
		way += minf((lay.path[i] as Vector2).distance_to(lay.path[i - 1]), 900.0)   # a door is no way at all
	var t := way / PAR_RUN_SPEED + enemies * PAR_PER_ENEMY \
		+ PAR_BOSS + PAR_PER_BAR * (BossData.for_stage(stage).bars as Array).size()
	for p: Dictionary in lay.get("places", []):
		t += float(p.extra)   # a climb or a long fall takes longer than its width says
	return roundf(t / 10.0) * 10.0


## "3:20"
static func time_text(seconds: float) -> String:
	var s := int(ceilf(seconds))
	return "%d:%02d" % [s / 60, s % 60]


# ---------------------------------------------------------------------------
# Daily stage
# ---------------------------------------------------------------------------

## Number of the current day on the player's clock.
static func today() -> int:
	var d := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day, "hour": 0, "minute": 0, "second": 0}) / 86400)


## "22.12."
static func day_text(day: int) -> String:
	var d := Time.get_date_dict_from_unix_time(day * 86400)
	return "%02d.%02d." % [d.day, d.month]


## The stage of a day: the same day and the same `cleared` (stages beaten)
## always give the same one. Region, act and boss come from stages the player
## has beaten, so nothing of the story is given away; the enemies are as
## strong as in the last one of them.
##   day, seed     when, and the seed of the map and the waves
##   look          stage it takes region, act and enemies from
##   boss          stage it takes the boss from
##   power         stage that decides how strong everything is
##   hard, twist   the two rules, mods: their numbers together
static func daily(day: int, cleared: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 104729 + 71
	rng.randi()
	var pool := clampi(cleared, 1, BossData.BOSSES.size())
	var look := 1 + rng.randi() % pool
	var boss := 1 + rng.randi() % pool
	if boss == look and pool > 1:
		boss = 1 + boss % pool   # not the boss everyone knows from there
	var hard: String = HARD.keys()[rng.randi() % HARD.size()]
	var twists := TWIST.keys()
	if hard == "drought":
		twists.erase("surge")   # they would cancel each other out
	var twist: String = twists[rng.randi() % twists.size()]
	var mods: Dictionary = HARD[hard].mods.duplicate()
	mods.merge(TWIST[twist].mods)
	return {"day": day, "seed": rng.randi(), "look": look, "boss": boss, "power": maxi(cleared, 1),
		"hard": hard, "twist": twist, "mods": mods}


## Map and waves of a daily stage (same shape as StageData.layout).
static func daily_layout(d: Dictionary) -> Dictionary:
	var m := MapGen.build_random(int(d.look), int(d.seed), DAILY_WAVES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d.seed) + 17
	var waves: Array = EnemyData.waves(int(d.look), m.arenas.size(), rng, int(d.power), float(d.mods.get("wave_size", 1.0)))
	_mix_guests(waves, int(d.power), int(d.look), rng)
	for i in waves.size():
		waves[i].at = float(m.arenas[i].x)
	m.waves = waves
	return m


## Two enemy types from elsewhere join in, so the region isn't the one the
## player already knows. Only types met up to stage `power`.
static func _mix_guests(waves: Array, power: int, look: int, rng: RandomNumberGenerator) -> void:
	var home := EnemyData.enemy_pool(look)
	var guests := []
	for s in range(1, mini(power, EnemyData.LAST_STORY_STAGE) + 1):
		for key: String in EnemyData.enemy_pool(s):
			if not home.has(key) and not guests.has(key):
				guests.append(key)
	while guests.size() > 2:
		guests.remove_at(rng.randi() % guests.size())
	if guests.is_empty():
		return
	for i in waves.size():
		var enemies: Array = waves[i].enemies
		for k in enemies.size():
			if String(enemies[k]).ends_with("!") or rng.randf() > 0.3:
				continue
			var key: String = guests[rng.randi() % guests.size()]
			var old: String = enemies[k]
			enemies[k] = "grunt"
			enemies[k] = key if EnemyData._fits_wave(enemies, key, i) else old
