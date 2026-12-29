class_name DefenseData
## Defences ("wards") of enemies and bosses against the player's skills.
##
## A ward stops one base skill completely: no damage, no push, no stun. It can
## be broken: any other skill, or enough swings, wears it down, and then it
## stays open for a few seconds. Plain swings are never warded, so nobody is
## ever without an answer. What is made of two skills only fails against
## somebody who wards both.
##
## How much is warded depends on the gap between the level of the enemy and
## the level of the player (like Wille der Wacht): enemies far below hardly
## ward anything, enemies above a lot.
##
## Some don't only stop a skill, they answer it (COUNTERS): the attack flies
## off, comes back, or is followed by a strike.
##
## Nothing on the screen tells in advance who wards what: the player finds out
## by trying (no signs, no hints, no names of skills). Only the moment a ward
## stops, answers or breaks is shown.
##
## Rules are applied in scripts/enemies/enemy_body.gd (wards_off, ward_hit,
## counter, wear_ward), bosses learn in boss_core.gd. Names and effects belong
## to the skill and not to an enemy, so anybody can have a ward.

## Skill -> what is shown when it is stopped.
const WARDS := {
	"getsuga": "PARIERT",
	"kamehameha": "ZERSTREUT",
	"rasengan": "STANDFEST",
	"clones": "DURCHSCHAUT",
	"haoshoku": "UNBEUGSAM",
}
## A hit of two skills that fails.
const DENIED := "ABGEWEHRT"

## What an enemy type can ward, the likeliest first. Whether a single enemy
## really does is rolled when it appears (chance). Types that are not listed
## never ward anything: every wave keeps somebody to let off steam on.
const TYPES := {
	"brute": ["rasengan"],
	"shield": ["getsuga", "haoshoku"],
	"assassin": ["clones"],
	"shaman": ["kamehameha"],
	"charger": ["haoshoku", "rasengan"],
	"lancer": ["getsuga"],
	"golem": ["rasengan", "haoshoku"],
	"duelist": ["getsuga", "clones"],
	"banner": ["haoshoku"],
	"burrower": ["rasengan"],
	"student": ["clones", "getsuga"],
	"warlock": ["kamehameha", "haoshoku"],
	"spinner": ["getsuga", "rasengan"],
	"juggernaut": ["rasengan", "haoshoku", "clones"],
	"turret": ["kamehameha"],
	"ghost": ["haoshoku", "clones"],
	"glitch": ["clones", "kamehameha"],
	"grabber": ["rasengan", "haoshoku"],
	"glassbull": ["kamehameha", "haoshoku"],
	"thief": ["clones"],
	"knight": ["getsuga", "haoshoku", "kamehameha"],
}

## Bosses: one list per life bar, the most important first (the last list
## also counts for bars after it). Far below the player only the first one is
## left. No boss wards more than three skills on its own.
const BOSSES := {
	"vael": [["getsuga"], ["getsuga", "clones"]],   # only in the daily stage, see FIRST_STAGE
	"korrag": [[], ["rasengan"], ["haoshoku"]],
	"sarukh": [["kamehameha"], ["kamehameha"], ["getsuga"]],
	"ren": [["clones"], ["rasengan", "clones"], ["clones", "getsuga"]],
	"nihil": [["haoshoku", "getsuga"], ["kamehameha", "haoshoku"], ["getsuga", "clones"], ["rasengan", "haoshoku"]],
	"maske": [["getsuga"], ["clones", "getsuga"], ["getsuga", "kamehameha"]],
	"gloeckner": [["haoshoku"], ["rasengan", "haoshoku"], ["haoshoku", "clones"]],
	"koloss": [["rasengan", "haoshoku"], ["rasengan"], ["getsuga", "haoshoku"], ["clones", "rasengan"], ["haoshoku", "kamehameha"]],
	"schatten": [["clones", "getsuga"], ["clones", "rasengan", "getsuga"]],
	"thron": [["getsuga", "haoshoku"], ["rasengan", "haoshoku"], ["kamehameha", "haoshoku"], ["clones", "haoshoku"]],
	"gm_vael": [["getsuga", "clones"], ["getsuga", "rasengan"], ["getsuga", "clones", "haoshoku"]],
	"gm_korrag": [["rasengan", "haoshoku"], ["haoshoku", "clones", "rasengan"]],
	"gm_sarukh": [["kamehameha", "haoshoku"], ["kamehameha", "rasengan"], ["kamehameha", "getsuga", "clones"]],
	"gm_ren": [["clones", "rasengan"], ["rasengan", "getsuga"], ["clones", "rasengan", "kamehameha"]],
	"kaisermaske": [["haoshoku", "kamehameha"], ["getsuga", "clones"], ["rasengan", "kamehameha"], ["haoshoku", "clones", "getsuga"]],
	"tausendklinge": [["getsuga", "clones"], ["getsuga", "haoshoku"], ["getsuga", "rasengan", "clones"]],
	"schwarze_flut": [["rasengan", "haoshoku"], ["haoshoku", "kamehameha"], ["rasengan", "clones", "haoshoku"]],
	"schwarze_sonne": [["kamehameha", "getsuga"], ["kamehameha", "clones"], ["kamehameha", "rasengan", "haoshoku"]],
	"vielschatten": [["clones", "rasengan"], ["clones", "getsuga"], ["clones", "kamehameha", "rasengan"]],
	"namenlos": [["getsuga", "haoshoku"], ["kamehameha", "clones"], ["rasengan", "haoshoku", "getsuga"], ["clones", "kamehameha", "rasengan"]],
	"glutecho": [["getsuga", "haoshoku"], ["kamehameha", "getsuga"], ["clones", "rasengan", "getsuga"]],
	"nebelkrake": [["haoshoku", "rasengan"], ["clones", "haoshoku"], ["getsuga", "haoshoku", "rasengan"]],
	"lichtfresser": [["kamehameha", "clones"], ["kamehameha", "rasengan"], ["kamehameha", "getsuga", "haoshoku"]],
	"spiegel": [["kamehameha", "getsuga"], ["clones", "rasengan"], ["kamehameha", "getsuga", "clones"]],
	"truemmerkaiser": [["haoshoku", "rasengan"], ["rasengan", "getsuga"], ["kamehameha", "clones", "haoshoku"], ["getsuga", "rasengan", "kamehameha"]],
}

## Answers to a warded skill -> what is shown.
##   deflect  the attack is flung off, harmless, and doesn't explode
##   return   it is thrown back at the player
##   strike   the enemy leaps at the player (from far away: a blade wave)
## Clones close by are hurled away by all of them. Against Wille der Wacht,
## which has nothing to throw, only "strike" helps.
const COUNTERS := {
	"deflect": "WEGGESCHLEUDERT",
	"return": "ZURÜCKGESCHLEUDERT",
	"strike": "KONTER!",
}
## Which answers a type knows. A single enemy gets at most one of them
## (roll_counter), and only if it wards something. The others just stand firm.
const TYPE_COUNTERS := {
	"shield": ["return"],
	"assassin": ["strike"],
	"shaman": ["return"],
	"charger": ["strike"],
	"lancer": ["deflect"],
	"duelist": ["strike", "deflect"],
	"student": ["deflect"],
	"warlock": ["return"],
	"spinner": ["deflect", "return"],
	"juggernaut": ["strike"],
	"turret": ["return"],
	"glitch": ["return", "strike"],
	"grabber": ["return", "deflect"],
	"glassbull": ["return"],
	"knight": ["strike", "return", "deflect"],
}
## Bosses mix all they know, the first one is what they never forget.
const BOSS_COUNTERS := {
	"vael": ["deflect"],
	"sarukh": ["return"],
	"ren": ["deflect"],
	"nihil": ["return"],
	"maske": ["strike"],
	"gloeckner": ["return"],
	"schatten": ["strike", "deflect"],
	"thron": ["return", "strike"],
	"gm_vael": ["strike", "deflect"],
	"gm_korrag": ["return"],
	"gm_sarukh": ["return", "strike"],
	"gm_ren": ["deflect", "strike"],
	"kaisermaske": ["return", "strike"],
	"tausendklinge": ["strike", "deflect", "return"],
	"schwarze_flut": ["return"],
	"schwarze_sonne": ["return", "deflect"],
	"vielschatten": ["strike"],
	"namenlos": ["return", "strike", "deflect"],
	"glutecho": ["strike", "return"],
	"nebelkrake": ["deflect"],
	"lichtfresser": ["return"],
	"spiegel": ["return", "deflect"],
	"truemmerkaiser": ["return", "strike"],
}

## Stage 1 has no wards, the next ones at most one per enemy: there the
## player is still learning what the skills do.
const FIRST_STAGE := 2
const EASY_UNTIL := 3

## Levels between "hardly wards anything" and "wards everything it can",
## counted from the player's own level in both directions.
const GAP := 30.0
const CHANCE := 1.5          # at the player's own level: 75 % for the first ward
const CHANCE_NEXT := 0.3     # less for every further one
const CHANCE_ELITE := 0.25

## What it takes to break a ward, in points. A swing counts 1, the end of a
## combo 2, a hit of another skill 3 (at most one hit every WEAR_REST). Clones
## hardly count: a squad of eight would keep everything open all the time.
const POINTS := 3.0
const POINTS_ELITE := 5.0
const POINTS_BOSS := 18.0
const WEAR_SWING := 1.0
const WEAR_FINISHER := 2.0
const WEAR_SKILL := 3.0
const WEAR_BREAKER := 2.0    # extra for abilities that break blocks
const WEAR_CLONE := 0.3
const WEAR_REST := 0.4
## Seconds a broken ward stays open.
const OPEN_TIME := 5.0
const OPEN_TIME_BOSS := 4.0

## Answers: chance per enemy (at the player's own level: 60 %), pause between
## two of them, and what comes back: style of the projectile, share of the
## enemy's own damage (never the player's), speed.
const COUNTER_CHANCE := 1.2
const COUNTER_EVERY := 1.6
const COUNTER_EVERY_BOSS := 2.2
const THROWN := {
	"getsuga": {"style": "rift", "damage": 0.9, "speed": 600.0},
	"rasengan": {"style": "whirl", "damage": 1.1, "speed": 440.0},
	"kamehameha": {"style": "ray", "damage": 0.6, "speed": 620.0},
	"clones": {"style": "rift", "damage": 0.6, "speed": 600.0},
}
## Strike: a short warning, then the leap. Farther away than LUNGE_REACH a
## blade wave has to do.
const LUNGE_WARN := 0.34
const LUNGE_TIME := 0.3
const LUNGE_SPEED := 900.0
const LUNGE_REACH := 330.0
## Hurled clones.
const HURL_RANGE := 130.0
const HURL_DAMAGE := 0.8

## Bosses count as this many levels higher than they are, so that a player far
## above them still meets some resistance.
const BOSS_BONUS := 15.0
## They learn from this stage on: a skill that took this share of a life bar
## (far below the player: WEAK, far above: STRONG) is warded for a while.
## They can know several at a time, MAX_WARDS with the fixed ones.
const LEARN_FROM := 6
const LEARN_SHARE_WEAK := 0.4
const LEARN_SHARE_STRONG := 0.12
const LEARN_TIME := 20.0
## The memory of a boss fades by this share of the bar per second.
const LEARN_FADE := 0.01
const MAX_WARDS := 4


## 0 = far below the player, 0.5 = same level, 1 = far above.
static func strength(gap: float) -> float:
	return clampf((gap + GAP) / (2.0 * GAP), 0.0, 1.0)


## Chance that an enemy has the i-th ward of its type.
static func chance(i: int, gap: float, elite := false) -> float:
	var c := strength(gap) * CHANCE * DifficultyData.val("wits") - CHANCE_NEXT * i
	return clampf(c + (CHANCE_ELITE if elite else 0.0), 0.0, 1.0)


## The wards one enemy gets. gap = its level minus the player's.
static func roll(type: String, gap: float, elite: bool, stage: int) -> Array:
	var out := []
	if stage < FIRST_STAGE:
		return out
	var could: Array = TYPES.get(type, [])
	for i in could.size():
		if (stage > EASY_UNTIL or out.is_empty()) and randf() < chance(i, gap, elite):
			out.append(could[i])
	return out


## The fixed wards of a boss in one of its life bars.
static func boss_wards(id: String, bar: int, gap: float, stage: int) -> Array:
	var bars: Array = BOSSES.get(id, [])
	if bars.is_empty() or stage < FIRST_STAGE:
		return []
	var all: Array = bars[mini(bar, bars.size() - 1)]
	if all.is_empty():
		return []
	var n := ceili(all.size() * minf(strength(gap + BOSS_BONUS) * CHANCE * DifficultyData.val("wits"), 1.0))
	return all.slice(0, clampi(n, 1, 1 if stage <= EASY_UNTIL else all.size()))


## The answer one enemy knows ([] or one of COUNTERS).
static func roll_counter(type: String, gap: float, elite: bool, stage: int) -> Array:
	var could: Array = TYPE_COUNTERS.get(type, [])
	if could.is_empty() or stage <= EASY_UNTIL:
		return []
	var c := strength(gap) * COUNTER_CHANCE * DifficultyData.val("wits") + (CHANCE_ELITE if elite else 0.0)
	return [could.pick_random()] if randf() < c else []


## The answers of a boss: far below the player only the first one.
static func boss_counters(id: String, gap: float, stage: int) -> Array:
	var all: Array = BOSS_COUNTERS.get(id, [])
	if all.is_empty() or stage < FIRST_STAGE:
		return []
	var n := ceili(all.size() * minf(strength(gap + BOSS_BONUS) * COUNTER_CHANCE * DifficultyData.val("wits"), 1.0))
	return all.slice(0, clampi(n, 1, all.size()))


## Share of a life bar one skill may take before the boss has learned it.
static func learn_share(gap: float) -> float:
	return lerpf(LEARN_SHARE_WEAK, LEARN_SHARE_STRONG, strength(gap + BOSS_BONUS))


## Do these wards stop a hit? used = the base skills it is made of (empty =
## a swing or anything else that can't be warded).
static func stops(wards: Array, used: Array, by_clone: bool) -> bool:
	if wards.is_empty():
		return false
	if by_clone and "clones" in wards:
		return true
	return not used.is_empty() and used.all(func(s: String) -> bool: return s in wards)
