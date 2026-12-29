class_name SkillData
## The active skills (cost, cooldown, damage), the five paths, the Mahlstrom
## elements, the evolutions (U) and the fusion cores, as plain data.
## What grows by using things (the masteries), and what they unlock, is in
## data/mastery_data.gd; how it all hangs together is in data/weave_data.gd.

## The five paths. Colors are used for cards, auras and the HUD.
const GameInputScript := preload("res://scripts/core/game_input.gd")

const PATHS := {
	"sword":     {"name": "Pfad des Schwertes", "short": "Schwert",  "color": Color(0.85, 0.2, 0.25)},
	"energy":    {"name": "Pfad der Energie",   "short": "Energie",  "color": Color(1.0, 0.8, 0.2)},
	"technique": {"name": "Pfad der Technik",   "short": "Technik",  "color": Color(1.0, 0.5, 0.15)},
	"shadow":    {"name": "Pfad des Schattens", "short": "Schatten", "color": Color(0.68, 0.5, 0.98)},
	"power":     {"name": "Pfad der Kraft",     "short": "Kraft",    "color": Color(0.35, 0.6, 1.0)},
}

## Masteries that make up a path (GameState.path_level).
const PATH_MASTERIES := {
	"sword": ["sword", "getsuga"], "energy": ["energy_mastery", "kamehameha"],
	"technique": ["rasengan"], "shadow": ["clones"], "power": ["fist", "haoshoku"],
}

## Base values of every stat a mastery can change (player_data.gd holds the
## core resources; these are the build-related multipliers/bonuses).
const BASE_STATS := {
	"damage_mult": 1.0,
	"attack_speed": 1.0,
	"crit_chance": 0.10,
	"crit_multiplier": 1.75,
	"reach_mult": 1.0,
	"energy_regen_mult": 1.0,
	"knockback_mult": 1.0,
	"cooldown_reduction": 0.0,  # 0.3 = 30 % shorter cooldowns
	"move_speed_mult": 1.0,
	"dodge": 0.0,
	"multi_hit": 0.0,           # chance for an extra half-damage hit
	"lifesteal": 0.0,
	"stun_chance": 0.0,
	"magnet": 130.0,            # XP orb pickup radius
	# Mahlstrom
	"rasengan_damage": 1.0,     # damage multiplier of the ball
	"rasengan_tick": 0.0,       # 0.3 = ticks 30 % faster
	"rasengan_finale": 0.0,     # end explosion +damage / +radius
}

## What every player level above the first adds. The first ones (up to
## LEVEL_EARLY) add more: that is when the masteries still have little to give.
const LEVEL_STATS := {"damage_mult": 0.009, "max_hp": 2.0, "magnet": 2.0, "armor": 0.0}
const LEVEL_EARLY := 16
const LEVEL_EARLY_STATS := {"damage_mult": 0.013, "max_hp": 8.0, "magnet": 2.0, "armor": 0.02}
const MAGNET_MAX := 330.0

## Active skills. cost = energy, cd = cooldown in seconds.
## Every learned skill has its own button (see SKILL_BUTTONS).
## Vael teaches all of them in the prologue (GameState.learn_skill).
const SKILLS := {
	# Leerenschnitt and Mahlstrom: tap = weak and small for `cost`, hold = charge
	# (no limit) for `charge_cost`. `damage` is the strength at x1.0, see
	# shot_blend and charged_power.
	"getsuga":      {"name": "Leerenschnitt", "cost": 9.0, "charge_cost": 22.0, "cd": 0.8, "damage": 28},
	# Sonnenlanze: tap = light bolt; hold = charge (no limit), release = beam.
	# charge_cost is paid when the beam fires; it then drains
	# drain_base + drain_per_power * power energy per second while it lasts.
	# Damage: beam_burst * power on ignition, then beam_dps * power per second.
	"kamehameha":   {"name": "Sonnenlanze", "cost": 8.0, "cd": 0.25, "damage": 10,
					 "charge_cost": 30.0, "charge_time": 1.0, "beam_burst": 45.0, "beam_dps": 60.0,
					 "drain_base": 10.0, "drain_per_power": 10.0, "short_beam": 0.45},
	# Mahlstrom: does not pierce. Pushes the first enemy (and everyone behind
	# it) and grinds it: `damage` every tick. explode_damage = end explosion,
	# unlocked by mastery (MasteryData.RAS_EXPLODE_LEVEL). See rasengan_ball.gd.
	"rasengan":     {"name": "Mahlstrom", "cost": 8.0, "charge_cost": 20.0, "cd": 0.9, "damage": 6, "explode_damage": 30},
	# Clones are full copies of the player, see the CLONE_* rules below.
	"clones":       {"name": "Schattenwacht", "cost": 30.0, "cd": 6.0},
	# Wille der Wacht (Aura-Schub + Lihins Wille in one): grows with its own mastery,
	# see MasteryData.haki_radius / MasteryData.haki_stun / MasteryData.haki_edge in MasteryData. Deals no damage.
	"haoshoku":     {"name": "Wille der Wacht", "cost": 25.0, "cd": 4.0},
}

## One button per skill: input action, skill id, path.
## Keyboard: see GameInput.BINDINGS. Touch: a button appears once the skill is learned.
const SKILL_BUTTONS := [
	["skill_1", "getsuga", "sword"],
	["skill_2", "kamehameha", "energy"],
	["skill_3", "rasengan", "technique"],
	["skill_4", "clones", "shadow"],
	["skill_5", "haoshoku", "power"],
]

## What the button of a skill action ("skill_1") is called on this device:
## the key, the controller button, or the number on the touch button.
static func key_label(action: String) -> String:
	return Lang.t(GameInputScript.button_name(action))


## The text in the chosen language, with the real name of the evolution button:
## the texts call it "U" (as a word of its own, in every language).
static func with_u_label(text: String) -> String:
	return RegEx.create_from_string("\\bU\\b").sub(Lang.t(text), key_label("ultimate"), true)


## Buttons of the skills that can be aimed up / down and diagonally.
const AIMED_SKILLS := ["skill_1", "skill_2", "skill_3"]


## Skills charged like the Sonnenlanze that then fly off in one piece.
const CHARGED_SHOTS := ["getsuga", "rasengan"]
## Held shorter than this = a tap (also for the Sonnenlanze).
const TAP_TIME := 0.25
## Leerenschnitt and Mahlstrom: a tap is worth about one light bolt of the
## Sonnenlanze (its damage times the mastery bonus, no stronger forms). Holding
## leads from there to the charged one, complete after SHOT_FULL_TIME seconds.
const SHOT_FULL_TIME := 0.8
const SHOT_TAP_POWER := 0.2
const SHOT_TAP_SIZE := 0.35
## A tapped Mahlstrom hits slowly: seconds between two hits, and how long it is
## expected to grind (beyond its flight) when its damage is shared out.
const SHOT_TAP_TICK := 0.25
const SHOT_TAP_GRIND := 0.6
## Its explosion (once learned), as a share of the tap's damage.
const SHOT_TAP_BLAST := 0.2


## 0 = tap, 1 = everything the charged form has.
static func shot_blend(seconds: float) -> float:
	return clampf((seconds - TAP_TIME) / (SHOT_FULL_TIME - TAP_TIME), 0.0, 1.0)


## Damage of a tap (per enemy, in all) before the mastery bonus.
static func tap_damage() -> float:
	return float(SKILLS.kamehameha.damage)


## Damage factor of the charged form after `seconds`: x1.0 after 0.4 seconds,
## then +1.5 per second without limit.
static func charged_power(seconds: float) -> float:
	return 0.4 + 1.5 * seconds


## Strength as shown while charging.
static func shot_power(seconds: float) -> float:
	return lerpf(SHOT_TAP_POWER, charged_power(seconds), shot_blend(seconds))


## Size factor for a power: grows without limit too, but slower.
static func shot_size(power: float) -> float:
	return sqrt(power)


## Elements of the Mahlstrom, unlocked by its mastery. kind = damage type of the ball's hits
## (cut / blunt or one of the element types in EnemyData.ELEMENT_TYPES).
## Per rank: +RAS_ELEMENT_DAMAGE damage, plus the element's own effect:
##   wind      : bigger ball (+size per rank), faster ticks, cut -> bleed
##   fire      : burn after the hit (damage per second, `burn` x tick dmg)
##   lightning : every tick also hits all pushed enemies (`chain`), stun at the end
##   water     : pushes heavy enemies at full speed, longer range, slows at the end
##   earth     : blunt, breaks blocks, pushes bosses (`boss_push`)
const RAS_ELEMENTS := {
	"wind":      {"name": "Wind", "kind": "cut", "color": Color(0.75, 1.0, 0.85), "size": 0.12, "tick": 0.1},
	"fire":      {"name": "Feuer", "kind": "fire", "color": Color(1.0, 0.45, 0.12), "burn": 3.0, "burn_rank": 1.5},
	"lightning": {"name": "Blitz", "kind": "lightning", "color": Color(1.0, 0.95, 0.35), "chain": 0.3, "chain_rank": 0.1, "stun": 0.5},
	"water":     {"name": "Wasser", "kind": "water", "color": Color(0.2, 0.5, 1.0), "range": 0.1, "slow": 2.0},
	"earth":     {"name": "Erde", "kind": "blunt", "color": Color(0.65, 0.45, 0.25), "boss_push": 0.3, "damage": 0.1},
}
const RAS_ELEMENT_DAMAGE := 0.08
## "Elementfusion": damage bonus with two or more elements in the ball.
const RAS_FUSION_BONUS := 0.25


## Ball color for a set of elements (mixed).
static func ras_color(elements: Array) -> Color:
	if elements.is_empty():
		return MasteryData.RAS_COLOR
	var c := Color(0, 0, 0)
	for e: String in elements:
		c += RAS_ELEMENTS[e].color
	return c / elements.size()


## Evolution modes (U). Values are added to the stats while active. Each mode
## also has its own gameplay effect (skills_evolution.gd: _tick_mode / on_* hooks):
##   bankai       : every swing fires a sword wave, dash has no cooldown and cuts
##   super_saiyan : skills cost no energy; stages Morgenrot to Finsternis (MasteryData.SSJ_STAGES)
##                  from its own mastery, which also makes it last longer
##   sage         : enemies nearby are slowed, HP regeneration
##   gear         : rechargeable shield, combo finishers send shockwaves, +1 air jump
##   dusk         : the clones merge into the player and repeat every attack
## Evolutions whose crossings are open can be fused: all effects at once.
## Each one has its own mastery with four stages (MasteryData.evo_stage).
## super_saiyan's stats come from its current stage (MasteryData.SSJ_STAGES), not here.
const MODES := {
	"bankai":       {"name": "SCHWARZGLUT", "duration": 12.0, "color": Color(1.0, 0.42, 0.12),
					 "stats": {"reach_mult": 0.4, "attack_speed": 0.3, "move_speed_mult": 0.2, "damage_mult": 0.2}},
	"super_saiyan": {"name": "SONNENFORM", "duration": 12.0, "color": Color(1.0, 0.85, 0.2),
					 "stats": {}},
	"sage":         {"name": "WURZELWACHT", "duration": 12.0, "color": Color(0.55, 0.85, 0.35),
					 "stats": {"crit_chance": 0.25, "attack_speed": 0.3, "move_speed_mult": 0.3}},
	"gear":         {"name": "FLUTFORM", "duration": 12.0, "color": Color(0.25, 0.65, 1.0),
					 "stats": {"damage_mult": 0.6, "knockback_mult": 0.5, "move_speed_mult": 0.15}},
	"dusk":         {"name": "ZWIELICHT", "duration": 12.0, "color": Color(0.56, 0.55, 0.95),
					 "stats": {"attack_speed": 0.15, "move_speed_mult": 0.25, "dodge": 0.1}},
}

## XP needed for the next level, growing quadratically.
## Later stages give more XP (EnemyData.STAGE_SCALING), which keeps levels
## coming at a steady pace.
static func xp_for_level(level: int) -> int:
	return int(round(10.0 + 3.0 * level + 0.6 * level * level))


## The two fighting styles of the basic combo. Each has its own mastery
## (MasteryData), like every skill.
const STYLES := {
	"sword": {"name": "Schwertkampf", "color": Color(0.75, 0.8, 0.95)},
	"fist":  {"name": "Faustkampf", "color": Color(1.0, 0.6, 0.35)},
}


# ---------------------------------------------------------------------------
# Fusions (crossings of the Skilltree)
# ---------------------------------------------------------------------------

## Learned active skills whose crossings are open can be fused into ONE new
## technique: a "Fusionskern" (fusion core). It does not fire the original
## skills; every part adds its own trait to the core (FUSION_TRAITS), and the
## more parts, the stronger (FUSION_POWER, bonus tiers in FUSION_TIERS).
## Two buttons hold a fusion each.
const FUSION_BUTTONS := ["skill_6", "skill_7"]

## What each part adds to a fusion core. dmg = its share of the core's damage.
const FUSION_TRAITS := {
	"getsuga":    {"dmg": 24.0, "color": Color(0.7, 0.5, 1.0), "trait": "Klingen: Kern durchschlägt alles, Risse kreisen mit"},
	"kamehameha": {"dmg": 28.0, "color": Color(1.0, 0.8, 0.3), "trait": "Licht: beim Platzen ein Strahl nach vorn UND hinten"},
	"rasengan":   {"dmg": 18.0, "color": Color(0.25, 0.85, 0.7), "trait": "Wirbel: trifft mehrfach, saugt Gegner an"},
	"clones":     {"dmg": 14.0, "color": Color(0.95, 0.95, 1.0), "trait": "Doppelgänger: der Kern teilt sich in drei"},
	"haoshoku":   {"dmg": 16.0, "color": Color(0.55, 0.9, 0.95), "trait": "Wille der Wacht: Start-Druckwelle wirft Geschosse zurück, Getroffene werden betäubt, Finale +60 % Radius"},
}
## Extra effects by number of parts (cumulative).
const FUSION_TIERS := {
	3: "Resonanz: Finale-Explosion +50 % Radius",
	4: "Sog: der Kern zieht alle Gegner in der Nähe zusammen",
	5: "Allfusion: das Finale explodiert zweimal und trifft jeden Gegner auf dem Schirm",
}
const FUSION_TITLES := {2: "Duo-Kern", 3: "Trio-Kern", 4: "Quartett-Kern", 5: "Allkern"}
const FUSION_SHORT := {2: "Duo", 3: "Trio", 4: "Quart", 5: "ALL"}


## Damage multiplier of a core with n parts: x1.5, 2.0, 2.5, 3.0.
static func fusion_power(n: int) -> float:
	return 1.0 + 0.5 * (n - 1)


## Energy cost used by a skill when fused (what can be charged counts charged).
static func fusion_part_cost(id: String) -> float:
	var s: Dictionary = SKILLS[id]
	return float(s.get("charge_cost", s.cost))


## Energy for one cast: 75 % of the parts' summed costs.
static func fusion_energy(parts: Array) -> float:
	var sum := 0.0
	for p: String in parts:
		sum += fusion_part_cost(p)
	return sum * 0.75


static func fusion_cooldown(parts: Array) -> float:
	var cd := 0.0
	for p: String in parts:
		cd = maxf(cd, float(SKILLS[p].cd))
	return clampf(cd, 0.8, 3.0) + 0.35 * parts.size()


## Base damage of the core before prof / stats (sum of the parts x power).
static func fusion_damage(parts: Array) -> float:
	var sum := 0.0
	for p: String in parts:
		sum += float(FUSION_TRAITS[p].dmg)
	return sum * fusion_power(parts.size())


static func fusion_name(parts: Array) -> String:
	var names := []
	for p: String in parts:
		names.append(short_name(p))
	return "%s (%s)" % [Lang.t(FUSION_TITLES.get(parts.size(), "Kern")), "·".join(names)]


static func fusion_color(parts: Array) -> Color:
	var c := Color(0, 0, 0)
	for p: String in parts:
		c += FUSION_TRAITS[p].color
	return c / maxf(1.0, parts.size())


## Mode ids of an evolution value ("bankai" or "bankai+gear").
static func evo_parts(evo: String) -> Array:
	if evo == "":
		return []
	return Array(evo.split("+"))


static func evo_name(evo: String) -> String:
	var names := []
	for m: String in evo_parts(evo):
		names.append(Lang.t(MODES[m].name))
	return " × ".join(names)


## Popup words for damage types (weak / resistant).
const KIND_LABELS := {
	"cut": "SCHNITT", "blunt": "SCHLAG", "energy": "ENERGIE",
	"fire": "FEUER", "lightning": "BLITZ", "water": "WASSER",
}


## Short skill names for the small touch buttons.
const SHORT_NAMES := {
	"getsuga": "Schnitt", "kamehameha": "Lanze",
	"rasengan": "Strom", "clones": "Klone", "haoshoku": "Wille",
}


static func short_name(id: String) -> String:
	return Lang.t(SHORT_NAMES.get(id, SKILLS[id].name if SKILLS.has(id) else id))
