class_name EnemyData
## Enemy stats and stage layout. Balance here, not in the AI code.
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

## Cut (sword) vs blunt (fist) damage: [cut mult, blunt mult, bleeds].
## Cut hits make enemies that bleed lose HP over time; blunt hits break
## poise and send them flying further. Weak / resistant shows as a popup.
const DAMAGE_TYPES := {
	"grunt":    [1.0, 1.0, true],
	"archer":   [1.25, 0.9, true],    # light cloth: blades go through
	"brute":    [0.75, 1.3, true],    # thick hide, but fists rattle it
	"flyer":    [1.3, 0.75, true],    # thin wings; fists just push it away
	"shield":   [0.6, 1.4, false],    # plate armor: crush it, don't cut it
	"bomber":   [1.15, 0.9, true],
	"assassin": [1.25, 0.85, true],   # evasive, unarmored
	"shaman":   [1.2, 1.0, true],
	"charger":  [0.85, 1.2, true],
	"lancer":   [0.9, 1.15, true],    # chain mail
	"leaper":   [1.3, 0.9, true],
	"golem":    [0.5, 1.6, false],    # stone: only crushing blows work
	"wisp":     [1.1, 0.6, false],    # a fist goes through the light
	"boss":     [1.0, 1.0, true],
}
## Bosses by kind (look): Vael's hierro skin, Korrag's bulk, ...
const BOSS_DAMAGE_TYPES := {
	"arrancar": [0.85, 1.2, true],
	"admiral":  [1.2, 0.8, true],
	"saiyan":   [1.0, 1.0, true],
	"ninja":    [1.2, 0.85, true],
	"nihil":    [0.9, 0.9, false],
}

## Every stage after the first multiplies enemy HP and damage by this.
const STAGE_SCALING := 0.35

## Linear stage: when the player reaches `at` (px), an arena locks around that
## point and the wave spawns. side: "right", "left" or "both" (alternating).
const STAGE := {
	"length": 5600.0,
	"waves": [
		{"at": 900.0, "side": "right", "enemies": ["grunt", "grunt", "grunt"]},
		{"at": 1900.0, "side": "both", "enemies": ["grunt", "archer", "grunt", "archer"]},
		{"at": 2900.0, "side": "both", "enemies": ["brute", "grunt", "flyer", "archer"]},
		{"at": 3900.0, "side": "both", "enemies": ["archer", "shield", "brute", "grunt", "flyer", "grunt"]},
	],
	"boss_at": 4900.0,
}


## Story regions (docs/STORY.md), one per stage, cycling every 5 stages.
## Look, boss and boss move set per region. The story text of each chapter
## (intro, wave lines, boss name / title / quote) is in data/story_data.gd.
## Boss attacks (boss.gd): listing an attack twice makes it more likely.
## attacks2 join the move set in phase 2 (listing one already known doubles it).
## Palette index matches parallax_background.gd PALETTES.
const THEMES := [
	{"name": "Ascheheim", "boss": "Vael", "skyline": "roofs", "kind": "arrancar",
	 "title": "Die Klinge der Leere", "enemy_tint": Color(0.5, 0.2, 0.3), "favored": ["grunt", "archer", "shaman"],
	 "attacks": ["dash", "volley", "slam", "cero"],
	 "attacks2": ["triple_dash", "beam"],
	 "ground": Color(0.16, 0.12, 0.14), "edge": Color(0.45, 0.32, 0.3), "boss_tint": Color(1, 1, 1),},
	{"name": "Nebelhafen", "boss": "Korrag", "skyline": "masts", "kind": "admiral",
	 "title": "Admiral der Flut", "enemy_tint": Color(0.3, 0.45, 0.7), "favored": ["brute", "bomber", "shield", "lancer"],
	 "attacks": ["anchor", "cannon", "slam", "summon", "tide"],
	 "attacks2": ["fan", "tide"],
	 "ground": Color(0.1, 0.13, 0.17), "edge": Color(0.35, 0.45, 0.5), "boss_tint": Color(0.6, 0.85, 1.0),},
	{"name": "Sonnenfeste", "boss": "Sarukh", "skyline": "towers", "kind": "saiyan",
	 "title": "Der Sonnenbrecher", "enemy_tint": Color(0.7, 0.5, 0.25), "favored": ["charger", "golem", "flyer", "shield"],
	 "attacks": ["barrage", "rush", "big_bang", "skyfall"],
	 "attacks2": ["beam", "triple_dash"],
	 "ground": Color(0.3, 0.2, 0.12), "edge": Color(0.75, 0.55, 0.3), "boss_tint": Color(1.0, 0.8, 0.45),},
	{"name": "Waldtempel", "boss": "Ren", "skyline": "pines", "kind": "ninja",
	 "title": "Herr der roten Schatten", "enemy_tint": Color(0.25, 0.45, 0.3), "favored": ["assassin", "leaper", "wisp", "archer"],
	 "attacks": ["blink", "shadow_clones", "fireball", "shuriken", "fan"],
	 "attacks2": ["pillars", "triple_dash"],
	 "ground": Color(0.1, 0.14, 0.1), "edge": Color(0.35, 0.5, 0.3), "boss_tint": Color(0.6, 1.0, 0.6),},
	{"name": "Himmelsriss", "boss": "Nihil", "skyline": "ruins", "kind": "nihil",
	 "title": "Der Leere Kaiser", "enemy_tint": Color(0.45, 0.3, 0.75), "favored": ["leaper", "wisp", "shaman", "golem", "assassin"],
	 "attacks": ["blink", "pillars", "beam", "big_bang", "summon", "volley"],
	 "attacks2": ["skyfall", "tide", "fan", "triple_dash", "pillars"],
	 "ground": Color(0.1, 0.08, 0.16), "edge": Color(0.55, 0.4, 0.85), "boss_tint": Color(0.8, 0.6, 1.0),},
]

## Story cycle (1 = stages 1-5, 2 = 6-10, ...). One cycle is one act of
## the story (StoryData).
static func cycle(stage: int) -> int:
	return (maxi(stage, 1) - 1) / THEMES.size() + 1


static func region(stage: int) -> int:
	return (maxi(stage, 1) - 1) % THEMES.size()


## Short form for the HUD and the stage picker: "Akt II · Ascheheim",
## in the endless epilogue "3. Wacht · Ascheheim".
static func stage_title(stage: int) -> String:
	return "%s · %s" % [StoryData.act_short(stage), theme(stage).name]


## Headline of the chapter card: "Akt II · Die Echos · Ascheheim".
static func chapter_title(stage: int) -> String:
	return "%s · %s" % [StoryData.act_title(stage), theme(stage).name]


## The story texts live in StoryData; these stay as the one place the game
## asks, so the callers don't care where the text comes from.
static func boss_name(stage: int) -> String:
	return StoryData.boss_name(stage)


static func boss_title(stage: int) -> String:
	return StoryData.boss_title(stage)


static func boss_line(stage: int) -> String:
	return StoryData.boss_line(stage)


static func boss_phase_line(stage: int, phase: int) -> String:
	return StoryData.boss_phase_line(stage, phase)


## Lines of the chapter card.
static func story_intro(stage: int) -> Array:
	return StoryData.intro(stage)


static func wave_line(stage: int, wave_index: int, total := 0) -> String:
	return StoryData.wave_line(stage, wave_index, total)


## Line under "STAGE N GESCHAFFT".
static func victory_line(stage: int) -> String:
	return StoryData.victory_line(stage)


## Stage 1 platforms (hand-made). Later stages are generated.
const STAGE1_PLATFORMS := [
	Rect2(700, -170, 220, 24),
	Rect2(1050, -300, 200, 24),
	Rect2(2400, -180, 260, 24),
	Rect2(3300, -200, 200, 24),
	Rect2(3600, -340, 200, 24),
]


## Enemy types that can appear from a stage on (new ones every stage).
const UNLOCKS := {
	1: ["grunt", "archer", "brute", "flyer", "shield"],
	2: ["bomber", "lancer"],
	3: ["assassin", "golem", "leaper"],
	4: ["shaman", "charger", "wisp"],
}


static func enemy_pool(stage: int) -> Array:
	var pool := []
	for s: int in UNLOCKS:
		if stage >= s:
			pool += UNLOCKS[s]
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
	var c: Color = theme(stage).get("enemy_tint", Color(0, 0, 0, 0))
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
const HEAVY := ["brute", "charger", "golem"]


static func _fits_wave(enemies: Array, key: String, wave_index: int) -> bool:
	key = key.trim_suffix("!")
	if key == "grunt":
		return true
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
	return same < MAX_SAME_TYPE and not (heavy and heavies >= MAX_HEAVY)


static func theme(stage: int) -> Dictionary:
	return THEMES[(stage - 1) % THEMES.size()]


## Layout of a stage: length, waves, boss_at, platforms. Stage 1 is the
## hand-made STAGE; every later stage is generated from its number (same
## stage = same layout), longer, with more waves and more / tougher enemies.
static func layout(stage: int) -> Dictionary:
	return _widen(_base_layout(stage))


## Maps are MAP_SCALE times wider than the layouts below (room for up to 8
## co-op players and the zoomed-out camera). Platform sizes stay the same.
const MAP_SCALE := 1.4


static func _widen(l: Dictionary) -> Dictionary:
	l.length *= MAP_SCALE
	l.boss_at *= MAP_SCALE
	for w: Dictionary in l.waves:
		w.at *= MAP_SCALE
	var plats := []
	for r: Rect2 in l.platforms:
		plats.append(Rect2(r.position.x * MAP_SCALE, r.position.y, r.size.x, r.size.y))
	l.platforms = plats
	var shards := []
	for v: Vector2 in l.get("shards", []):
		shards.append(Vector2(v.x * MAP_SCALE, v.y))
	l.shards = shards
	return l


## Sky towers: zigzag stairs of platforms that climb far above the ground
## (up to ~1000 px). On top waits a Leerenkristall (essence + healing).
## Tier step stays below the single-jump height (~150 px).
const TOWER_STEP := 128.0
const TOWER_TOP_LIMIT := -1000.0


static func _tower(x: float, tiers: int, rng: RandomNumberGenerator, platforms: Array, shards: Array, w_min := 170.0, w_max := 220.0) -> float:
	var y := -rng.randf_range(130.0, 150.0)
	var side := 1.0
	var px := x
	var right := x
	for i in tiers:
		var w := rng.randf_range(w_min, w_max)
		platforms.append(Rect2(px, y, w, 24))
		right = maxf(right, px + w)
		if i == tiers - 1 or y - TOWER_STEP < TOWER_TOP_LIMIT:
			shards.append(Vector2(px + w * 0.5, y - 40.0))
			break
		px += side * rng.randf_range(150.0, 190.0)
		side = -side
		y -= TOWER_STEP + rng.randf_range(-8.0, 6.0)
	return right


## Waves follow the story: every wave is led by the enemies its wave line
## talks about (StoryData.wave_cast), the rest comes from the pool with the
## region's and the act's favorites showing up more often.
static func _waves(stage: int, wave_count: int, boss_at: float, rng: RandomNumberGenerator) -> Array:
	var waves := []
	var span := (boss_at - 1000.0) - 900.0
	var pool := enemy_pool(stage)
	var favored: Array = theme(stage).favored + StoryData.act_favored(stage)
	for i in wave_count:
		var at := 900.0 + span * i / maxf(wave_count - 1, 1)
		var n := mini(3 + i + stage / 2, 16)
		var enemies := []
		var cast: Array = StoryData.wave_cast(stage, i, wave_count)
		# The cast once as written (elites included), then again without
		# elites until it makes up about half of the wave.
		for key: String in cast:
			if enemies.size() < n and _fits_wave(enemies, key, i):
				enemies.append(key)
		var guard := 0
		while enemies.size() < n / 2 and guard < 12:
			var key := String(cast[guard % cast.size()]).trim_suffix("!")
			if _fits_wave(enemies, key, i):
				enemies.append(key)
			guard += 1
		while enemies.size() < n:
			var key := "grunt"
			# A few tries to find a type that doesn't break the wave caps.
			for attempt in 4:
				var pick: String = pool[rng.randi() % pool.size()]
				if rng.randf() < 0.4:
					pick = favored[rng.randi() % favored.size()]
				if _fits_wave(enemies, pick, i):
					key = pick
					break
			enemies.append(key)
		var side: String = "right" if i == 0 else ["both", "both", "left", "right"][rng.randi() % 4]
		waves.append({"at": at, "side": side, "enemies": enemies})
	return waves


## How each region is built (index = region). Until now only the art
## differed; the platforms were the same everywhere.
##   w / y    : platform width and height above the ground
##   gap      : distance to the next group
##   up       : chance for a further, higher step (and one more after it)
##   up_w     : width of those steps
##   stairs   : every group is a staircase of this many steps
##   tiers    : extra sky tower tiers; tower_w: their width; tower_gap
const REGION_LAYOUTS := [
	# Ascheheim: rooftops in two heights, close together.
	{"w": [200.0, 300.0], "y": [150.0, 200.0], "gap": [380.0, 700.0], "up": 0.55, "up_w": [160.0, 220.0],
	 "stairs": 1, "tiers": 0, "tower_w": [170.0, 220.0], "tower_gap": [1200.0, 1900.0]},
	# Nebelhafen: long ship decks, a small crow's nest above, masts as towers.
	{"w": [320.0, 460.0], "y": [140.0, 170.0], "gap": [520.0, 900.0], "up": 0.4, "up_w": [110.0, 150.0],
	 "stairs": 1, "tiers": 1, "tower_w": [130.0, 170.0], "tower_gap": [1000.0, 1500.0]},
	# Sonnenfeste: battlement stairs, few but very high towers.
	{"w": [170.0, 220.0], "y": [140.0, 150.0], "gap": [700.0, 1100.0], "up": 0.0, "up_w": [170.0, 220.0],
	 "stairs": 3, "tiers": 2, "tower_w": [180.0, 230.0], "tower_gap": [1500.0, 2200.0]},
	# Waldtempel: many small branches.
	{"w": [120.0, 170.0], "y": [140.0, 150.0], "gap": [280.0, 520.0], "up": 0.65, "up_w": [120.0, 160.0],
	 "stairs": 1, "tiers": 0, "tower_w": [150.0, 190.0], "tower_gap": [1200.0, 1800.0]},
	# Himmelsriss: chains of floating islands, many towers.
	{"w": [160.0, 240.0], "y": [140.0, 150.0], "gap": [420.0, 760.0], "up": 0.0, "up_w": [160.0, 240.0],
	 "stairs": 4, "tiers": 1, "tower_w": [170.0, 220.0], "tower_gap": [1000.0, 1500.0]},
]

## A step up must stay below the single-jump height (~150 px).
const STEP_UP := [112.0, 128.0]


static func _platforms(stage: int, boss_at: float, rng: RandomNumberGenerator, platforms: Array, shards: Array) -> void:
	var p: Dictionary = REGION_LAYOUTS[region(stage)]
	var warped := StoryData.is_warped(stage)
	# Act IV: the void's copy has more debris in the air and reaches higher.
	var gap_k := 0.75 if warped else 1.0
	var up: float = float(p.up) + (0.25 if warped else 0.0)
	# Act III: the masters keep their testing ground clear.
	var clear := 900.0 if StoryData.act(stage) == 3 else 500.0
	# Sky towers first; the other platforms leave room around them.
	var towers := []
	var tx := 1300.0 + rng.randf_range(0.0, 400.0)
	var tiers := 6 + mini(stage / 3, 2) + int(p.tiers) + (1 if warped else 0)
	while tx < boss_at - 1300.0:
		var right := _tower(tx, tiers, rng, platforms, shards, p.tower_w[0], p.tower_w[1])
		towers.append(Vector2(tx - 250.0, right + 250.0))
		tx = right + rng.randf_range(p.tower_gap[0], p.tower_gap[1])
	var x := 600.0
	while x < boss_at - clear:
		var blocked := false
		for t: Vector2 in towers:
			if x + 300.0 > t.x and x < t.y:
				blocked = true
				x = t.y
		if blocked:
			continue
		var w := rng.randf_range(p.w[0], p.w[1])
		var y := -rng.randf_range(p.y[0], p.y[1])
		platforms.append(Rect2(x, y, w, 24))
		var end_x := x + w
		var steps := int(p.stairs) - 1
		if steps > 0:
			# Staircase / island chain: goes up, the last steps may come down.
			var dir := -1.0
			var sx := x
			var sy := y
			for k in steps:
				var sw := rng.randf_range(p.w[0], p.w[1])
				sx += w * 0.75 + rng.randf_range(20.0, 60.0)
				if k >= 2 and rng.randf() < 0.5:
					dir = 1.0
				sy += dir * rng.randf_range(STEP_UP[0], STEP_UP[1])
				sy = minf(sy, -140.0)
				platforms.append(Rect2(sx, sy, sw, 24))
				w = sw
				end_x = sx + sw
		else:
			var uy := y
			var ux := x
			var uw := w
			for k in 2:
				if rng.randf() >= up * (1.0 if k == 0 else 0.6):
					break
				var nw := rng.randf_range(p.up_w[0], p.up_w[1])
				ux = ux + uw * 0.6
				uy -= rng.randf_range(STEP_UP[0], STEP_UP[1])
				platforms.append(Rect2(ux, uy, nw, 24))
				uw = nw
				end_x = maxf(end_x, ux + nw)
		x = end_x + rng.randf_range(p.gap[0], p.gap[1]) * gap_k - 200.0


static func _base_layout(stage: int) -> Dictionary:
	if stage <= 1:
		var l: Dictionary = STAGE.duplicate(true)
		var plats: Array = STAGE1_PLATFORMS.duplicate()
		var shards := []
		var r1 := RandomNumberGenerator.new()
		r1.seed = 4242
		_tower(1700.0, 6, r1, plats, shards)
		l.platforms = plats
		l.shards = shards
		return l
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 7919 + 13
	var extra := mini(stage - 1, 10)
	var length := 5600.0 + extra * 500.0
	var boss_at := length - 700.0
	var wave_count := 4 + mini((stage - 1) / 2, 5)
	var waves := _waves(stage, wave_count, boss_at, rng)
	var platforms := []
	var shards := []
	_platforms(stage, boss_at, rng, platforms, shards)
	return {"length": length, "waves": waves, "boss_at": boss_at, "platforms": platforms, "shards": shards}
