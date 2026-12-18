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
