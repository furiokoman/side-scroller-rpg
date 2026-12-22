class_name SkillData
## Everything about the level-up system lives here as plain data:
## paths, active skills, upgrade cards, evolutions (U) and fusions.
## To add a new upgrade, append an entry to UPGRADES. No other code needed
## for passives; actives and flags are handled in scripts/player/skills.gd.

## The four affinities. Colors are used for cards, auras and the HUD.
const GameInputScript := preload("res://scripts/core/game_input.gd")

const PATHS := {
	"sword":     {"name": "Pfad des Schwertes", "short": "Schwert",  "color": Color(0.85, 0.2, 0.25), "universe": "Bleach"},
	"energy":    {"name": "Pfad der Energie",   "short": "Energie",  "color": Color(1.0, 0.8, 0.2),  "universe": "Dragon Ball"},
	"technique": {"name": "Pfad der Technik",   "short": "Technik",  "color": Color(1.0, 0.5, 0.15), "universe": "Naruto"},
	"power":     {"name": "Pfad der Kraft",     "short": "Kraft",    "color": Color(0.35, 0.6, 1.0), "universe": "One Piece"},
}

## Base values of every stat an upgrade can change (player_data.gd holds the
## core resources; these are the build-related multipliers/bonuses).
const BASE_STATS := {
	"damage_mult": 1.0,
	"attack_speed": 1.0,
	"crit_chance": 0.10,
	"crit_multiplier": 1.75,
	"reach_mult": 1.0,
	"aura_damage": 0.0,         # Reiatsu pressure: damage/sec to nearby enemies
	"energy_regen_mult": 1.0,
	"knockback_mult": 1.0,
	"cooldown_reduction": 0.0,  # 0.3 = 30 % shorter cooldowns
	"move_speed_mult": 1.0,
	"dodge": 0.0,
	"multi_hit": 0.0,           # chance for an extra half-damage hit
	"lifesteal": 0.0,
	"stun_chance": 0.0,
	"magnet": 130.0,            # XP orb pickup radius
	# Rasengan tree (path "rasengan")
	"rasengan_damage": 1.0,     # damage multiplier of the ball
	"rasengan_tick": 0.0,       # 0.3 = ticks 30 % faster
	"rasengan_finale": 0.0,     # end explosion +damage / +radius
}

## Active skills. cost = energy, cd = cooldown in seconds.
## Every learned skill has its own button (see SKILL_BUTTONS).
const SKILLS := {
	"getsuga":      {"name": "Getsuga Tensho", "cost": 22.0, "cd": 0.8, "damage": 28},
	# Kamehameha: tap = ki blast; hold = charge (no limit), release = beam.
	# charge_cost is paid when the beam fires; it then drains
	# drain_base + drain_per_power * power energy per second while it lasts.
	# Damage: beam_burst * power on ignition, then beam_dps * power per second.
	"kamehameha":   {"name": "Kamehameha", "cost": 8.0, "cd": 0.25, "damage": 10,
					 "charge_cost": 30.0, "charge_time": 1.0, "beam_burst": 45.0, "beam_dps": 60.0,
					 "drain_base": 10.0, "drain_per_power": 10.0, "short_beam": 0.45},
	# Rasengan: does not pierce. Pushes the first enemy (and everyone behind
	# it) and grinds it: `damage` every tick. explode_damage = end explosion,
	# unlocked by mastery (RAS_EXPLODE_LEVEL). See rasengan_ball.gd.
	"rasengan":     {"name": "Rasengan", "cost": 20.0, "cd": 0.9, "damage": 6, "explode_damage": 30},
	# Clones are full copies of the player, see the CLONE_* rules below.
	# unlock = {discipline: level}: not in the tree, available as soon as the
	# mastery is reached (GameState.has_skill).
	"clones":       {"name": "Schattendoppelgänger", "cost": 30.0, "cd": 6.0, "unlock": {"energy_mastery": 15}},
	# Haki-Aura (Aura-Schub + Königshaki in one): grows with its own mastery,
	# see haki_radius / haki_stun / haki_edge below. Deals no damage.
	"haoshoku":     {"name": "Haki-Aura", "cost": 25.0, "cd": 4.0},
}

## One button per skill: input action, skill id, path.
## Keyboard: see GameInput.BINDINGS. Touch: a button appears once the skill is learned.
const SKILL_BUTTONS := [
	["skill_1", "getsuga", "sword"],
	["skill_2", "kamehameha", "energy"],
	["skill_3", "rasengan", "technique"],
	["skill_4", "clones", "technique"],
	["skill_5", "haoshoku", "power"],
]

## What the button of a skill action ("skill_1") is called on this device:
## the key, or the number on the touch button.
static func key_label(action: String) -> String:
	if DisplayServer.is_touchscreen_available():
		return action.trim_prefix("skill_")
	return OS.get_keycode_string(GameInputScript.BINDINGS[action][0])


## Buttons of the skills that can be aimed up / down and diagonally.
const AIMED_SKILLS := ["skill_1", "skill_2", "skill_3"]

# --- Rasengan: mastery level L (never capped) ---
## Ball at mastery 0: speed (px/s), range (px), hitbox radius (px), tick (s).
const RAS_SPEED := 420.0
const RAS_RANGE := 380.0
const RAS_RADIUS := 24.0
const RAS_TICK := 0.1
## Mastery level that unlocks the explosion at the end of the flight.
const RAS_EXPLODE_LEVEL := 30
## Ōdama-Rasengan: bigger and stronger (like the Kamehameha / Getsuga tiers).
const RAS_ODAMA_LEVEL := 55
const RAS_CHO_LEVEL := 100
const RAS_TIER_NAMES := ["Rasengan", "Ōdama-Rasengan", "Chō-Ōdama-Rasengan"]
const RAS_TIER_DAMAGE := [1.0, 1.5, 3.0]
const RAS_TIER_SIZE := [1.0, 1.5, 2.0]
const RAS_COLOR := Color(0.45, 0.8, 1.0)

## Own skill tree of the Rasengan (tab "Rasengan").
const SKILL_TREES := {
	"rasengan": {"name": "Rasengan", "short": "Rasengan", "skill": "rasengan", "color": Color(0.45, 0.8, 1.0)},
}

## Elements for the Rasengan tree. kind = damage type of the ball's hits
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


## Flight speed multiplier: +4 % per step, up to x2.5.
static func ras_speed(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 2.5)


## Range multiplier: +6 % per step, no limit.
static func ras_range(lvl: int) -> float:
	return 1.0 + 0.06 * steps(lvl)


## Size multiplier: +4 % per step, up to x2.5 (times the Ōdama size).
static func ras_size(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 2.5)


static func ras_tier(lvl: int) -> int:
	if lvl >= RAS_CHO_LEVEL:
		return 2
	return 1 if lvl >= RAS_ODAMA_LEVEL else 0


## Ball color for a set of elements (mixed).
static func ras_color(elements: Array) -> Color:
	if elements.is_empty():
		return RAS_COLOR
	var c := Color(0, 0, 0)
	for e: String in elements:
		c += RAS_ELEMENTS[e].color
	return c / elements.size()


# --- Energieniveau: mastery trained by spending energy ---
## Energy that has to be spent for one point of mastery XP.
const ENERGY_PER_XP := 10.0


## +10 max energy per step (no limit).
static func energy_max_bonus(lvl: int) -> float:
	return 10.0 * steps(lvl)


## Energy regeneration: +10 % of the base value per step (no limit).
static func energy_regen_bonus(lvl: int) -> float:
	return 0.1 * steps(lvl)


## Energy cost multiplier: -2 % of the current cost per step (never 0).
static func energy_cost_mult(lvl: int) -> float:
	return pow(0.98, steps(lvl))

## Skill tree nodes. Every level gives skill points; each rank costs 1 point.
##   tier : row in the tree (1 = bottom). A tier unlocks once enough points
##          are spent in that tree (TIER_POINTS). Tier 5 = fusions.
##   kind : passive  -> adds `stats` per rank (up to max)
##          active   -> unlocks `skill` (own button, see SKILL_BUTTONS)
##          modifier -> sets `flag` (Shunpo, Rüstungshaki ...)
##          evolution-> unlocks `mode` for U
##          fusion   -> sets `flag`; needs the points in `requires` in both trees
##   prof : optional proficiency requirement {discipline: level}. Skills only
##          appear in the tree once their tier is open AND this is met.
## Points that must be spent in a tree before a tier opens.
const TIER_POINTS := {1: 0, 2: 3, 3: 8, 4: 15}
## Trees with fewer nodes open their tiers earlier.
const TIER_POINTS_OF := {"energy": {1: 0, 2: 1, 3: 3, 4: 5}}
## Points needed in BOTH trees for a fusion node.
const FUSION_POINTS := 10
const FUSION_POINTS_ENERGY := 5   # small tree
## Skill points per level-up, plus a bonus point every N levels.
const POINTS_PER_LEVEL := 2
const BONUS_POINT_EVERY := 5
## After every node is maxed, each level adds one mastery rank instead.
const MASTERY_STATS := {"damage_mult": 0.02, "max_hp": 4.0}

const UPGRADES := [
	# ---------------- A. Schwert (Bleach) ----------------
	# (attack speed comes from Schwertkampf mastery, see sword_speed_bonus)
	{"id": "sword_crit", "tier": 1, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Kritische Klinge", "desc": "+8 % Krit-Chance", "stats": {"crit_chance": 0.08}},
	{"id": "sword_reach", "tier": 2, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Lange Klinge", "desc": "+15 % Schwertreichweite", "stats": {"reach_mult": 0.15}},
	{"id": "sword_pressure", "tier": 3, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Reiatsu-Druck", "desc": "Nahe Gegner nehmen 5 Schaden/Sek.", "stats": {"aura_damage": 5.0}},
	{"id": "getsuga", "prof": {"sword": 5}, "tier": 1, "path": "sword", "kind": "active", "skill": "getsuga", "max": 1,
	 "name": "Getsuga Tensho", "desc": "Sichelwelle, durchschlägt Gegner. Mit ↑ / ↓ nach oben, unten, schräg. Wächst mit der Meisterung"},
	{"id": "shunpo", "prof": {"sword": 20}, "tier": 3, "path": "sword", "kind": "modifier", "flag": "shunpo", "max": 1,
	 "name": "Shunpo", "desc": "Dash: weiter, kürzerer Cooldown, schneidet durch Gegner"},

	# ---------------- B. Energie (Dragon Ball) ----------------
	# (max energy and regeneration come from the Energieniveau mastery)
	{"id": "energy_knockback", "tier": 2, "path": "energy", "kind": "passive", "max": 5,
	 "name": "Wucht", "desc": "+30 % Rückstoß, +5 % Schaden", "stats": {"knockback_mult": 0.3, "damage_mult": 0.05}},
	{"id": "kamehameha", "tier": 1, "path": "energy", "kind": "active", "skill": "kamehameha", "max": 1,
	 "name": "Kamehameha", "desc": "Antippen = Ki-Blast, Halten = aufladen, Loslassen = Strahl. Sofort wieder halten = Dauerstrahl, solange Energie da ist"},

	# ---------------- C. Technik (Naruto) ----------------
	{"id": "tech_cooldown", "tier": 2, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Fingerzeichen", "desc": "-12 % Cooldowns", "stats": {"cooldown_reduction": 0.12}},
	{"id": "tech_speed", "tier": 1, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Ninja-Tempo", "desc": "+10 % Laufgeschwindigkeit", "stats": {"move_speed_mult": 0.10}},
	{"id": "tech_dodge", "tier": 2, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Tausch-Jutsu", "desc": "+8 % Ausweichchance", "stats": {"dodge": 0.08}},
	{"id": "tech_multihit", "tier": 3, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Schattenhiebe", "desc": "+20 % Chance auf Extra-Treffer", "stats": {"multi_hit": 0.20}},
	{"id": "rasengan", "prof": {"fist": 5}, "tier": 1, "path": "technique", "kind": "active", "skill": "rasengan", "max": 1,
	 "name": "Rasengan", "desc": "Wirbelkugel schiebt Gegner vor sich her und mahlt den vordersten. Mit ↑ / ↓ nach oben, unten, schräg. Eigener Baum (Tab Rasengan)"},

	# ---------------- D. Kraft & Haki (One Piece) ----------------
	{"id": "power_hp", "tier": 1, "path": "power", "kind": "passive", "max": 5,
	 "name": "Eiserner Körper", "desc": "+25 max. HP", "stats": {"max_hp": 25.0}},
	{"id": "power_armor", "tier": 2, "path": "power", "kind": "passive", "max": 5,
	 "name": "Haki-Panzer", "desc": "+8 % Schadensreduktion", "stats": {"armor": 0.08}},
	{"id": "power_lifesteal", "tier": 2, "path": "power", "kind": "passive", "max": 5,
	 "name": "Lebenshunger", "desc": "1 % Lebensraub (höchstens 4 % HP pro Sekunde), +40 Essenz-Magnet", "stats": {"lifesteal": 0.01, "magnet": 40.0}},
	{"id": "power_stun", "tier": 3, "path": "power", "kind": "passive", "max": 5,
	 "name": "Betäubungsschlag", "desc": "+10 % Chance auf Stun", "stats": {"stun_chance": 0.10}},
	{"id": "armament", "prof": {"fist": 10}, "tier": 1, "path": "power", "kind": "modifier", "flag": "armament", "max": 1,
	 "name": "Rüstungshaki", "desc": "3. Kombo-Treffer: doppelter Schaden, bricht Panzer"},
	{"id": "haoshoku", "prof": {"fist": 15}, "tier": 3, "path": "power", "kind": "active", "skill": "haoshoku", "max": 1,
	 "name": "Haki-Aura", "desc": "Druckwelle ohne Schaden: schaltet Gegner weit unter deinem Level sofort aus, betäubt Gegner in deinem Bereich, weit stärkere spüren nichts. Wirft Geschosse zurück. Eigene Meisterung: Radius, Betäubung und Haki-Stärke wachsen endlos"},

	# ---------------- Evolutionen (U, ab Pfad-Stufe 3) ----------------
	{"id": "evo_bankai", "prof": {"sword": 50}, "tier": 4, "path": "sword", "kind": "evolution", "mode": "bankai", "max": 1,
	 "name": "BANKAI", "desc": "U: Jeder Hieb schießt eine Schwertwelle, Dash schneidet ohne Cooldown, +Reichweite, Getsuga wird schwarz-rot, stärker und größer"},
	{"id": "evo_ssj", "prof": {"energy_mastery": SSJ_UNLOCK_LEVEL}, "tier": 4, "path": "energy", "kind": "evolution", "mode": "super_saiyan", "max": 1,
	 "name": "SUPER-SAIYAJIN", "desc": "U: Skills kosten keine Energie, +50 % Schaden. Eigene Meisterung: länger verwandelt, SSJ2 und SSJ3. U halten = Stufe wählen, im Modus U = nächste Stufe, U halten = abschalten"},
	{"id": "evo_sage", "prof": {"energy_mastery": 30}, "tier": 4, "path": "technique", "kind": "evolution", "mode": "sage", "max": 1,
	 "name": "SAGE-MODUS", "desc": "U: Naturenergie verlangsamt Gegner in der Nähe, heilt dich, +25 % Krit"},
	{"id": "evo_gear", "prof": {"fist": 50}, "tier": 4, "path": "power", "kind": "evolution", "mode": "gear", "max": 1,
	 "name": "GEAR-MODUS", "desc": "U: 60 HP-Schild (lädt nach), Kombo-Finisher erzeugen Schockwellen, Dreifachsprung"},

	# ---------------- Synergien (Stufe 5, passiv, Punkte in 2 Bäumen) ----------------
	# (id kept from the old Getsuga-Kamehameha node so saves keep their point)
	{"id": "fusion_gk", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "ki_blade", "max": 1,
	 "requires": {"sword": FUSION_POINTS, "energy": FUSION_POINTS_ENERGY}, "paths": ["sword", "energy"],
	 "name": "Ki-Klinge", "desc": "Ki fließt in die Klinge: Schwert +50 % Reichweite"},
	{"id": "fusion_sr", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "shunpo_rasengan", "max": 1,
	 "requires": {"sword": FUSION_POINTS, "technique": FUSION_POINTS}, "paths": ["sword", "technique"],
	 "name": "Shunpo-Sprengung", "desc": "Dash endet mit einer Explosion"},
	{"id": "fusion_sg", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "super_gear", "max": 1,
	 "requires": {"energy": FUSION_POINTS_ENERGY, "power": FUSION_POINTS}, "paths": ["energy", "power"],
	 "name": "Super-Gear", "desc": "Dauer-Aura: stößt Gegner weg, regeneriert HP"},

	# ---------------- Rasengan-Baum (eigener Tab, braucht das Rasengan) ----------------
	# Points here count only for this tree (TIER_POINTS like the others).
	# kind "element": puts an element into the ball (RAS_ELEMENTS). It
	# is in as soon as it is learned; any number works at the same time.
	{"id": "ras_power", "tier": 1, "path": "rasengan", "kind": "passive", "max": 5, "needs_skill": "rasengan",
	 "name": "Chakra-Dichte", "desc": "+15 % Rasengan-Schaden", "stats": {"rasengan_damage": 0.15}},
	{"id": "ras_spin", "tier": 1, "path": "rasengan", "kind": "passive", "max": 3, "needs_skill": "rasengan",
	 "name": "Wirbeltempo", "desc": "Rasengan mahlt 12 % schneller", "stats": {"rasengan_tick": 0.12}},
	{"id": "ras_wind", "prof": {"rasengan": 5}, "tier": 2, "path": "rasengan", "kind": "element", "element": "wind", "max": 3, "needs_skill": "rasengan",
	 "name": "Fūton: Wind", "desc": "Wind im Rasengan: Schnittschaden mit Blutung, größer, mahlt schneller"},
	{"id": "ras_fire", "prof": {"rasengan": 10}, "tier": 2, "path": "rasengan", "kind": "element", "element": "fire", "max": 3, "needs_skill": "rasengan",
	 "name": "Katon: Feuer", "desc": "Feuer im Rasengan: Feuerschaden, Getroffene brennen nach"},
	{"id": "ras_lightning", "prof": {"rasengan": 15}, "tier": 2, "path": "rasengan", "kind": "element", "element": "lightning", "max": 3, "needs_skill": "rasengan",
	 "name": "Raiton: Blitz", "desc": "Blitz im Rasengan: Blitzschaden springt auf alle mitgeschobenen Gegner über, am Ende Betäubung"},
	{"id": "ras_water", "prof": {"rasengan": 20}, "tier": 3, "path": "rasengan", "kind": "element", "element": "water", "max": 3, "needs_skill": "rasengan",
	 "name": "Suiton: Wasser", "desc": "Wasser im Rasengan: Wasserschaden, schiebt auch Schwere voll mit, weiter, Getroffene werden langsam"},
	{"id": "ras_earth", "prof": {"rasengan": 25}, "tier": 3, "path": "rasengan", "kind": "element", "element": "earth", "max": 3, "needs_skill": "rasengan",
	 "name": "Doton: Erde", "desc": "Erde im Rasengan: Schlagschaden, bricht Blocks, schiebt sogar Bosse"},
	{"id": "ras_finale", "prof": {"rasengan": RAS_EXPLODE_LEVEL}, "tier": 3, "path": "rasengan", "kind": "passive", "max": 3, "needs_skill": "rasengan",
	 "name": "Spiralfinale", "desc": "Explosion am Ende: +30 % Schaden und Radius", "stats": {"rasengan_finale": 0.3}},
	{"id": "ras_dual", "prof": {"rasengan": 45}, "tier": 4, "path": "rasengan", "kind": "modifier", "flag": "ras_dual", "max": 1, "needs_skill": "rasengan",
	 "name": "Elementfusion", "desc": "Die Elemente verstärken sich: +25 % Rasengan-Schaden, sobald mindestens zwei im Rasengan sind"},
]

## Evolution modes (U). Values are added to the stats while active. Each mode
## also has its own gameplay effect (skills_evolution.gd: _tick_mode / on_* hooks):
##   bankai       : every swing fires a sword wave, dash has no cooldown and cuts
##   super_saiyan : skills cost no energy; stages SSJ / SSJ2 / SSJ3 (SSJ_STAGES)
##                  from its own mastery, which also makes it last longer
##   sage         : enemies nearby are slowed, HP regeneration
##   gear         : rechargeable shield, combo finishers send shockwaves, +1 air jump
## Any 2 or more evolutions can be fused (FUSION tab): all effects at once.
## super_saiyan's stats come from its current stage (SSJ_STAGES), not here.
const MODES := {
	"bankai":       {"name": "BANKAI", "duration": 12.0, "color": Color(0.7, 0.05, 0.1),
					 "stats": {"reach_mult": 0.4, "attack_speed": 0.3, "move_speed_mult": 0.2, "damage_mult": 0.2}},
	"super_saiyan": {"name": "SUPER-SAIYAJIN", "duration": 12.0, "color": Color(1.0, 0.85, 0.2),
					 "stats": {}},
	"sage":         {"name": "SAGE-MODUS", "duration": 12.0, "color": Color(1.0, 0.5, 0.1),
					 "stats": {"crit_chance": 0.25, "attack_speed": 0.3, "move_speed_mult": 0.3}},
	"gear":         {"name": "GEAR-MODUS", "duration": 12.0, "color": Color(1.0, 0.45, 0.55),
					 "stats": {"damage_mult": 0.6, "knockback_mult": 0.5, "move_speed_mult": 0.15}},
}

## XP needed for the next level. Grows quadratically so the tree (100 ranks)
## is complete around stage 15 of one clean run, instead of stage 6 before.
## Later stages give more XP (EnemyData.STAGE_SCALING), which keeps levels
## coming at a steady pace.
static func xp_for_level(level: int) -> int:
	return int(round(10.0 + 3.0 * level + 0.6 * level * level))


# ---------------------------------------------------------------------------
# Proficiency (Meisterung): grows by USING things, never capped.
# ---------------------------------------------------------------------------

## Disciplines that gain proficiency: the two fighting styles + every skill.
const STYLES := {
	"sword": {"name": "Schwertkampf", "color": Color(0.75, 0.8, 0.95)},
	"fist":  {"name": "Faustkampf", "color": Color(1.0, 0.6, 0.35)},
}
## Damage bonus per proficiency level (unbounded).
const PROF_DAMAGE_PER_LEVEL := 0.01
## All masteries are stretched to level 100 (MasteryData lists what they
## unlock on the way; after that they go on forever). The growth formulas
## below count in STEPS of 5 levels: "+4 % per step" = +0.8 % per level.
const LEVELS_PER_STEP := 5.0
## Proficiency XP per action, before PROF_XP_GAIN (applies to every mastery,
## see GameState.add_prof).
const PROF_XP_GAIN := 1.3
const PROF_XP_HIT := 1        # every melee hit that lands
const PROF_XP_SKILL := 3      # every skill use


## Proficiency XP needed to go from level L to L+1.
## Level 100 takes 11100 XP in total.
static func prof_xp_for(level: int) -> int:
	return 12 + 2 * level


## Total proficiency XP needed to reach level L from zero.
static func prof_xp_total(level: int) -> int:
	return level * (level + 11)


## Level reached with `xp` total proficiency XP (inverse of prof_xp_total).
static func prof_level_at(xp: int) -> int:
	var lvl := maxi(0, int((sqrt(121.0 + 4.0 * maxi(xp, 0)) - 11.0) * 0.5))
	while prof_xp_total(lvl + 1) <= xp:
		lvl += 1
	while lvl > 0 and prof_xp_total(lvl) > xp:
		lvl -= 1
	return lvl


## Saves from before the stretch (version 1: 12 + 6L XP per level). An old
## level becomes five new ones, so all numbers stay the same and everything
## unlocked stays unlocked (no unlock moved up by more than x5).
static func prof_xp_from_v1(xp: int) -> int:
	var old := 0
	while xp >= 12 + 6 * old:
		xp -= 12 + 6 * old
		old += 1
	var exact := LEVELS_PER_STEP * (old + float(xp) / (12 + 6 * old))
	var lvl := int(exact)
	return prof_xp_total(lvl) + int((exact - lvl) * prof_xp_for(lvl))


## Mastery level in growth steps (see LEVELS_PER_STEP).
static func steps(lvl: int) -> float:
	return lvl / LEVELS_PER_STEP


# --- Haki-Aura: everything grows with its mastery level L (never capped) ---
static func haki_radius(lvl: int) -> float:
	return 150.0 + 28.0 * steps(lvl)


static func haki_stun(lvl: int, boss: bool) -> float:
	return minf(0.3 + 0.03 * steps(lvl), 2.0) if boss else 0.6 + 0.1 * steps(lvl)


## Haki decides by level: edge = (player level + haki bonus) - enemy level
## (EnemyData.enemy_level).
##   edge >= HAKI_FAR          knocked out at once
##   HAKI_NEAR .. HAKI_FAR     stunned, knock-out chance rises linearly 0..100 %
##   -HAKI_NEAR .. HAKI_NEAR   "my range": fully stunned
##   -HAKI_FAR .. -HAKI_NEAR   stun and push fade linearly to nothing
##   edge <= -HAKI_FAR         no effect
const HAKI_NEAR := 5.0
const HAKI_FAR := 30.0
## Player levels that one mastery level is worth. At mastery 100 this equals
## HAKI_FAR: enemies of the player's own level are knocked out at once.
const HAKI_LEVEL_WORTH := 0.3


static func haki_bonus(lvl: int) -> float:
	return HAKI_LEVEL_WORTH * lvl


static func haki_edge(player_level: int, lvl: int, enemy_level: int) -> float:
	return player_level + haki_bonus(lvl) - enemy_level


## Chance to knock the enemy out at once.
static func haki_ko_chance(edge: float) -> float:
	return clampf((edge - HAKI_NEAR) / (HAKI_FAR - HAKI_NEAR), 0.0, 1.0)


## Strength of stun and push (1 = full, 0 = the enemy doesn't care).
static func haki_grip(edge: float) -> float:
	return clampf((edge + HAKI_FAR) / (HAKI_FAR - HAKI_NEAR), 0.0, 1.0)


# --- Sprung & Flug: mastered by jumping ---
## Discipline that is not a style or a skill. Flying stays a secret until it
## is unlocked: `secret_name` is shown until then (Marcel: no spoilers).
const EXTRA_DISCIPLINES := {
	"flight": {"name": "Sprung & Flug", "secret_name": "Sprung", "color": Color(0.6, 0.9, 1.0)},
	"energy_mastery": {"name": "Energieniveau", "color": Color(1.0, 0.85, 0.3)},
	"super_saiyan": {"name": "Super-Saiyajin", "color": Color(1.0, 0.9, 0.35)},
}
const FLIGHT_XP_JUMP := 1
const FLIGHT_XP_AIR_JUMP := 2
## Extra air jumps from mastery, and the level that unlocks flying.
const FLIGHT_AIR_JUMP_LEVELS := [10, 25, 70]
const FLIGHT_LEVEL := 40


## Jump strength multiplier: +4 % per step, capped at x2 (the camera
## must still keep up; past the cap flying takes over).
static func flight_jump_mult(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 2.0)


static func flight_air_jumps(lvl: int) -> int:
	var n := 0
	for l: int in FLIGHT_AIR_JUMP_LEVELS:
		if lvl >= l:
			n += 1
	return n


## Climb speed while flying (px/s); grows forever with mastery.
static func flight_speed(lvl: int) -> float:
	return 220.0 + 12.0 * steps(maxi(0, lvl - FLIGHT_LEVEL))


## Schwertkampf: swings get faster with mastery, +5 % per step up to x2
## (replaces the old tree node "Flinke Klinge", which gave up to +75 %).
static func sword_speed_bonus(lvl: int) -> float:
	return minf(0.05 * steps(lvl), 1.0)


## Faustkampf: reach of punches grows with mastery (rubber arms).
static func fist_reach(lvl: int) -> float:
	return minf(1.0 + 0.035 * steps(lvl), 2.5)


# --- Kamehameha: mastery level L (never capped) ---
## Super-Kamehameha (x1.5 damage), 10×-Kamehameha (x10) and the divine
## Kamehameha (x20) unlock by mastery.
const KAME_SUPER_LEVEL := 20
const KAME_10X_LEVEL := 60
const KAME_GOD_LEVEL := 100
const KAME_TIER_NAMES := ["Kamehameha", "Super-Kamehameha", "10×-Kamehameha", "Göttliches Kamehameha"]
const KAME_TIER_DAMAGE := [1.0, 1.5, 10.0, 20.0]
## Shortest beam per tier (px); it grows with the charge from there, no cap.
const KAME_MIN_LENGTH := [900.0, 1000.0, 1200.0, 1400.0]
## Beam length gained per point of charge power above 1.
const KAME_LENGTH_PER_POWER := 300.0


static func kame_tier(lvl: int) -> int:
	if lvl >= KAME_GOD_LEVEL:
		return 3
	if lvl >= KAME_10X_LEVEL:
		return 2
	if lvl >= KAME_SUPER_LEVEL:
		return 1
	return 0


## Charge speed multiplier: +4 % per step, no limit.
static func kame_charge_rate(lvl: int) -> float:
	return 1.0 + 0.04 * steps(lvl)


## Energy cost multiplier: -3 % of the current cost per step (never 0).
static func kame_cost_mult(lvl: int) -> float:
	return pow(0.97, steps(lvl))


## Beam (color, core) per tier: blue/white, bright cyan/white-hot,
## deep blue-violet/light lilac, divine red/warm white.
static func kame_colors(tier: int) -> Array:
	match tier:
		1:
			return [Color(0.25, 0.95, 1.0), Color(1.0, 1.0, 0.92)]
		2:
			return [Color(0.38, 0.28, 1.0), Color(0.88, 0.85, 1.0)]
		3:
			return [Color(1.0, 0.25, 0.2), Color(1.0, 0.95, 0.8)]
	return [Color(0.4, 0.8, 1.0), Color(1, 1, 1)]


static func kame_length(tier: int, power: float) -> float:
	return KAME_MIN_LENGTH[tier] + KAME_LENGTH_PER_POWER * maxf(power - 1.0, 0.0)


## Beam thickness (hitbox): grows with the charge, no limit.
static func kame_thickness(power: float) -> float:
	return 30.0 + 45.0 * sqrt(power)


## Radius of the charge ball: no limit either, always a bit slimmer than the
## beam it turns into.
static func kame_ball_radius(power: float) -> float:
	return 4.0 + 22.0 * sqrt(power)


# --- Getsuga Tenshō: mastery level L (never capped) ---
## The crescent grows with mastery (size up to GETSUGA_MAX_SIZE, range
## without limit). Stronger forms unlock like the Kamehameha's.
const GETSUGA_CROSS_LEVEL := 20
const GETSUGA_FINAL_LEVEL := 60
const GETSUGA_MUGETSU_LEVEL := 100
const GETSUGA_TIER_NAMES := ["Getsuga Tenshō", "Getsuga Jūjishō", "Saigo no Getsuga", "Mugetsu"]
const GETSUGA_TIER_DAMAGE := [1.0, 1.5, 3.0, 5.0]
const GETSUGA_TIER_SIZE := [1.0, 1.15, 1.35, 1.6]
## Crescent height (px, half) and flight time at mastery 0.
const GETSUGA_BASE_HALF_HEIGHT := 60.0
const GETSUGA_BASE_LIFE := 1.1
const GETSUGA_SPEED := 820.0
const GETSUGA_MAX_SIZE := 3.0
## Bankai: the crescent turns black-red and is stronger, bigger, longer.
const GETSUGA_BANKAI := {"damage": 1.6, "size": 1.4, "range": 1.5}


static func getsuga_tier(lvl: int) -> int:
	if lvl >= GETSUGA_MUGETSU_LEVEL:
		return 3
	if lvl >= GETSUGA_FINAL_LEVEL:
		return 2
	if lvl >= GETSUGA_CROSS_LEVEL:
		return 1
	return 0


## Size multiplier from mastery: +4 % per step (capped so it stays readable).
static func getsuga_size(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), GETSUGA_MAX_SIZE)


## Range multiplier from mastery: +5 % per step, no limit.
static func getsuga_range(lvl: int) -> float:
	return 1.0 + 0.05 * steps(lvl)


## Crescent (glow, edge) colors per tier, and the Bankai black-red.
static func getsuga_colors(tier: int, bankai: bool) -> Array:
	if bankai:
		return [Color(0.85, 0.05, 0.1), Color(0.05, 0.0, 0.03)]
	match tier:
		1:
			return [Color(0.35, 0.95, 1.0), Color(1.0, 1.0, 0.95)]
		2:
			return [Color(0.75, 0.8, 1.0), Color(1.0, 1.0, 1.0)]
		3:
			return [Color(0.2, 0.1, 0.38), Color(0.8, 0.65, 1.0)]
	return [Color(0.6, 0.85, 1.0), Color(1, 1, 1)]


# --- Super-Saiyajin: own mastery level L (never capped), trained in the mode ---
## Energieniveau needed to learn the evolution.
const SSJ_UNLOCK_LEVEL := 45
## Mastery levels that unlock SSJ2, SSJ3 and SSJ Blue.
const SSJ_STAGE_LEVELS := [0, 25, 60, 100]
## Per stage: name, stat bonus while active, how fast the timer runs down
## (SSJ3 burns out fast), hair spikes and aura size.
const SSJ_STAGES := [
	{"name": "SUPER-SAIYAJIN", "short": "SSJ", "stats": {"damage_mult": 0.5}, "drain": 1.0, "spike": 1.35, "aura": 1.0},
	{"name": "SUPER-SAIYAJIN 2", "short": "SSJ2", "stats": {"damage_mult": 1.0, "move_speed_mult": 0.1, "attack_speed": 0.15},
	 "drain": 1.5, "spike": 1.55, "aura": 1.15},
	{"name": "SUPER-SAIYAJIN 3", "short": "SSJ3", "stats": {"damage_mult": 1.8, "move_speed_mult": 0.2, "attack_speed": 0.3},
	 "drain": 2.5, "spike": 1.6, "aura": 1.3},
	{"name": "SUPER-SAIYAJIN BLUE", "short": "BLUE", "stats": {"damage_mult": 2.6, "move_speed_mult": 0.3, "attack_speed": 0.4},
	 "drain": 3.0, "spike": 1.55, "aura": 1.45},
]
## Base time in the mode (s) and seconds added per mastery step (no cap).
const SSJ_BASE_DURATION := 12.0
const SSJ_DURATION_PER_STEP := 1.0
## Mastery XP: per transformation, and per second in the mode x stage.
const SSJ_XP_TRANSFORM := 2
const SSJ_XP_PER_SEC := 1.0
## Holding U while untransformed charges up: one stage per this many seconds.
const SSJ_CHARGE_PER_STAGE := 0.8
## Transformation (scream) time: from normal and per stage step.
const SSJ_POWERUP_TIME := 0.9
const SSJ_STEP_TIME := 0.55


## Highest stage (1-4) unlocked at mastery `lvl`.
static func ssj_max_stage(lvl: int) -> int:
	var n := 0
	for l: int in SSJ_STAGE_LEVELS:
		if lvl >= l:
			n += 1
	return n


static func ssj_duration(lvl: int) -> float:
	return SSJ_BASE_DURATION + SSJ_DURATION_PER_STEP * steps(lvl)


## Aura size from mastery: +4 % per step, capped so it stays readable.
static func ssj_aura_scale(lvl: int) -> float:
	return minf(1.0 + 0.04 * steps(lvl), 1.6)


## Lightning sparks: how many per second-ish and how big, from mastery.
static func ssj_spark_rate(lvl: int) -> float:
	return minf(3.0 + 0.5 * steps(lvl), 14.0)


static func ssj_spark_size(lvl: int) -> float:
	return minf(1.0 + 0.05 * steps(lvl), 2.2)


## One-line summary of what a discipline's mastery does at level `lvl`.
# --- Schattendoppelgänger: everything grows with the clone mastery L ---
## Clones are real copies of the player (player.tscn driven by clone_brain.gd)
## with the player's build and masteries. Mastery decides how many come, how
## strong they are, what they can do and how clever they fight. At
## CLONE_COPY_LEVEL they are exact copies (100 % HP and damage, everything).
const CLONE_COPY_LEVEL := 100
## Hard cap on clones at once (each one is a full fighter; phones).
const CLONE_MAX := 8
## Clone mastery XP per clone hit, shared by the squad (plus PROF_XP_SKILL
## per summon): the squad trains about as fast as one fighter.
const CLONE_XP_HIT := 1
## What clones can do, by mastery level (level, key, text for the menu).
const CLONE_ABILITIES := [
	[0, "basic", "laufen, einzelne Hiebe"],
	[10, "jump", "springen, Doppelsprung"],
	[20, "combo", "volle Kombo"],
	[30, "dash", "ausweichen (Dash)"],
	[40, "skill1", "1 Skill"],
	[50, "skill2", "2 Skills"],
	[60, "skill3", "3 Skills"],
	[70, "skills", "alle Skills"],
	[80, "fusion", "Fusionskerne"],   # and flying, see clone_ability_text
	[100, "evolution", "Evolution (U): exakte Kopie"],
]


## One clone at level 0, one more every ten levels.
static func clone_count(lvl: int) -> int:
	return mini(1 + lvl / 10, CLONE_MAX)


## Share of the player's max HP and damage: 25 % -> 100 % at CLONE_COPY_LEVEL.
static func clone_power(lvl: int) -> float:
	return clampf(0.25 + 0.75 * float(lvl) / CLONE_COPY_LEVEL, 0.25, 1.0)


## 0 = dumb, 1 = as smart as they get (reaction, dodging, target choice).
static func clone_smarts(lvl: int) -> float:
	return clampf(float(lvl) / CLONE_COPY_LEVEL, 0.0, 1.0)


static func clone_can(lvl: int, ability: String) -> bool:
	for a: Array in CLONE_ABILITIES:
		if a[1] == ability:
			return lvl >= int(a[0])
	return false


## How many of the player's skills a clone may use (in key order).
static func clone_skill_slots(lvl: int) -> int:
	if lvl >= 70:
		return 99
	if lvl >= 40:
		return 1 + (lvl - 40) / 10
	return 0


## Menu text of a clone ability. Clones also learn to fly with the fusion
## cores, but that is only mentioned once the player can fly.
static func clone_ability_text(a: Array, can_fly: bool) -> String:
	return a[2] + (", Fliegen" if can_fly and a[1] == "fusion" else "")


static func _clone_ability_now(lvl: int, can_fly: bool) -> String:
	var txt := ""
	for a: Array in CLONE_ABILITIES:
		if lvl >= int(a[0]):
			txt = clone_ability_text(a, can_fly)
	return txt


## `can_fly`: the player has unlocked flying (else the text keeps it secret).
static func prof_effect(id: String, lvl: int, can_fly := false) -> String:
	match id:
		"fist":
			return "Schlagschaden · Reichweite +%d %%" % int(round((fist_reach(lvl) - 1.0) * 100.0))
		"sword":
			return "Schnittschaden (Blutung) · Angriffstempo +%d %%" % int(round(sword_speed_bonus(lvl) * 100.0))
		"clones":
			return "%d Klon%s · %d %% Leben/Schaden · %s" % [clone_count(lvl), "" if clone_count(lvl) == 1 else "e", int(round(clone_power(lvl) * 100.0)), _clone_ability_now(lvl, can_fly)]
		"haoshoku":
			return "Radius %d · Betäubung %.1f s · Haki-Stärke: dein Level +%d" % [int(haki_radius(lvl)), haki_stun(lvl, false), int(haki_bonus(lvl))]
		"flight":
			var t := "Sprung +%d %% · %d Extra-Sprünge" % [int(round((flight_jump_mult(lvl) - 1.0) * 100.0)), flight_air_jumps(lvl)]
			if lvl >= FLIGHT_LEVEL:
				t += " · FLIEGEN, %d px/s" % int(flight_speed(lvl))
			return t
		"getsuga":
			var t := "Schnittschaden · Sichel +%d %% · Reichweite +%d %%" % [int(round((getsuga_size(lvl) - 1.0) * 100.0)), int(round((getsuga_range(lvl) - 1.0) * 100.0))]
			var gt := getsuga_tier(lvl)
			t += " · " + GETSUGA_TIER_NAMES[gt]
			return t
		"rasengan":
			var t := "Tempo +%d %% · Reichweite +%d %% · Größe +%d %%" % [int(round((ras_speed(lvl) - 1.0) * 100.0)), int(round((ras_range(lvl) - 1.0) * 100.0)), int(round((ras_size(lvl) - 1.0) * 100.0))]
			if lvl >= RAS_EXPLODE_LEVEL:
				t += " · Explosion am Ende"
			if ras_tier(lvl) > 0:
				t += " · " + RAS_TIER_NAMES[ras_tier(lvl)]
			return t
		"super_saiyan":
			var t := "Dauer %d s · Aura +%d %%" % [int(ssj_duration(lvl)), int(round((ssj_aura_scale(lvl) - 1.0) * 100.0))]
			var st := ssj_max_stage(lvl)
			t += " · bis " + SSJ_STAGES[st - 1].short
			return t
		"energy_mastery":
			return "Max. Energie +%d · Regeneration +%d %% · Verbrauch -%d %%" % [int(energy_max_bonus(lvl)), int(round(energy_regen_bonus(lvl) * 100.0)), int(round((1.0 - energy_cost_mult(lvl)) * 100.0))]
		"kamehameha":
			var t := "Energieschaden · Laden +%d %% schneller · Verbrauch -%d %%" % [int(round((kame_charge_rate(lvl) - 1.0) * 100.0)), int(round((1.0 - kame_cost_mult(lvl)) * 100.0))]
			var tier := kame_tier(lvl)
			t += " · " + KAME_TIER_NAMES[tier]
			return t
	return ""


## `lvl`: current mastery level, for names that would spoil a later unlock.
static func discipline_name(id: String, lvl := 0) -> String:
	if STYLES.has(id):
		return STYLES[id].name
	if EXTRA_DISCIPLINES.has(id):
		var d: Dictionary = EXTRA_DISCIPLINES[id]
		if id == "flight" and lvl < FLIGHT_LEVEL:
			return d.secret_name
		return d.name
	if SKILLS.has(id):
		return SKILLS[id].name
	return id


# ---------------------------------------------------------------------------
# Free fusions (FUSION tab of the skill tree)
# ---------------------------------------------------------------------------

## Any 2 or more learned active skills can be fused into ONE new technique:
## a "Fusionskern" (fusion core). It does not fire the original skills; every
## part adds its own trait to the core (FUSION_TRAITS), and the more parts,
## the more expensive (skill points) and the stronger (FUSION_POWER, bonus
## tiers in FUSION_TIERS). Fusion slots use keys 6 / 7 (touch: own buttons).
const SKILL_FUSION_SLOTS := 2
const FUSION_BUTTONS := ["skill_6", "skill_7"]
## Two or more learned evolutions can be fused into one U mode (all
## effects). Price per extra evolution: 2 = 10, 3 = 20, 4 = 30 points.
const EVO_FUSION_PRICE := 10


static func evo_fusion_price(n: int) -> int:
	return EVO_FUSION_PRICE * maxi(1, n - 1)

## What each part adds to a fusion core. dmg = its share of the core's damage.
const FUSION_TRAITS := {
	"getsuga":    {"dmg": 24.0, "color": Color(0.6, 0.85, 1.0), "trait": "Klingen: Kern durchschlägt alles, Sichelklingen kreisen mit"},
	"kamehameha": {"dmg": 28.0, "color": Color(0.35, 0.75, 1.0), "trait": "Ki: beim Platzen ein Strahl nach vorn UND hinten"},
	"rasengan":   {"dmg": 18.0, "color": Color(0.55, 0.95, 1.0), "trait": "Wirbel: trifft mehrfach, saugt Gegner an"},
	"clones":     {"dmg": 14.0, "color": Color(0.95, 0.95, 1.0), "trait": "Doppelgänger: der Kern teilt sich in drei"},
	"haoshoku":   {"dmg": 16.0, "color": Color(0.65, 0.2, 0.9), "trait": "Haki-Aura: Start-Druckwelle wirft Geschosse zurück, Getroffene werden betäubt, Finale +60 % Radius"},
}
## Extra effects by number of parts (cumulative).
const FUSION_TIERS := {
	3: "Resonanz: Finale-Explosion +50 % Radius",
	4: "Sog: der Kern zieht alle Gegner in der Nähe zusammen",
	5: "Allfusion: das Finale explodiert zweimal und trifft jeden Gegner auf dem Schirm",
}
const FUSION_TITLES := {2: "Duo-Kern", 3: "Trio-Kern", 4: "Quartett-Kern", 5: "Allkern"}
const FUSION_SHORT := {2: "Duo", 3: "Trio", 4: "Quart", 5: "ALL"}


## Skill points to fuse n parts: 6, 12, 20, 30.
static func fusion_price(n: int) -> int:
	return n * (n + 1)


## Damage multiplier of a core with n parts: x1.5, 2.0, 2.5, 3.0.
static func fusion_power(n: int) -> float:
	return 1.0 + 0.5 * (n - 1)


## Energy cost used by a skill when fused (Kamehameha counts its beam cost).
static func fusion_part_cost(id: String) -> float:
	var s: Dictionary = SKILLS[id]
	if id == "kamehameha":
		return float(s.charge_cost)
	return float(s.cost)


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
	return "%s (%s)" % [FUSION_TITLES.get(parts.size(), "Kern"), "·".join(names)]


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
		names.append(MODES[m].name)
	return " × ".join(names)


## Popup words for damage types (weak / resistant).
const KIND_LABELS := {
	"cut": "SCHNITT", "blunt": "SCHLAG", "energy": "ENERGIE",
	"fire": "FEUER", "lightning": "BLITZ", "water": "WASSER",
}


## Short skill names for the small touch buttons.
const SHORT_NAMES := {
	"getsuga": "Getsuga", "kamehameha": "Kame",
	"rasengan": "Rasen", "clones": "Klone", "haoshoku": "Haki",
}


static func short_name(id: String) -> String:
	return SHORT_NAMES.get(id, SKILLS[id].name if SKILLS.has(id) else id)


## Points needed in tree `path` before `tier` opens.
static func tier_points(path: String, tier: int) -> int:
	return int(TIER_POINTS_OF.get(path, TIER_POINTS).get(tier, 0))


static func find(id: String) -> Dictionary:
	for u: Dictionary in UPGRADES:
		if u.id == id:
			return u
	return {}
