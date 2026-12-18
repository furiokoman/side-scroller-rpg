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
		"name": "Schatten-Ninja",
		"ai": "ranged",
		"hp": 32, "damage": 7, "speed": 150.0,
		"attack_range": 560.0, "keep_distance": 330.0, "windup": 0.6, "recover": 1.3,
		"projectile_speed": 540.0, "knockback": Vector2(200, -120),
		"poise": 0, "weight": 0.9,
		"size": Vector2(36, 80),
		"xp": 4,
	},
	"brute": {
		"name": "Panzer-Marine",
		"ai": "melee",
		"hp": 190, "damage": 17, "speed": 85.0,
		"attack_range": 105.0, "windup": 0.8, "active": 0.16, "recover": 0.9,
		"lunge": 140.0, "knockback": Vector2(520, -300),
		"poise": 45, "weight": 2.4,
		"size": Vector2(70, 110),
		"xp": 12,
	},
	"boss": {
		"name": "Hollow-Kommandant",
		"ai": "boss",
		"hp": 1100, "damage": 14, "speed": 210.0,
		"attack_range": 120.0, "windup": 0.55, "recover": 0.7,
		"projectile_speed": 600.0, "knockback": Vector2(480, -260),
		"poise": 140, "weight": 3.0,
		"size": Vector2(70, 150),
		"xp": 60,
	},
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
		{"at": 2900.0, "side": "both", "enemies": ["brute", "grunt", "grunt", "archer"]},
		{"at": 3900.0, "side": "both", "enemies": ["archer", "grunt", "brute", "grunt", "archer", "grunt"]},
	],
	"boss_at": 4900.0,
}


## Look, boss name and boss move set per stage (cycles every 4 stages).
## Boss attacks (boss.gd): dash, volley, slam, cero (big slow energy ball,
## jump over it), blink (teleports behind you, then strikes). Listing an
## attack twice makes it more likely. Palette index
## matches parallax_background.gd PALETTES.
const THEMES := [
	{"name": "Nachtdorf", "boss": "Arrancar-Kommandant", "skyline": "roofs",
	 "attacks": ["dash", "volley", "slam", "cero"],
	 "ground": Color(0.16, 0.12, 0.14), "edge": Color(0.45, 0.32, 0.3), "boss_tint": Color(1, 1, 1)},
	{"name": "Hafen im Nebel", "boss": "Marine-Vizeadmiral", "skyline": "masts",
	 "attacks": ["slam", "dash", "slam", "volley"],
	 "ground": Color(0.1, 0.13, 0.17), "edge": Color(0.35, 0.45, 0.5), "boss_tint": Color(0.6, 0.85, 1.0)},
	{"name": "Wüstenfestung", "boss": "Saiyajin-Krieger", "skyline": "towers",
	 "attacks": ["volley", "cero", "dash", "slam"],
	 "ground": Color(0.3, 0.2, 0.12), "edge": Color(0.75, 0.55, 0.3), "boss_tint": Color(1.0, 0.8, 0.45)},
	{"name": "Waldtempel", "boss": "Akatsuki-Ninja", "skyline": "pines",
	 "attacks": ["blink", "volley", "blink", "dash"],
	 "ground": Color(0.1, 0.14, 0.1), "edge": Color(0.35, 0.5, 0.3), "boss_tint": Color(0.6, 1.0, 0.6)},
]

## Stage 1 platforms (hand-made). Later stages are generated.
const STAGE1_PLATFORMS := [
	Rect2(700, -170, 220, 24),
	Rect2(1050, -300, 200, 24),
	Rect2(2400, -180, 260, 24),
	Rect2(3300, -200, 200, 24),
	Rect2(3600, -340, 200, 24),
]


static func theme(stage: int) -> Dictionary:
	return THEMES[(stage - 1) % THEMES.size()]


## Layout of a stage: length, waves, boss_at, platforms. Stage 1 is the
## hand-made STAGE; every later stage is generated from its number (same
## stage = same layout), longer, with more waves and more / tougher enemies.
static func layout(stage: int) -> Dictionary:
	if stage <= 1:
		var l: Dictionary = STAGE.duplicate(true)
		l.platforms = STAGE1_PLATFORMS
		return l
	var rng := RandomNumberGenerator.new()
	rng.seed = stage * 7919 + 13
	var extra := mini(stage - 1, 5)
	var length := 5600.0 + extra * 500.0
	var boss_at := length - 700.0
	var wave_count := 4 + mini((stage - 1) / 2, 3)
	var waves := []
	var span := (boss_at - 1000.0) - 900.0
	for i in wave_count:
		var at := 900.0 + span * i / maxf(wave_count - 1, 1)
		var n := mini(3 + i + stage / 2, 10)
		var enemies := []
		for k in n:
			var r := rng.randf()
			var brute_chance := minf(0.08 + stage * 0.03, 0.3)
			var archer_chance := minf(0.25 + stage * 0.02, 0.4)
			if i > 0 and r < brute_chance:
				enemies.append("brute")
			elif r < brute_chance + archer_chance:
				enemies.append("archer")
			else:
				enemies.append("grunt")
		var side: String = "right" if i == 0 else ["both", "both", "left", "right"][rng.randi() % 4]
		waves.append({"at": at, "side": side, "enemies": enemies})
	var platforms := []
	var x := 600.0
	while x < boss_at - 500.0:
		var w := rng.randf_range(170.0, 280.0)
		var y := -rng.randf_range(150.0, 230.0)
		platforms.append(Rect2(x, y, w, 24))
		if rng.randf() < 0.45:   # a second, higher step
			platforms.append(Rect2(x + w * 0.6, y - rng.randf_range(120.0, 150.0), rng.randf_range(160.0, 220.0), 24))
		x += rng.randf_range(450.0, 900.0)
	return {"length": length, "waves": waves, "boss_at": boss_at, "platforms": platforms}
