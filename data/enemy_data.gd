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


## Story regions (docs/STORY.md), one per stage, cycling every 5 stages
## ("Zyklus"). Look, boss, boss move set and story text per region.
## Boss attacks (boss.gd): listing an attack twice makes it more likely.
## attacks2 join the move set in phase 2 (listing one already known doubles it).
## Palette index matches parallax_background.gd PALETTES.
const THEMES := [
	{"name": "Ascheheim", "boss": "Vael", "skyline": "roofs", "kind": "arrancar",
	 "title": "Die Klinge der Leere", "enemy_tint": Color(0.5, 0.2, 0.3), "favored": ["grunt", "archer", "shaman"],
	 "attacks": ["dash", "volley", "slam", "cero"],
	 "attacks2": ["triple_dash", "beam"],
	 "ground": Color(0.16, 0.12, 0.14), "edge": Color(0.45, 0.32, 0.3), "boss_tint": Color(1, 1, 1),
	 "intro": ["Der Himmel über Aurem ist zerrissen. Leere regnet auf das Nachtdorf.",
		"Vael, einst ein Wächter wie du, bewacht hier den ersten Siegelstein."],
	 "waves": ["Masken brechen aus den Hütten!", "Schützen auf den Dächern!", "Die Priester rufen Verstärkung!",
		"Das Dorf brennt. Halte durch!", "Die letzte Welle vor Vael!"],
	 "boss_line": "„Auch du wirst eine Maske tragen, Wächter.“"},
	{"name": "Nebelhafen", "boss": "Korrag", "skyline": "masts", "kind": "admiral",
	 "title": "Admiral der Flut", "enemy_tint": Color(0.3, 0.45, 0.7), "favored": ["brute", "bomber", "shield", "lancer"],
	 "attacks": ["anchor", "cannon", "slam", "summon", "tide"],
	 "attacks2": ["fan", "tide"],
	 "ground": Color(0.1, 0.13, 0.17), "edge": Color(0.35, 0.45, 0.5), "boss_tint": Color(0.6, 0.85, 1.0),
	 "intro": ["Im Nebel liegt eine Flotte ohne Gesichter vor Anker.",
		"Admiral Korrag hält den zweiten Siegelstein im Bauch seines Flaggschiffs."],
	 "waves": ["Entermannschaft an Land!", "Bomben aus dem Nebel!", "Die Schildwall-Garde rückt vor!",
		"Der Hafen bebt unter schweren Stiefeln.", "Korrags Leibgarde!"],
	 "boss_line": "„Die Flut nimmt alles. Auch dich.“"},
	{"name": "Sonnenfeste", "boss": "Sarukh", "skyline": "towers", "kind": "saiyan",
	 "title": "Der Sonnenbrecher", "enemy_tint": Color(0.7, 0.5, 0.25), "favored": ["charger", "golem", "flyer", "shield"],
	 "attacks": ["barrage", "rush", "big_bang", "skyfall"],
	 "attacks2": ["beam", "triple_dash"],
	 "ground": Color(0.3, 0.2, 0.12), "edge": Color(0.75, 0.55, 0.3), "boss_tint": Color(1.0, 0.8, 0.45),
	 "intro": ["Die Wüstenfestung glüht. Sarukh trinkt das Licht der Sonne.",
		"Der dritte Siegelstein brennt in seiner Faust."],
	 "waves": ["Bullen stürmen durch das Tor!", "Flatterer aus der Sonne!", "Die Mauern spucken Masken!",
		"Hitze und Staub. Weiter!", "Sarukhs Wüstengarde!"],
	 "boss_line": "„Ich habe die Sonne zerbrochen. Was bist du dagegen?“"},
	{"name": "Waldtempel", "boss": "Ren", "skyline": "pines", "kind": "ninja",
	 "title": "Herr der roten Schatten", "enemy_tint": Color(0.25, 0.45, 0.3), "favored": ["assassin", "leaper", "wisp", "archer"],
	 "attacks": ["blink", "shadow_clones", "fireball", "shuriken", "fan"],
	 "attacks2": ["pillars", "triple_dash"],
	 "ground": Color(0.1, 0.14, 0.1), "edge": Color(0.35, 0.5, 0.3), "boss_tint": Color(0.6, 1.0, 0.6),
	 "intro": ["Im alten Tempel des Ordens bewegen sich die Schatten von selbst.",
		"Ren hat seinen Schatten der Leere verkauft. Er hütet den vierten Siegelstein."],
	 "waves": ["Klingen aus dem Unterholz!", "Pfeile zwischen den Kiefern!", "Die Schatten werden mehr!",
		"Der Tempel erinnert sich an dich.", "Rens Schattenzirkel!"],
	 "boss_line": "„Du siehst mich nicht. Du siehst nur meine Schatten.“"},
	{"name": "Himmelsriss", "boss": "Nihil", "skyline": "ruins", "kind": "nihil",
	 "title": "Der Leere Kaiser", "enemy_tint": Color(0.45, 0.3, 0.75), "favored": ["leaper", "wisp", "shaman", "golem", "assassin"],
	 "attacks": ["blink", "pillars", "beam", "big_bang", "summon", "volley"],
	 "attacks2": ["skyfall", "tide", "fan", "triple_dash", "pillars"],
	 "ground": Color(0.1, 0.08, 0.16), "edge": Color(0.55, 0.4, 0.85), "boss_tint": Color(0.8, 0.6, 1.0),
	 "intro": ["Alle vier Siegelsteine leuchten. Ihr steigt in den Riss hinauf.",
		"Zwischen schwebenden Ruinen wartet der Leere Kaiser."],
	 "waves": ["Die Leere formt neue Masken!", "Ruinen stürzen, Feinde fallen mit!", "Echos der Herolde!",
		"Der Riss schreit.", "Nihils Ehrengarde!"],
	 "boss_line": "„Ich bin das Ende jeder Geschichte.“"},
]

const SEAL_STONES := 4


## Story cycle (1 = stages 1-5, 2 = 6-10, ...).
static func cycle(stage: int) -> int:
	return (maxi(stage, 1) - 1) / THEMES.size() + 1


static func region(stage: int) -> int:
	return (maxi(stage, 1) - 1) % THEMES.size()


## "Kapitel 3 · Sonnenfeste" (+ "· Zyklus 2" from the second cycle on).
static func stage_title(stage: int) -> String:
	var t := "Kapitel %d · %s" % [region(stage) + 1, theme(stage).name]
	if cycle(stage) > 1:
		t += " · Zyklus %d" % cycle(stage)
	return t


## Boss name; from the second cycle on the heralds return as echoes.
static func boss_name(stage: int) -> String:
	var n: String = theme(stage).boss
	if cycle(stage) > 1 and region(stage) < THEMES.size() - 1:
		return "Echo von " + n
	return n


static func story_intro(stage: int) -> Array:
	var lines: Array = theme(stage).intro.duplicate()
	if cycle(stage) > 1:
		lines[0] = "Zyklus %d: Der Riss ist wieder aufgerissen, stärker als zuvor." % cycle(stage)
	return lines


static func wave_line(stage: int, wave_index: int) -> String:
	var w: Array = theme(stage).waves
	return w[clampi(wave_index, 0, w.size() - 1)]


## Line under "STAGE N GESCHAFFT".
static func victory_line(stage: int) -> String:
	var r := region(stage)
	if r == THEMES.size() - 1:
		return "Nihil ist in den Riss zurückgeworfen ... vorerst."
	return "Siegelstein %d/%d zurückerobert" % [r + 1, SEAL_STONES]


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


## Same type at most MAX_SAME_TYPE times per wave (grunts unlimited), at
## most MAX_HEAVY tanks (brute / charger), none in the first wave. Without
## this, waves like "5 bombers" or "3 shields + 2 chargers" came up.
const MAX_SAME_TYPE := 2
const MAX_HEAVY := 2
const HEAVY := ["brute", "charger", "golem"]


static func _fits_wave(enemies: Array, key: String, wave_index: int) -> bool:
	if key == "grunt":
		return true
	var heavy := key in HEAVY
	if heavy and wave_index == 0:
		return false
	var same := 0
	var heavies := 0
	for e: String in enemies:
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


static func _tower(x: float, tiers: int, rng: RandomNumberGenerator, platforms: Array, shards: Array) -> float:
	var y := -rng.randf_range(130.0, 150.0)
	var side := 1.0
	var px := x
	var right := x
	for i in tiers:
		var w := rng.randf_range(170.0, 220.0)
		platforms.append(Rect2(px, y, w, 24))
		right = maxf(right, px + w)
		if i == tiers - 1 or y - TOWER_STEP < TOWER_TOP_LIMIT:
			shards.append(Vector2(px + w * 0.5, y - 40.0))
			break
		px += side * rng.randf_range(150.0, 190.0)
		side = -side
		y -= TOWER_STEP + rng.randf_range(-8.0, 6.0)
	return right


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
	var waves := []
	var span := (boss_at - 1000.0) - 900.0
	for i in wave_count:
		var at := 900.0 + span * i / maxf(wave_count - 1, 1)
		var n := mini(3 + i + stage / 2, 16)
		var enemies := []
		var pool := enemy_pool(stage)
		var favored: Array = theme(stage).favored
		for k in n:
			var key := "grunt"
			# A few tries to find a type that doesn't break the wave caps.
			for attempt in 4:
				var pick: String = pool[rng.randi() % pool.size()]
				# The theme's signature enemies show up more often.
				if rng.randf() < 0.35:
					pick = favored[rng.randi() % favored.size()]
				if _fits_wave(enemies, pick, i):
					key = pick
					break
			enemies.append(key)
		var side: String = "right" if i == 0 else ["both", "both", "left", "right"][rng.randi() % 4]
		waves.append({"at": at, "side": side, "enemies": enemies})
	var platforms := []
	var shards := []
	# Sky towers first; the normal platforms leave room around them.
	var towers := []
	var tx := 1300.0 + rng.randf_range(0.0, 400.0)
	var tiers := 6 + mini(stage / 3, 2)
	while tx < boss_at - 1300.0:
		var right := _tower(tx, tiers, rng, platforms, shards)
		towers.append(Vector2(tx - 250.0, right + 250.0))
		tx = right + rng.randf_range(1200.0, 1900.0)
	var x := 600.0
	while x < boss_at - 500.0:
		var blocked := false
		for t: Vector2 in towers:
			if x + 300.0 > t.x and x < t.y:
				blocked = true
				x = t.y
		if blocked:
			continue
		var w := rng.randf_range(170.0, 280.0)
		var y := -rng.randf_range(150.0, 230.0)
		platforms.append(Rect2(x, y, w, 24))
		if rng.randf() < 0.45:   # a second, higher step
			platforms.append(Rect2(x + w * 0.6, y - rng.randf_range(120.0, 150.0), rng.randf_range(160.0, 220.0), 24))
		x += rng.randf_range(450.0, 900.0)
	return {"length": length, "waves": waves, "boss_at": boss_at, "platforms": platforms, "shards": shards}
