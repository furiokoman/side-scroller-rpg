class_name SealData
## Seals: on some stages the void (or a master) keeps some of the player's
## attacks from working. A sealed attack fizzles: no damage, no cost.
##
## What can be sealed: the five base skills (SkillData.SKILLS) and the two
## styles of the combo ("sword", "fist"). An evolution is sealed together
## with its base skill (WeaveData.EVO_OF). Running, jumping, dashing and
## blocking always work.
##
## Nothing else gets stronger to make up for it (Marcel): whoever is stuck
## trains the skill that is left in new runs. The only help: where no swing
## counts, nobody can ward the attack that is left (enemy_body.wards_off).
##
## The story hints at a seal (StoryData, hint_line), the icon turns grey only
## after the first try (known).
##
## Everything here follows from the stage number, how far the player has come
## (step) and the life bar of the boss, so in co-op all devices know the same without a message.

const SKILLS := ["getsuga", "kamehameha", "rasengan", "clones", "haoshoku"]
const SWINGS := ["sword", "fist"]

## What is left when only one path counts. "combo" is no path: swings only.
## The clones copy the player, so the path of shadows needs the swings too.
const LEFT := {
	"sword": ["sword", "getsuga"],
	"power": ["fist", "haoshoku"],
	"energy": ["kamehameha"],
	"technique": ["rasengan"],
	"shadow": ["clones", "sword", "fist"],
	"combo": ["sword", "fist"],
}

## kind  locks   the skills in "locks", all the time
##       only    everything but LEFT[only]
##       steal   one more skill with every step (order), all of them once the
##               boss is there, who gives them back with every life bar
##       forget  two skills (PAIRS), others with every step
##       back    all skills, one comes back with every step (order)
## A step is whatever counts up on the way through the map: step().
## Stages that are not listed are free.
const STORY := {
	3: {"kind": "locks", "locks": ["kamehameha"]},
	4: {"kind": "locks", "locks": ["clones"]},
	6: {"kind": "locks", "locks": ["getsuga"]},
	7: {"kind": "locks", "locks": ["rasengan", "haoshoku"]},
	9: {"kind": "steal", "order": ["clones", "rasengan", "haoshoku", "getsuga", "kamehameha"]},
	11: {"kind": "only", "only": "sword"},
	12: {"kind": "only", "only": "power"},
	13: {"kind": "only", "only": "energy"},
	14: {"kind": "only", "only": "technique"},
	15: {"kind": "only", "only": "shadow"},
	17: {"kind": "only", "only": "combo"},
	18: {"kind": "locks", "locks": ["kamehameha", "clones"]},
	19: {"kind": "forget", "first": 0},
	20: {"kind": "back", "order": ["getsuga", "haoshoku", "kamehameha", "rasengan", "clones"]},   # as the watchfires (beacon.gd)
}
## No skill is in two pairs that follow each other.
const PAIRS := [["getsuga", "clones"], ["kamehameha", "haoshoku"], ["rasengan", "getsuga"], ["clones", "kamehameha"], ["haoshoku", "rasengan"]]

## Ewige Wacht: every stage rolls its own (shares add up to 1). After
## MAX_IN_A_ROW sealed stages one is free, and never the same seal twice.
const LAST_STORY := 20
const FREE := 0.35
const ONE := 0.25
const SOME := 0.2
const ONLY := 0.12           # the rest: forget
const MAX_IN_A_ROW := 3

## What the story says about a rolled seal, never which attack by name.
const HINTS := {
	"getsuga": "Die Leere kennt den Schnitt der Wacht und schließt sich hinter ihm.",
	"kamehameha": "Hier verschluckt die Leere jeden Strahl.",
	"rasengan": "Hier steht die Luft still. Nichts will sich drehen.",
	"clones": "Hier wirft niemand einen Schatten.",
	"haoshoku": "Hier hört niemand auf einen fremden Willen.",
	"some": "Die Leere erinnert sich an alte Wunden. Manches wirkt hier nicht mehr.",
	"sword": "Die Leere hat fast alles gelernt. Nur die Klinge fürchtet sie noch.",
	"power": "Die Leere hat fast alles gelernt. Nur Faust und Wille fürchtet sie noch.",
	"energy": "Die Leere hat fast alles gelernt. Nur das Licht fürchtet sie noch.",
	"technique": "Die Leere hat fast alles gelernt. Nur den Strudel fürchtet sie noch.",
	"shadow": "Die Leere hat alle Kräfte gelernt, nur die der Schatten nicht.",
	"combo": "Die Leere trinkt jede Kraft. Nur Stahl und Fäuste bleiben.",
	"forget": "Die Leere nagt an den Kräften der Wacht, immer wieder an anderen.",
}

## Seconds the icon of an attack glows when it works again.
const GLOW := 1.6

## Sealed attacks the player has tried on this stage: id -> true.
static var known := {}
static var _back := {}         # id -> when it came back (ms)
static var _place := ""        # stage these belong to
static var _bar := -1           # life bar of the boss, -1 = not there yet
static var _bars := 1
static var _key := ""
static var _now := []
static var _version := 0
static var _rolled := []       # rules of the stages from LAST_STORY + 1 on


# ---------------------------------------------------------------------------
# What is sealed right now
# ---------------------------------------------------------------------------

## A stage was loaded (stage_director.gd).
static func begin() -> void:
	var place := "%d/%s" % [GameState.stage, StageData.daily.get("day", "")]
	if place != _place:
		known.clear()
	_place = place
	_bar = -1
	_bars = 1
	_key = ""
	_now = locks()
	_back.clear()


## The boss is there, on life bar i of n.
static func boss_bar(i: int, n: int) -> void:
	_bar = i
	_bars = n


## How far the player has come, the same on all devices in co-op. The fires of
## stage 20 (beacon.gd) burn by the same count.
static func step() -> int:
	return MapGen.cleared


static func locks() -> Array:
	if VersusData.on() or StageData.peaceful():
		return []
	var key := "%s %d %d" % [_place, step(), _bar]
	if key != _key:
		_key = key
		var was := _now
		_now = locks_of(rule_now(), step(), _bar, _bars)
		if was != _now:
			_version += 1
			for id: String in was:
				if not id in _now:
					known.erase(id)
					_back[id] = Time.get_ticks_msec()
	return _now


## Goes up whenever other attacks are sealed than before.
static func version() -> int:
	locks()
	return _version


static func locked(id: String) -> bool:
	return id in locks()


## Is an evolution sealed? (With its base skill.)
static func locked_form(evo: String) -> bool:
	return locked(skill_of(evo))


static func skill_of(evo: String) -> String:
	return String(WeaveData.EVO_OF.find_key(evo)) if evo in WeaveData.EVO_OF.values() else ""


## Neither sword nor fist count.
static func no_swings() -> bool:
	var l := locks()
	return "sword" in l and "fist" in l


## Does a seal stop this hit? used = see Player.deal_damage; without any it
## belongs to the swings (waves of a swing, the thump of a landing).
static func stops(used: Array) -> bool:
	var l := locks()
	if l.is_empty():
		return false
	return no_swings() if used.is_empty() else used.any(func(id: String) -> bool: return id in l)


static func note(id: String) -> void:
	if locked(id):
		known[id] = true


## Shown as sealed: the player knows it by now.
static func shown(id: String) -> bool:
	return known.has(id) and locked(id)


## 1 -> 0 after an attack came back.
static func glow(id: String) -> float:
	if not _back.has(id):
		return 0.0
	return clampf(1.0 - (Time.get_ticks_msec() - int(_back[id])) / (GLOW * 1000.0), 0.0, 1.0)


# ---------------------------------------------------------------------------
# Rules
# ---------------------------------------------------------------------------

## {} = everything works.
static func rule_now() -> Dictionary:
	if not StageData.daily.is_empty():
		return daily_rule(StageData.daily)
	return rule(GameState.stage)


static func rule(stage: int) -> Dictionary:
	if stage <= LAST_STORY:
		return STORY.get(stage, {})
	while _rolled.size() < stage - LAST_STORY:
		_rolled.append(_roll_next())
	return _rolled[stage - LAST_STORY - 1]


## Only when the seal is the rule of the day (ChallengeData.HARD).
static func daily_rule(d: Dictionary) -> Dictionary:
	if d.get("hard", "") != "seal":
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d.seed) + 41
	return _roll(rng, FREE)


static func _roll_next() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = (LAST_STORY + 1 + _rolled.size()) * 6151 + 29
	rng.randi()
	var row := 0
	for i in range(_rolled.size() - 1, -1, -1):
		if _rolled[i].is_empty():
			break
		row += 1
	if row >= MAX_IN_A_ROW:
		return {}
	var out := _roll(rng)
	while not out.is_empty() and not _rolled.is_empty() and out == _rolled.back():
		out = _roll(rng)
	return out


static func _roll(rng: RandomNumberGenerator, from := 0.0) -> Dictionary:
	var r := rng.randf_range(from, 1.0)
	if r < FREE:
		return {}
	if r < FREE + ONE + SOME:
		var n := 1 if r < FREE + ONE else rng.randi_range(2, 3)
		var pool := SKILLS.duplicate()
		while pool.size() > n:
			pool.remove_at(rng.randi() % pool.size())
		return {"kind": "locks", "locks": pool}
	if r < FREE + ONE + SOME + ONLY:
		return {"kind": "only", "only": LEFT.keys()[rng.randi() % LEFT.size()]}
	return {"kind": "forget", "first": rng.randi() % PAIRS.size()}


static func locks_of(r: Dictionary, steps: int, bar := -1, bars := 1) -> Array:
	match r.get("kind", ""):
		"locks":
			return r.locks
		"only":
			return (SKILLS + SWINGS).filter(func(id: String) -> bool: return not id in LEFT[r.only])
		"steal":
			var n := mini(steps, SKILLS.size())
			if bar >= 0:
				n = roundi(SKILLS.size() * (1.0 - float(bar) / maxf(1.0, bars - 1.0)))
			return (r.order as Array).slice(0, n)
		"forget":
			return PAIRS[(int(r.first) + steps) % PAIRS.size()]
		"back":
			return (r.order as Array).slice(steps)
	return []


## Can this stage's boss only be fought without a single swing?
static func swingless(stage: int) -> bool:
	return rule(stage).get("only", "") in ["energy", "technique"]


## The story's line about a rolled seal, "" = nothing to say. The chapters of
## the story have it in their own text (StoryData).
static func hint_line() -> String:
	if StageData.daily.is_empty() and GameState.stage <= LAST_STORY:
		return ""
	var r := rule_now()
	match r.get("kind", ""):
		"locks":
			return HINTS[r.locks[0]] if r.locks.size() == 1 else HINTS.some
		"only":
			return HINTS[r.only]
		"forget":
			return HINTS.forget
	return ""
