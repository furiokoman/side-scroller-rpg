class_name SkillData
## The skill tree and what is built from it, as plain data: the four paths,
## the active skills (cost, cooldown, damage), the tree nodes, the Rasengan
## elements, the evolutions (U) and the fusion cores.
## To add a new node, append an entry to UPGRADES. No other code needed for
## passives; actives and flags are handled in scripts/player/skills.gd.
## What grows by using things (the masteries) is in data/mastery_data.gd.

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
	# unlocked by mastery (MasteryData.RAS_EXPLODE_LEVEL). See rasengan_ball.gd.
	"rasengan":     {"name": "Rasengan", "cost": 20.0, "cd": 0.9, "damage": 6, "explode_damage": 30},
	# Clones are full copies of the player, see the CLONE_* rules below.
	# unlock = {discipline: level}: not in the tree, available as soon as the
	# mastery is reached (GameState.has_skill).
	"clones":       {"name": "Schattendoppelgänger", "cost": 30.0, "cd": 6.0, "unlock": {"energy_mastery": 15}},
	# Haki-Aura (Aura-Schub + Königshaki in one): grows with its own mastery,
	# see MasteryData.haki_radius / MasteryData.haki_stun / MasteryData.haki_edge in MasteryData. Deals no damage.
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
## the key, the controller button, or the number on the touch button.
static func key_label(action: String) -> String:
	return GameInputScript.button_name(action)


## Evolution texts below call the button "U"; this puts in its real name.
static func with_u_label(text: String) -> String:
	return RegEx.create_from_string("\\bU\\b").sub(text, key_label("ultimate"), true)


## Buttons of the skills that can be aimed up / down and diagonally.
const AIMED_SKILLS := ["skill_1", "skill_2", "skill_3"]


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


## Ball color for a set of elements (mixed).
static func ras_color(elements: Array) -> Color:
	if elements.is_empty():
		return MasteryData.RAS_COLOR
	var c := Color(0, 0, 0)
	for e: String in elements:
		c += RAS_ELEMENTS[e].color
	return c / elements.size()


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
	# (attack speed comes from Schwertkampf mastery, see MasteryData.sword_speed_bonus)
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
	{"id": "evo_ssj", "prof": {"energy_mastery": MasteryData.SSJ_UNLOCK_LEVEL}, "tier": 4, "path": "energy", "kind": "evolution", "mode": "super_saiyan", "max": 1,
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
	{"id": "ras_finale", "prof": {"rasengan": MasteryData.RAS_EXPLODE_LEVEL}, "tier": 3, "path": "rasengan", "kind": "passive", "max": 3, "needs_skill": "rasengan",
	 "name": "Spiralfinale", "desc": "Explosion am Ende: +30 % Schaden und Radius", "stats": {"rasengan_finale": 0.3}},
	{"id": "ras_dual", "prof": {"rasengan": 45}, "tier": 4, "path": "rasengan", "kind": "modifier", "flag": "ras_dual", "max": 1, "needs_skill": "rasengan",
	 "name": "Elementfusion", "desc": "Die Elemente verstärken sich: +25 % Rasengan-Schaden, sobald mindestens zwei im Rasengan sind"},
]

## Evolution modes (U). Values are added to the stats while active. Each mode
## also has its own gameplay effect (skills_evolution.gd: _tick_mode / on_* hooks):
##   bankai       : every swing fires a sword wave, dash has no cooldown and cuts
##   super_saiyan : skills cost no energy; stages SSJ / SSJ2 / SSJ3 (MasteryData.SSJ_STAGES)
##                  from its own mastery, which also makes it last longer
##   sage         : enemies nearby are slowed, HP regeneration
##   gear         : rechargeable shield, combo finishers send shockwaves, +1 air jump
## Any 2 or more evolutions can be fused (FUSION tab): all effects at once.
## super_saiyan's stats come from its current stage (MasteryData.SSJ_STAGES), not here.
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


## The two fighting styles of the basic combo. Each has its own mastery
## (MasteryData), like every skill.
const STYLES := {
	"sword": {"name": "Schwertkampf", "color": Color(0.75, 0.8, 0.95)},
	"fist":  {"name": "Faustkampf", "color": Color(1.0, 0.6, 0.35)},
}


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
	if _by_id.is_empty():
		for u: Dictionary in UPGRADES:
			_by_id[u.id] = u
	return _by_id.get(id, {})


## id -> node, filled on first use. find() is asked many times per frame
## (stats, visuals), so it must not walk the whole list every time.
static var _by_id := {}
