class_name SkillData
## Everything about the level-up system lives here as plain data:
## paths, active skills (K / L), upgrade cards, evolutions (U) and fusions.
## To add a new upgrade, append an entry to UPGRADES. No other code needed
## for passives; actives and flags are handled in scripts/player/skills.gd.

## The four affinities. Colors are used for cards, auras and the HUD.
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
	"explosion_mult": 1.0,
	"knockback_mult": 1.0,
	"cooldown_reduction": 0.0,  # 0.3 = 30 % shorter cooldowns
	"move_speed_mult": 1.0,
	"dodge": 0.0,
	"multi_hit": 0.0,           # chance for an extra half-damage hit
	"lifesteal": 0.0,
	"stun_chance": 0.0,
	"magnet": 130.0,            # XP orb pickup radius
	"clone_count": 2,
}

## Active skills. cost = energy, cd = cooldown in seconds.
## Every learned skill has its own button (see SKILL_BUTTONS).
const SKILLS := {
	"getsuga":      {"name": "Getsuga Tensho", "cost": 22.0, "cd": 0.8, "damage": 28},
	"kamehameha":   {"name": "Kamehameha", "cost": 8.0, "cd": 0.25, "damage": 10,
					 "charge_cost": 30.0, "charge_time": 1.0, "beam_damage": 75},
	"rasengan":     {"name": "Rasengan", "cost": 20.0, "cd": 0.9, "damage": 6, "explode_damage": 22},
	"getsuga_kamehameha": {"name": "Getsuga-Kamehameha", "cost": 35.0, "cd": 1.2, "damage": 90},
	"aura_burst":   {"name": "Aura-Schub", "cost": 20.0, "cd": 1.5, "damage": 16, "radius": 170.0},
	"clones":       {"name": "Schattendoppelgänger", "cost": 30.0, "cd": 6.0, "damage": 7, "duration": 7.0},
	"haoshoku":     {"name": "Königshaki", "cost": 35.0, "cd": 7.0, "damage": 6, "radius": 480.0, "stun": 2.2},
}

## One button per skill: input action, skill id, short label, path.
## Keyboard: 1-6. Touch: a button appears once the skill is learned.
const SKILL_BUTTONS := [
	["skill_1", "getsuga", "1", "sword"],
	["skill_2", "kamehameha", "2", "energy"],
	["skill_3", "aura_burst", "3", "energy"],
	["skill_4", "rasengan", "4", "technique"],
	["skill_5", "clones", "5", "technique"],
	["skill_6", "haoshoku", "6", "power"],
]

## Skill tree nodes. Every level gives skill points; each rank costs 1 point.
##   tier : row in the tree (1 = bottom). A tier unlocks once enough points
##          are spent in that tree (TIER_POINTS). Tier 5 = fusions.
##   kind : passive  -> adds `stats` per rank (up to max)
##          active   -> unlocks `skill` (own button, see SKILL_BUTTONS)
##          modifier -> sets `flag` (Shunpo, Rüstungshaki ...)
##          evolution-> unlocks `mode` for U
##          fusion   -> sets `flag`; needs FUSION_POINTS in both trees
##   prof : optional proficiency requirement {discipline: level}. Skills only
##          appear in the tree once their tier is open AND this is met.
## Points that must be spent in a tree before a tier opens.
const TIER_POINTS := {1: 0, 2: 3, 3: 8, 4: 15}
## Points needed in BOTH trees for a fusion node.
const FUSION_POINTS := 10
## Skill points per level-up, plus a bonus point every N levels.
const POINTS_PER_LEVEL := 2
const BONUS_POINT_EVERY := 5
## After every node is maxed, each level adds one mastery rank instead.
const MASTERY_STATS := {"damage_mult": 0.02, "max_hp": 4.0}

const UPGRADES := [
	# ---------------- A. Schwert (Bleach) ----------------
	{"id": "sword_speed", "tier": 1, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Flinke Klinge", "desc": "+15 % Angriffstempo", "stats": {"attack_speed": 0.15}},
	{"id": "sword_crit", "tier": 2, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Kritische Klinge", "desc": "+8 % Krit-Chance", "stats": {"crit_chance": 0.08}},
	{"id": "sword_reach", "tier": 2, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Lange Klinge", "desc": "+15 % Schwertreichweite", "stats": {"reach_mult": 0.15}},
	{"id": "sword_pressure", "tier": 3, "path": "sword", "kind": "passive", "max": 5,
	 "name": "Reiatsu-Druck", "desc": "Nahe Gegner nehmen 5 Schaden/Sek.", "stats": {"aura_damage": 5.0}},
	{"id": "getsuga", "prof": {"sword": 2}, "tier": 1, "path": "sword", "kind": "active", "skill": "getsuga", "max": 1,
	 "name": "Getsuga Tensho", "desc": "Taste 1: Sichelwelle, durchschlägt Gegner"},
	{"id": "shunpo", "prof": {"sword": 6}, "tier": 3, "path": "sword", "kind": "modifier", "flag": "shunpo", "max": 1,
	 "name": "Shunpo", "desc": "Dash: weiter, kürzerer Cooldown, schneidet durch Gegner"},

	# ---------------- B. Energie (Dragon Ball) ----------------
	{"id": "energy_max", "tier": 1, "path": "energy", "kind": "passive", "max": 5,
	 "name": "Ki-Reserve", "desc": "+25 max. Energy", "stats": {"max_energy": 25.0}},
	{"id": "energy_regen", "tier": 2, "path": "energy", "kind": "passive", "max": 5,
	 "name": "Ki-Fluss", "desc": "+40 % Energy-Regeneration", "stats": {"energy_regen_mult": 0.4}},
	{"id": "energy_radius", "tier": 2, "path": "energy", "kind": "passive", "max": 5,
	 "name": "Große Explosion", "desc": "+25 % Explosionsradius", "stats": {"explosion_mult": 0.25}},
	{"id": "energy_knockback", "tier": 3, "path": "energy", "kind": "passive", "max": 5,
	 "name": "Wucht", "desc": "+30 % Rückstoß, +5 % Schaden", "stats": {"knockback_mult": 0.3, "damage_mult": 0.05}},
	{"id": "kamehameha", "tier": 1, "path": "energy", "kind": "active", "skill": "kamehameha", "max": 1,
	 "name": "Kamehameha", "desc": "Taste 2: Antippen = Ki-Blast, Halten = Laserstrahl"},
	{"id": "aura_burst", "prof": {"kamehameha": 4}, "tier": 3, "path": "energy", "kind": "active", "skill": "aura_burst", "max": 1,
	 "name": "Aura-Schub", "desc": "Taste 3: Explosion um dich, wirft Projektile zurück"},

	# ---------------- C. Technik (Naruto) ----------------
	{"id": "tech_cooldown", "tier": 2, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Fingerzeichen", "desc": "-12 % Cooldowns", "stats": {"cooldown_reduction": 0.12}},
	{"id": "tech_speed", "tier": 1, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Ninja-Tempo", "desc": "+10 % Laufgeschwindigkeit", "stats": {"move_speed_mult": 0.10}},
	{"id": "tech_dodge", "tier": 2, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Tausch-Jutsu", "desc": "+8 % Ausweichchance", "stats": {"dodge": 0.08}},
	{"id": "tech_multihit", "tier": 3, "path": "technique", "kind": "passive", "max": 5,
	 "name": "Schattenhiebe", "desc": "+20 % Chance auf Extra-Treffer", "stats": {"multi_hit": 0.20}},
	{"id": "clones", "prof": {"rasengan": 4}, "tier": 3, "path": "technique", "kind": "active", "skill": "clones", "max": 1,
	 "name": "Schattendoppelgänger", "desc": "Taste 5: 2 Klone kämpfen kurz mit"},
	{"id": "rasengan", "prof": {"fist": 2}, "tier": 1, "path": "technique", "kind": "active", "skill": "rasengan", "max": 1,
	 "name": "Rasengan", "desc": "Taste 4: Wirbelkugel, Multi-Hit + Explosion"},

	# ---------------- D. Kraft & Haki (One Piece) ----------------
	{"id": "power_hp", "tier": 1, "path": "power", "kind": "passive", "max": 5,
	 "name": "Eiserner Körper", "desc": "+25 max. HP", "stats": {"max_hp": 25.0}},
	{"id": "power_armor", "tier": 2, "path": "power", "kind": "passive", "max": 5,
	 "name": "Haki-Panzer", "desc": "+8 % Schadensreduktion", "stats": {"armor": 0.08}},
	{"id": "power_lifesteal", "tier": 2, "path": "power", "kind": "passive", "max": 5,
	 "name": "Lebenshunger", "desc": "3 % Lebensraub, +40 Essenz-Magnet", "stats": {"lifesteal": 0.03, "magnet": 40.0}},
	{"id": "power_stun", "tier": 3, "path": "power", "kind": "passive", "max": 5,
	 "name": "Betäubungsschlag", "desc": "+10 % Chance auf Stun", "stats": {"stun_chance": 0.10}},
	{"id": "armament", "prof": {"fist": 3}, "tier": 1, "path": "power", "kind": "modifier", "flag": "armament", "max": 1,
	 "name": "Rüstungshaki", "desc": "3. Kombo-Treffer: doppelter Schaden, bricht Panzer"},
	{"id": "haoshoku", "prof": {"fist": 6}, "tier": 3, "path": "power", "kind": "active", "skill": "haoshoku", "max": 1,
	 "name": "Königshaki", "desc": "Taste 6: Druckwelle betäubt alle Gegner"},

	# ---------------- Evolutionen (U, ab Pfad-Stufe 3) ----------------
	{"id": "evo_bankai", "prof": {"getsuga": 8}, "tier": 4, "path": "sword", "kind": "evolution", "mode": "bankai", "max": 1,
	 "name": "BANKAI", "desc": "U: Jeder Hieb schießt eine Schwertwelle, Dash schneidet ohne Cooldown, +Reichweite"},
	{"id": "evo_ssj", "prof": {"kamehameha": 8}, "tier": 4, "path": "energy", "kind": "evolution", "mode": "super_saiyan", "max": 1,
	 "name": "SUPER-SAIYAJIN", "desc": "U: Skills kosten keine Energie, jeder 3. Treffer feuert einen Ki-Blast, +50 % Schaden"},
	{"id": "evo_sage", "prof": {"rasengan": 8}, "tier": 4, "path": "technique", "kind": "evolution", "mode": "sage", "max": 1,
	 "name": "SAGE-MODUS", "desc": "U: Dauerklon, Naturenergie verlangsamt Gegner in der Nähe, heilt dich, +25 % Krit"},
	{"id": "evo_gear", "prof": {"fist": 10}, "tier": 4, "path": "power", "kind": "evolution", "mode": "gear", "max": 1,
	 "name": "GEAR-MODUS", "desc": "U: 60 HP-Schild (lädt nach), Kombo-Finisher erzeugen Schockwellen, Dreifachsprung"},

	# ---------------- Fusionen (2 Pfade auf Stufe 2) ----------------
	{"id": "fusion_gk", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "getsuga_kamehameha", "max": 1,
	 "requires": {"sword": FUSION_POINTS, "energy": FUSION_POINTS}, "paths": ["sword", "energy"],
	 "name": "Getsuga-Kamehameha", "desc": "Getsuga (1) wird zum riesigen Schnitt-Strahl"},
	{"id": "fusion_hd", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "haki_clones", "max": 1,
	 "requires": {"technique": FUSION_POINTS, "power": FUSION_POINTS}, "paths": ["technique", "power"],
	 "name": "Haki-Doppelgänger", "desc": "Klone: Treffer betäuben, +50 % Schaden auf Betäubte"},
	{"id": "fusion_sr", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "shunpo_rasengan", "max": 1,
	 "requires": {"sword": FUSION_POINTS, "technique": FUSION_POINTS}, "paths": ["sword", "technique"],
	 "name": "Shunpo-Rasengan", "desc": "Dash endet mit einer Explosion"},
	{"id": "fusion_sg", "tier": 5, "path": "fusion", "kind": "fusion", "flag": "super_gear", "max": 1,
	 "requires": {"energy": FUSION_POINTS, "power": FUSION_POINTS}, "paths": ["energy", "power"],
	 "name": "Super-Gear", "desc": "Dauer-Aura: stößt Gegner weg, regeneriert HP"},
]

## Evolution modes (U). Values are added to the stats while active. Each mode
## also has its own gameplay effect (skills.gd: _tick_mode / on_* hooks):
##   bankai       : every swing fires a sword wave, dash has no cooldown and cuts
##   super_saiyan : skills cost no energy, every 3rd hit fires a ki blast
##   sage         : permanent clone, enemies nearby are slowed, HP regeneration
##   gear         : rechargeable shield, combo finishers send shockwaves, +1 air jump
## Two evolutions can be fused (FUSION tab): both effects at once.
const MODES := {
	"overdrive":    {"name": "OVERDRIVE", "duration": 8.0, "color": Color(1, 1, 1),
					 "stats": {"damage_mult": 0.25}},
	"bankai":       {"name": "BANKAI", "duration": 12.0, "color": Color(0.7, 0.05, 0.1),
					 "stats": {"reach_mult": 0.4, "attack_speed": 0.3, "move_speed_mult": 0.2, "damage_mult": 0.2}},
	"super_saiyan": {"name": "SUPER-SAIYAJIN", "duration": 12.0, "color": Color(1.0, 0.85, 0.2),
					 "stats": {"damage_mult": 0.5, "energy_regen_mult": 2.0}},
	"sage":         {"name": "SAGE-MODUS", "duration": 12.0, "color": Color(1.0, 0.5, 0.1),
					 "stats": {"crit_chance": 0.25, "attack_speed": 0.3, "move_speed_mult": 0.3}},
	"gear":         {"name": "GEAR-MODUS", "duration": 12.0, "color": Color(1.0, 0.45, 0.55),
					 "stats": {"damage_mult": 0.6, "knockback_mult": 0.5, "move_speed_mult": 0.15}},
}

## XP needed for the next level. Grows quadratically so the tree (96 ranks)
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
const PROF_DAMAGE_PER_LEVEL := 0.05
## Proficiency XP per action.
const PROF_XP_HIT := 1        # every melee hit that lands
const PROF_XP_SKILL := 3      # every skill use


## Proficiency XP needed to go from level L to L+1.
static func prof_xp_for(level: int) -> int:
	return 12 + 6 * level


static func discipline_name(id: String) -> String:
	if STYLES.has(id):
		return STYLES[id].name
	if SKILLS.has(id):
		return SKILLS[id].name
	return id


# ---------------------------------------------------------------------------
# Free fusions (FUSION tab of the skill tree)
# ---------------------------------------------------------------------------

## Any two learned active skills can be fused into one new skill that fires
## both at once, stronger. Costs skill points; the fused skill costs more
## energy. Fusion slots use keys 7 / 8 (touch: own buttons).
const SKILL_FUSION_PRICE := 6
const SKILL_FUSION_SLOTS := 2
const SKILL_FUSION_DAMAGE := 1.4     # each part hits this much harder
const SKILL_FUSION_COST := 0.85      # energy = (cost A + cost B) * this
const FUSION_BUTTONS := [["skill_7", "7"], ["skill_8", "8"]]
## Two learned evolutions can be fused into one U mode (both effects).
const EVO_FUSION_PRICE := 10


## Energy cost used by a skill when fused (Kamehameha fires its beam).
static func fusion_part_cost(id: String) -> float:
	var s: Dictionary = SKILLS[id]
	if id == "kamehameha":
		return float(s.charge_cost)
	return float(s.cost)


static func fusion_name(a: String, b: String) -> String:
	return "%s × %s" % [SKILLS[a].name.split(" ")[0].split("-")[0], SKILLS[b].name.split(" ")[0].split("-")[0]]


## Mode ids of an evolution value ("bankai" or "bankai+gear").
static func evo_parts(evo: String) -> Array:
	if evo == "":
		return ["overdrive"]
	return Array(evo.split("+"))


static func evo_name(evo: String) -> String:
	var names := []
	for m: String in evo_parts(evo):
		names.append(MODES[m].name)
	return " × ".join(names)


## Short skill names for the small touch buttons.
const SHORT_NAMES := {
	"getsuga": "Getsuga", "kamehameha": "Kame", "aura_burst": "Aura",
	"rasengan": "Rasen", "clones": "Klone", "haoshoku": "Haki",
	"getsuga_kamehameha": "G-Kame",
}


static func short_name(id: String) -> String:
	return SHORT_NAMES.get(id, SKILLS[id].name if SKILLS.has(id) else id)


static func find(id: String) -> Dictionary:
	for u: Dictionary in UPGRADES:
		if u.id == id:
			return u
	return {}
