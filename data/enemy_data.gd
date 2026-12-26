class_name EnemyData
## Enemy stats, which types fight in which stage, and how a wave is put
## together. Balance here, not in the AI code. (Regions, titles and the
## layout of a stage are in data/stage_data.gd.)
##
##   ai        : "melee" (walk up and hit), "ranged" (keep distance, shoot)
##   poise     : damage an enemy can take before it flinches (0 = flinches
##               on every hit). Armored enemies keep attacking through hits.
##   weight    : knockback is divided by this
##   size      : hurtbox size (width, height), feet at the origin
##   xp        : experience dropped on death (used by the level-up system)

const TYPES := {
	"grunt": {
		"name": "Maskenkrieger",
		"ai": "melee",
		"hp": 45, "damage": 8, "speed": 170.0,
		"attack_range": 70.0, "windup": 0.45, "active": 0.12, "recover": 0.55,
		"lunge": 260.0, "knockback": Vector2(260, -160),
		"poise": 0, "weight": 1.0,
		"size": Vector2(40, 84),
		"xp": 3,
	},
	"archer": {
		"name": "Schattenschütze",
		"ai": "ranged",
		"hp": 32, "damage": 7, "speed": 150.0,
		"attack_range": 560.0, "keep_distance": 330.0, "windup": 0.6, "recover": 1.3,
		"projectile_speed": 540.0, "knockback": Vector2(200, -120),
		"poise": 0, "weight": 0.9,
		"size": Vector2(36, 80),
		"xp": 4,
	},
	"brute": {
		"name": "Panzerhüne",
		"ai": "melee",
		"hp": 190, "damage": 17, "speed": 85.0,
		"attack_range": 105.0, "windup": 0.8, "active": 0.16, "recover": 0.9,
		"lunge": 140.0, "knockback": Vector2(520, -300),
		"poise": 45, "weight": 2.4,
		"size": Vector2(70, 110),
		"xp": 12,
	},
	"flyer": {
		"name": "Leerenflatterer",
		"ai": "flyer",
		"hp": 30, "damage": 9, "speed": 210.0,
		"attack_range": 300.0, "windup": 0.5, "active": 0.6, "recover": 0.8,
		"dive_speed": 680.0, "hover": 160.0, "knockback": Vector2(240, -200),
		"poise": 0, "weight": 0.7,
		"size": Vector2(54, 44),
		"xp": 5,
	},
	"shield": {
		"name": "Schildwache",
		"ai": "melee", "block": true,
		"hp": 70, "damage": 11, "speed": 95.0,
		"attack_range": 80.0, "windup": 0.6, "active": 0.14, "recover": 0.7,
		"lunge": 200.0, "knockback": Vector2(380, -200),
		"poise": 25, "weight": 1.8,
		"size": Vector2(52, 92),
		"xp": 7,
	},
	"bomber": {
		"name": "Flutpirat",
		"ai": "bomber",
		"hp": 40, "damage": 13, "speed": 130.0,
		"attack_range": 520.0, "keep_distance": 280.0, "windup": 0.7, "recover": 1.6,
		"blast_radius": 95.0, "knockback": Vector2(320, -320),
		"poise": 0, "weight": 1.1,
		"size": Vector2(46, 80),
		"xp": 6,
	},
	"assassin": {
		"name": "Schattenklinge",
		"ai": "assassin",
		"hp": 28, "damage": 9, "speed": 270.0,
		"attack_range": 400.0, "windup": 0.4, "active": 0.35, "recover": 1.0,
		"knockback": Vector2(220, -140),
		"poise": 0, "weight": 0.8,
		"size": Vector2(34, 78),
		"xp": 6,
	},
	"shaman": {
		"name": "Leerenpriester",
		"ai": "shaman",
		"hp": 42, "damage": 8, "speed": 120.0,
		"attack_range": 600.0, "keep_distance": 380.0, "windup": 0.8, "recover": 1.8,
		"heal": 0.3, "projectile_speed": 300.0, "knockback": Vector2(160, -100),
		"poise": 0, "weight": 1.0,
		"size": Vector2(40, 88),
		"xp": 8,
	},
	"charger": {
		"name": "Kampfbulle",
		"ai": "charger",
		"hp": 150, "damage": 18, "speed": 80.0,
		"attack_range": 600.0, "windup": 0.9, "active": 1.3, "recover": 0.7,
		"charge_speed": 760.0, "knockback": Vector2(620, -360),
		"poise": 60, "weight": 2.8,
		"size": Vector2(86, 96),
		"xp": 11,
	},
	"lancer": {
		"name": "Speerträger",
		"ai": "melee", "backstep": true,
		"hp": 60, "damage": 12, "speed": 140.0,
		"attack_range": 150.0, "windup": 0.55, "active": 0.18, "recover": 0.6,
		"lunge": 420.0, "knockback": Vector2(360, -180),
		"poise": 15, "weight": 1.3,
		"size": Vector2(40, 88),
		"xp": 7,
	},
	"leaper": {
		"name": "Rissspringer",
		"ai": "leaper",
		"hp": 38, "damage": 10, "speed": 230.0,
		"attack_range": 360.0, "windup": 0.4, "active": 1.1, "recover": 0.6,
		"knockback": Vector2(300, -260),
		"poise": 0, "weight": 0.8,
		"size": Vector2(44, 60),
		"xp": 6,
	},
	"golem": {
		"name": "Sandkoloss",
		"ai": "golem",
		"hp": 260, "damage": 20, "speed": 70.0,
		"attack_range": 420.0, "windup": 1.0, "active": 0.3, "recover": 1.3,
		"lunge": 60.0, "knockback": Vector2(420, -380),
		"poise": 80, "weight": 3.5,
		"size": Vector2(92, 122),
		"xp": 15,
	},
	"wisp": {
		"name": "Irrlicht",
		"ai": "wisp", "swarm": 3,
		"hp": 14, "damage": 11, "speed": 190.0,
		"attack_range": 320.0, "windup": 0.6, "active": 0.9, "recover": 0.0,
		"blast_radius": 85.0, "dive_speed": 640.0, "hover": 210.0, "knockback": Vector2(260, -260),
		"poise": 0, "weight": 0.5,
		"size": Vector2(28, 28),
		"xp": 3,
	},
	# ---- One new type per stage from stage 5 on (STAGE_OWN) ----
	"duelist": {
		"name": "Thronwächter",
		"ai": "melee", "block": true, "block_idle": true, "riposte": true,
		"hp": 85, "damage": 13, "speed": 180.0,
		"attack_range": 95.0, "windup": 0.5, "active": 0.14, "recover": 0.6,
		"lunge": 340.0, "knockback": Vector2(380, -200),
		"poise": 20, "weight": 1.4,
		"size": Vector2(42, 92),
		"xp": 9,
	},
	"banner": {
		"name": "Standartenträger",
		"ai": "banner",
		"hp": 70, "damage": 9, "speed": 135.0,
		"attack_range": 520.0, "keep_distance": 380.0, "windup": 0.5, "active": 0.14, "recover": 0.7,
		"aura": 300.0, "knockback": Vector2(0, 0),
		"poise": 10, "weight": 1.3,
		"size": Vector2(40, 92),
		"xp": 10,
	},
	"hooker": {
		"name": "Hakenwerfer",
		"ai": "ranged", "shot": "hook",
		"hp": 55, "damage": 9, "speed": 140.0,
		"attack_range": 520.0, "keep_distance": 300.0, "windup": 0.75, "recover": 1.9,
		"projectile_speed": 620.0, "knockback": Vector2(-560, -240),
		"poise": 0, "weight": 1.2,
		"size": Vector2(46, 84),
		"xp": 8,
	},
	"burrower": {
		"name": "Sandläufer",
		"ai": "burrower",
		"hp": 80, "damage": 15, "speed": 260.0,
		"attack_range": 40.0, "windup": 0.65, "active": 0.3, "recover": 1.5,
		"knockback": Vector2(220, -520),
		"poise": 0, "weight": 1.2,
		"size": Vector2(50, 70),
		"xp": 9,
	},
	"student": {
		"name": "Echo-Schüler",
		"ai": "ranged", "fan": 3, "substitute": true,
		"hp": 50, "damage": 8, "speed": 190.0,
		"attack_range": 480.0, "keep_distance": 260.0, "windup": 0.5, "recover": 1.2,
		"projectile_speed": 600.0, "knockback": Vector2(200, -120),
		"poise": 0, "weight": 0.9,
		"size": Vector2(34, 78),
		"xp": 8,
	},
	"warlock": {
		"name": "Leerenmagier",
		"ai": "warlock",
		"hp": 60, "damage": 10, "speed": 150.0,
		"attack_range": 620.0, "keep_distance": 340.0, "windup": 0.8, "recover": 2.0,
		"projectile_speed": 280.0, "hover": 120.0, "knockback": Vector2(240, -200),
		"poise": 0, "weight": 0.9,
		"size": Vector2(40, 84),
		"xp": 10,
	},
	"spinner": {
		"name": "Klingenpuppe",
		"ai": "spinner",
		"hp": 110, "damage": 11, "speed": 150.0,
		"attack_range": 260.0, "windup": 0.55, "active": 1.7, "recover": 1.5,
		"knockback": Vector2(340, -220),
		"poise": 30, "weight": 1.6,
		"size": Vector2(54, 84),
		"xp": 10,
	},
	"juggernaut": {
		"name": "Ankerträger",
		"ai": "golem", "enrage": true,
		"hp": 300, "damage": 22, "speed": 75.0,
		"attack_range": 420.0, "windup": 0.95, "active": 0.3, "recover": 1.2,
		"lunge": 60.0, "knockback": Vector2(480, -380),
		"poise": 90, "weight": 3.4,
		"size": Vector2(90, 124),
		"xp": 16,
	},
	"turret": {
		"name": "Sonnenspiegel",
		"ai": "turret",
		"hp": 90, "damage": 14, "speed": 0.0,
		"attack_range": 900.0, "windup": 1.2, "active": 0.25, "recover": 1.6,
		"knockback": Vector2(260, -200),
		"poise": 0, "weight": 30.0,
		"size": Vector2(50, 96),
		"xp": 9,
	},
	"ghost": {
		"name": "Erinnerung",
		"ai": "ghost",
		"hp": 48, "damage": 9, "speed": 120.0,
		"attack_range": 40.0, "windup": 0.3, "active": 0.3, "recover": 1.6,
		"hover": 40.0, "knockback": Vector2(160, -120),
		"poise": 0, "weight": 0.8,
		"size": Vector2(40, 84),
		"xp": 8,
	},
	"brood": {
		"name": "Leerenbrut",
		"ai": "melee", "split": "broodling",
		"hp": 70, "damage": 11, "speed": 150.0,
		"attack_range": 75.0, "windup": 0.5, "active": 0.12, "recover": 0.6,
		"lunge": 240.0, "knockback": Vector2(280, -180),
		"poise": 10, "weight": 1.3,
		"size": Vector2(56, 62),
		"xp": 6,
	},
	"broodling": {
		"name": "Brutling",
		"ai": "melee",
		"hp": 16, "damage": 6, "speed": 250.0,
		"attack_range": 55.0, "windup": 0.3, "active": 0.1, "recover": 0.5,
		"lunge": 300.0, "knockback": Vector2(180, -140),
		"poise": 0, "weight": 0.6,
		"size": Vector2(30, 32),
		"xp": 2,
	},
	"glitch": {
		"name": "Zerrling",
		"ai": "glitch",
		"hp": 46, "damage": 11, "speed": 200.0,
		"attack_range": 90.0, "windup": 0.32, "active": 0.14, "recover": 0.7,
		"lunge": 200.0, "knockback": Vector2(260, -160),
		"poise": 0, "weight": 0.9,
		"size": Vector2(38, 82),
		"xp": 8,
	},
	"grabber": {
		"name": "Flutschlinger",
		"ai": "grabber",
		"hp": 120, "damage": 14, "speed": 35.0,
		"attack_range": 340.0, "windup": 0.7, "active": 1.8, "recover": 1.7,
		"knockback": Vector2(360, -300),
		"poise": 40, "weight": 4.0,
		"size": Vector2(80, 60),
		"xp": 10,
	},
	"glassbull": {
		"name": "Glasbulle",
		"ai": "charger", "trail": true, "shatter": 8,
		"hp": 140, "damage": 19, "speed": 85.0,
		"attack_range": 600.0, "windup": 0.85, "active": 1.3, "recover": 0.7,
		"charge_speed": 800.0, "knockback": Vector2(620, -360),
		"poise": 50, "weight": 2.6,
		"size": Vector2(86, 96),
		"xp": 13,
	},
	"thief": {
		"name": "Erinnerungsdieb",
		"ai": "thief",
		"hp": 44, "damage": 7, "speed": 280.0,
		"attack_range": 70.0, "windup": 0.3, "active": 0.12, "recover": 0.4,
		"lunge": 320.0, "drain": 0.35, "knockback": Vector2(200, -140),
		"poise": 0, "weight": 0.8,
		"size": Vector2(36, 74),
		"xp": 9,
	},
	"knight": {
		"name": "Leerenritter",
		"ai": "knight", "block": true, "block_idle": true,
		"hp": 380, "damage": 24, "speed": 110.0,
		"attack_range": 170.0, "windup": 0.7, "active": 0.2, "recover": 0.9,
		"lunge": 260.0, "projectile_speed": 640.0, "knockback": Vector2(520, -320),
		"poise": 120, "weight": 3.0,
		"size": Vector2(70, 128),
		"xp": 22,
	},
	# Boss helpers: never part of a wave.
	"sunorb": {
		"name": "Sonnenkugel",
		"ai": "orb",
		"hp": 55, "damage": 6, "speed": 0.0,
		"attack_range": 0.0, "windup": 0.5, "recover": 0.5,
		"knockback": Vector2(200, -160),
		"poise": 0, "weight": 30.0,
		"size": Vector2(46, 46),
		"xp": 2,
	},
	"shard": {
		"name": "Maskensplitter",
		"ai": "flyer",
		"hp": 26, "damage": 8, "speed": 240.0,
		"attack_range": 320.0, "windup": 0.45, "active": 0.6, "recover": 0.7,
		"dive_speed": 720.0, "hover": 170.0, "knockback": Vector2(240, -200),
		"poise": 0, "weight": 0.7,
		"size": Vector2(40, 40),
		"xp": 3,
	},
	# Straw puppet of the prologue (straw_puppet.gd): never breaks.
	"puppet": {
		"name": "Strohpuppe",
		"ai": "puppet",
		"hp": 1000, "damage": 4, "speed": 0.0,
		"attack_range": 0.0, "windup": 0.5, "recover": 0.5, "knockback": Vector2.ZERO,
		"poise": 0, "weight": 1.0,
		"size": Vector2(44, 96),
		"xp": 0,
	},
	# A boss's double ("split"): looks like it, dies fast (boss_core.gd).
	"decoy": {
		"name": "Trugbild",
		"ai": "boss",
		"hp": 1100, "damage": 14, "speed": 210.0,
		"attack_range": 120.0, "windup": 0.55, "recover": 0.7,
		"projectile_speed": 600.0, "knockback": Vector2(480, -260),
		"poise": 140, "weight": 3.0,
		"size": Vector2(70, 150),
		"xp": 0,
	},
	"boss": {
		"name": "Herold der Leere",
		"ai": "boss",
		"hp": 1100, "damage": 14, "speed": 210.0,
		"attack_range": 120.0, "windup": 0.55, "recover": 0.7,
		"projectile_speed": 600.0, "knockback": Vector2(480, -260),
		"poise": 140, "weight": 3.0,
		"size": Vector2(70, 150),
		"xp": 60,
	},
}

## Damage types: [cut mult, blunt mult, bleeds, energy mult].
## Cut (sword) hits make enemies that bleed lose HP over time; blunt (fist)
## hits break poise and send them flying further; energy (Sonnenlanze)
## burns through armor but fizzles on spirit / ki users. Weak / resistant
## shows as a popup.
const DAMAGE_TYPES := {
	"grunt":    [1.0, 1.0, true, 1.0],
	"archer":   [1.25, 0.9, true, 1.0],    # light cloth: blades go through
	"brute":    [0.75, 1.3, true, 1.0],    # thick hide, but fists rattle it
	"flyer":    [1.3, 0.75, true, 1.0],    # thin wings; fists just push it away
	"shield":   [0.6, 1.4, false, 1.25],  # plate armor: crush or burn it, don't cut it
	"bomber":   [1.15, 0.9, true, 1.0],
	"assassin": [1.25, 0.85, true, 1.0],   # evasive, unarmored
	"shaman":   [1.2, 1.0, true, 0.8],    # wards against ki
	"charger":  [0.85, 1.2, true, 1.0],
	"lancer":   [0.9, 1.15, true, 1.15],  # chain mail
	"leaper":   [1.3, 0.9, true, 1.0],
	"golem":    [0.5, 1.6, false, 1.3],   # stone: crushing blows and ki work
	"wisp":     [1.1, 0.6, false, 0.6],   # light: fists go through, ki feeds it
	"duelist":  [0.7, 1.3, true, 1.1],    # parries blades
	"banner":   [1.2, 1.0, true, 1.0],
	"hooker":   [1.15, 1.0, true, 1.0],
	"burrower": [1.0, 1.25, true, 0.9],   # shell cracks under blows
	"student":  [1.25, 0.9, true, 1.0],
	"warlock":  [1.2, 1.0, true, 0.7],    # wards against ki
	"spinner":  [0.6, 1.4, false, 1.1],   # wood and steel
	"juggernaut": [0.8, 1.2, true, 1.0],
	"turret":   [0.7, 1.5, false, 0.6],   # a mirror: ki bounces, fists shatter
	"ghost":    [0.8, 0.6, false, 1.5],   # only ki really touches a memory
	"brood":    [1.2, 0.9, false, 1.1],
	"broodling": [1.2, 1.0, false, 1.1],
	"glitch":   [1.2, 0.9, false, 1.0],
	"grabber":  [1.3, 0.7, false, 1.1],   # soft: cut it, don't punch it
	"glassbull": [0.7, 1.6, false, 0.9],  # glass
	"thief":    [1.2, 1.0, false, 1.0],
	"knight":   [0.6, 1.3, false, 1.2],   # void plate
	"sunorb":   [1.0, 1.0, false, 0.5],   # pure ki
	"puppet":   [1.0, 1.0, false, 1.0],
	"shard":    [0.8, 1.4, false, 1.0],   # brittle bone
}
## Bosses bring their own profile and elements (BossData).

## Element damage (Mahlstrom elements): multiplier per enemy type for "fire", "lightning", "water" (missing = 1.0).
## Fire burns cloth and wood, lightning loves metal and wings, water
## soaks stone and puts out fire spirits.
const ELEMENT_TYPES := {
	"archer":   {"fire": 1.25},
	"brute":    {"fire": 1.15, "water": 0.85},
	"flyer":    {"lightning": 1.35, "water": 1.1},
	"shield":   {"lightning": 1.4, "fire": 0.8},
	"bomber":   {"fire": 0.7, "water": 1.3},     # gunpowder: water ruins it
	"shaman":   {"lightning": 1.15, "fire": 1.1},
	"lancer":   {"lightning": 1.3},
	"golem":    {"water": 1.4, "lightning": 0.6, "fire": 0.7},
	"wisp":     {"water": 1.4, "fire": 0.5, "lightning": 0.8},
	"duelist":  {"lightning": 1.3},
	"banner":   {"fire": 1.3},
	"hooker":   {"water": 0.8, "lightning": 1.2},
	"burrower": {"water": 1.4, "fire": 0.8},
	"student":  {"fire": 1.2},
	"warlock":  {"lightning": 1.2},
	"spinner":  {"fire": 1.4, "lightning": 1.2},
	"juggernaut": {"lightning": 1.3, "water": 0.8},
	"turret":   {"lightning": 0.7, "water": 1.2},
	"ghost":    {"fire": 1.2, "water": 0.8},
	"glitch":   {"lightning": 1.3},
	"grabber":  {"lightning": 1.4, "water": 0.5, "fire": 1.2},
	"glassbull": {"fire": 0.5, "water": 1.4},
	"knight":   {"lightning": 1.3, "fire": 0.8},
	"sunorb":   {"water": 1.5, "fire": 0.4},
}

## Every stage after the first multiplies enemy HP and damage by this.
const STAGE_SCALING := 0.35
## From HP_SURGE_FROM on enemies get extra HP on top, more every stage: by
## then the masteries (clones, the big beam forms, evolutions) multiply
## the player's damage, and with STAGE_SCALING alone bosses fell in seconds.
## Damage and XP don't follow this. Tuned with tests/run_playtest.sh.
const HP_SURGE_FROM := 5
const HP_SURGE := 0.02            # x (stages past HP_SURGE_FROM) squared ...
const HP_SURGE_LATE_FROM := 25     # ... up to here, then a straight line
const HP_SURGE_LATE := 0.6


## Extra HP factor of all enemies in this stage: 1 up to stage 5, then
## 1.5 (10), 3 (15), 5.5 (20), 9 (25), 12 (30), ...
static func hp_surge(stage: int) -> float:
	var n := clampi(stage, HP_SURGE_FROM, HP_SURGE_LATE_FROM) - HP_SURGE_FROM
	return 1.0 + HP_SURGE * n * n + HP_SURGE_LATE * maxi(stage - HP_SURGE_LATE_FROM, 0)


## Seconds a boss can't be stunned / made to flinch again after the last time.
const BOSS_STUN_REST := 3.0
const BOSS_FLINCH_REST := 4.0

## Enemy level, on the player's level scale: about the level a player has in
## the middle of that stage in one clean run (measured from the XP curve:
## stage 5 = 18-23, 10 = 38-44, 20 = 78-82, 30 = 108-111, 40 = 133-136).
const LEVEL_PER_STAGE := 4.0
const LEVEL_PER_STAGE_LATE := 2.5   # after stage 25 levels come slower
const LEVEL_ELITE := 3
const LEVEL_BOSS := 10


static func enemy_level(stage: int, elite := false, boss := false) -> int:
	var l := LEVEL_PER_STAGE * mini(stage, 25) + LEVEL_PER_STAGE_LATE * maxi(stage - 25, 0)
	return int(l) + (LEVEL_ELITE if elite else 0) + (LEVEL_BOSS if boss else 0)


## The first four stages bring in the basic types, a few per stage.
const UNLOCKS := {
	1: ["grunt", "archer", "brute", "flyer", "shield"],
	2: ["bomber", "lancer"],
	3: ["assassin", "golem", "leaper"],
	4: ["shaman", "charger", "wisp"],
}
## From stage 5 on every story stage has a type of its own that shows up
## there for the first time. It belongs to its act (the later stages of the
## act keep meeting it) and to its region (it comes back whenever the story
## returns there).
##   Akt I    the emperor's guard
##   Akt II   the Order's echoes: formations, tricks of the trade
##   Akt III  what the masters' tests and Lihin's memories bring up
##   Akt IV   creatures of the void itself
const STAGE_OWN := {
	5: "duelist",
	6: "banner", 7: "hooker", 8: "burrower", 9: "student", 10: "warlock",
	11: "spinner", 12: "juggernaut", 13: "turret", 14: "ghost", 15: "brood",
	16: "glitch", 17: "grabber", 18: "glassbull", 19: "thief", 20: "knight",
}
const LAST_STORY_STAGE := 20


## The type that is new in this stage ("" for stages 1-4 and the endless
## epilogue, which has no new ones).
static func own_type(stage: int) -> String:
	return STAGE_OWN.get(stage, "")


## Own types of earlier stages that this stage meets again: the ones of
## its region, and the ones of its act so far.
static func returning_types(stage: int) -> Array:
	var out := []
	for s: int in STAGE_OWN:
		if s >= stage and stage <= LAST_STORY_STAGE:
			continue
		var same_region := StageData.region(s) == StageData.region(stage)
		var same_act := StageData.cycle(s) == StageData.cycle(stage) and stage <= LAST_STORY_STAGE
		if same_region or same_act:
			out.append(STAGE_OWN[s])
	if stage > LAST_STORY_STAGE:
		# The endless watch also borrows two types from elsewhere, others
		# every round.
		var rest := []
		for s: int in STAGE_OWN:
			if not out.has(STAGE_OWN[s]):
				rest.append(STAGE_OWN[s])
		for i in 2:
			out.append(rest[(stage * 7 + i * 5) % rest.size()])
	return out


## Who can show up in a stage. Stages 1-4: everything unlocked so far.
## Later: the region's own cast, the stage's new type and the returning
## ones, so every stage has its own mix instead of "a bit of everything".
static func enemy_pool(stage: int) -> Array:
	var pool := []
	if stage <= 4:
		for s: int in UNLOCKS:
			if stage >= s:
				pool += UNLOCKS[s]
		return pool
	pool = ["grunt"]
	for key: String in StageData.theme(stage).favored + StoryData.act_favored(stage):
		if not pool.has(key):
			pool.append(key)
	for key: String in returning_types(stage):
		if not pool.has(key):
			pool.append(key)
	var own := own_type(stage)
	if own != "":
		pool.append(own)
	return pool


## Elites: bigger, stronger, golden aura, one affix. Chance grows per stage.
const ELITE_AFFIXES := {
	"schnell": "Schnell",
	"gepanzert": "Gepanzert",
	"explosiv": "Explosiv",
	"vampir": "Vampir",
}


static func elite_chance(stage: int) -> float:
	return 0.0 if stage <= 1 else minf(0.05 + 0.025 * stage, 0.3)


## Random elites of act IV are the void's own: they explode or feed.
static func elite_affixes(stage: int) -> Array:
	if StoryData.is_warped(stage):
		return ["explosiv", "vampir"]
	return ELITE_AFFIXES.keys()


## Tint of the normal enemies: the region's color, but pale for the echoes
## of act II and dark violet for the void's creatures of act IV.
static func enemy_tint(stage: int) -> Color:
	var c: Color = StageData.theme(stage).get("enemy_tint", Color(0, 0, 0, 0))
	match StoryData.act(stage):
		2:
			return c.lerp(Color(0.85, 0.9, 1.0), 0.6)
		4:
			return c.lerp(Color(0.3, 0.05, 0.5), 0.75)
	return c


## Same type at most MAX_SAME_TYPE times per wave (grunts unlimited), at
## most MAX_HEAVY tanks (brute / charger), none in the first wave. Without
## this, waves like "5 bombers" or "3 shields + 2 chargers" came up.
const MAX_SAME_TYPE := 2
const MAX_HEAVY := 2
const HEAVY := ["brute", "charger", "golem", "juggernaut", "glassbull", "knight"]
## Types with their own limit per wave (support and stationary ones).
const WAVE_CAPS := {"banner": 1, "turret": 2, "grabber": 2, "warlock": 2, "knight": 1, "shaman": 2}


static func _fits_wave(enemies: Array, key: String, wave_index: int, favored: Array = []) -> bool:
	key = key.trim_suffix("!")
	if key == "grunt":
		return true
	# The region's own cast may come in threes, so a wave looks like its
	# region; everything else stays at two.
	var cap: int = WAVE_CAPS.get(key, 3 if key in favored and not key in HEAVY else MAX_SAME_TYPE)
	var heavy := key in HEAVY
	if heavy and wave_index == 0:
		return false
	var same := 0
	var heavies := 0
	for raw: String in enemies:
		var e := raw.trim_suffix("!")
		if e == key:
			same += 1
		if e in HEAVY:
			heavies += 1
	return same < cap and not (heavy and heavies >= MAX_HEAVY)


const MAX_WAVE := 16


## Waves follow the story: every wave is led by the enemies its wave line
## talks about (StoryData.wave_cast), the rest comes from the pool with the
## region's and the act's favorites showing up more often. The daily stage
## sets the size of the waves apart from the stage they are cast for.
static func waves(stage: int, wave_count: int, rng: RandomNumberGenerator, size_stage := 0, size_mult := 1.0) -> Array:
	var out := []
	var pool := enemy_pool(stage)
	var own := own_type(stage)
	var favored: Array = StageData.theme(stage).favored + StoryData.act_favored(stage)
	# What the picker reaches for more often: the region's cast, the
	# stage's new type (twice) and the types that return here.
	var likes: Array = favored.duplicate()
	likes.append_array(returning_types(stage))
	if own != "":
		likes.append_array([own, own])
	likes = likes.filter(func(k: String) -> bool: return pool.has(k))
	if likes.is_empty():
		likes = pool
	for i in wave_count:
		var n := mini(int((3 + i + (size_stage if size_stage > 0 else stage) / 2) * size_mult), MAX_WAVE)
		var enemies := []
		var cast: Array = StoryData.wave_cast(stage, i, wave_count)
		# The cast once as written (elites included), then again without
		# elites until it makes up about half of the wave.
		for key: String in cast:
			if enemies.size() < n and _fits_wave(enemies, key, i, favored):
				enemies.append(key)
		# The stage's new type: from the second wave on, more toward the end.
		if own != "" and i >= 1:
			for k in (2 if i >= wave_count / 2 else 1):
				if enemies.size() < n and _fits_wave(enemies, own, i, favored):
					enemies.append(own)
		var guard := 0
		while enemies.size() < n / 2 and guard < 12:
			var key := String(cast[guard % cast.size()]).trim_suffix("!")
			if _fits_wave(enemies, key, i, favored):
				enemies.append(key)
			guard += 1
		while enemies.size() < n:
			var key := "grunt"
			# A few tries to find a type that doesn't break the wave caps.
			for attempt in 10:
				var pick: String = pool[rng.randi() % pool.size()]
				if rng.randf() < 0.45:
					pick = likes[rng.randi() % likes.size()]
				if _fits_wave(enemies, pick, i, favored):
					key = pick
					break
			enemies.append(key)
		var side: String = "right" if i == 0 else ["both", "both", "left", "right"][rng.randi() % 4]
		out.append({"at": 0.0, "side": side, "enemies": enemies})
	return out
