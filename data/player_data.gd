class_name PlayerData
## All player tuning in one place. Balance the game by editing numbers here,
## not by digging through player_body.gd. The skill tree and the masteries
## add to copies of these values at runtime (GameState.compute_stats).

## Resources: HP, Energy (Reiatsu/Ki/Chakra/Haki) and the Overdrive bar.
const STATS := {
	"max_hp": 100.0,
	"max_energy": 100.0,
	"energy_regen": 7.0,        # per second, always
	"energy_per_hit": 3.0,      # melee hits refill energy faster
	"overdrive_per_hit": 2.5,   # 0..100, full = evolution ready (U)
	"overdrive_per_kill": 6.0,
	"overdrive_per_damage_taken": 0.3,
	"hurt_stun": 0.28,          # no control after being hit
	"hurt_iframes": 0.9,        # invulnerable after being hit
	"armor": 0.0,               # 0.0..0.8 damage reduction
}

const MOVEMENT := {
	"run_speed": 340.0,
	"ground_accel": 3200.0,
	"ground_friction": 2800.0,
	"air_accel": 2000.0,
	"gravity": 2000.0,
	"max_fall_speed": 1100.0,
	"jump_velocity": -780.0,
	"jump_cut": 0.45,          # velocity kept when jump is released early
	"coyote_time": 0.10,       # still allowed to jump shortly after leaving ground
	"jump_buffer": 0.12,       # jump pressed shortly before landing still counts
	"air_jumps": 1,            # double jump
}

const DASH := {
	"speed": 1000.0,
	"duration": 0.16,
	"cooldown": 0.45,
	"invulnerable": true,      # i-frames while dashing
	"afterimage_every": 0.025,
}

const COMBAT := {
	"crit_chance": 0.10,
	"crit_multiplier": 1.75,
	"combo_reset": 0.45,       # seconds after a swing before the combo starts over
	"air_gravity_scale": 0.35, # hang time while attacking in the air
}

## The basic 3-hit combo (J / touch "ATK").
##   startup/active/recovery : seconds per phase of the swing
##   hitbox                  : size of the hit rectangle in front of the player
##   lunge                   : forward push at swing start (px/s)
##   knockback               : pushes the enemy (x is multiplied by facing)
##   hitstop / shake         : game feel per hit
##   arc                     : sword angle from -> to, in degrees (0 = forward)
const COMBO := [
	{
		"name": "Slash",
		"damage": 10,
		"startup": 0.04, "active": 0.08, "recovery": 0.16,
		"hitbox": Vector2(110, 80),
		"lunge": 160.0,
		"knockback": Vector2(170, -40),
		"hitstop": 0.035, "shake": 2.0,
		"arc": Vector2(-110, 40),
	},
	{
		"name": "Back Slash",
		"damage": 12,
		"startup": 0.04, "active": 0.08, "recovery": 0.18,
		"hitbox": Vector2(115, 85),
		"lunge": 180.0,
		"knockback": Vector2(200, -60),
		"hitstop": 0.04, "shake": 2.5,
		"arc": Vector2(60, -100),
	},
	{
		"name": "Finisher",
		"damage": 24,
		"startup": 0.08, "active": 0.10, "recovery": 0.32,
		"hitbox": Vector2(140, 100),
		"lunge": 320.0,
		"knockback": Vector2(650, -320),
		"hitstop": 0.06, "shake": 7.0,
		"arc": Vector2(-150, 70),
	},
]


## Fist style (Faustkampf, switch with Q / touch "STIL"): faster 4-hit chain,
## shorter reach, the last hit launches. Same fields as COMBO; "punch" is
## the arm height for the drawing (-1 low .. 1 high).
const FIST_COMBO := [
	{
		"name": "Jab",
		"damage": 7,
		"startup": 0.03, "active": 0.06, "recovery": 0.10,
		"hitbox": Vector2(80, 70),
		"lunge": 120.0,
		"knockback": Vector2(120, -30),
		"hitstop": 0.03, "shake": 1.5,
		"arc": Vector2(0, 0), "punch": 0.0,
	},
	{
		"name": "Cross",
		"damage": 8,
		"startup": 0.03, "active": 0.06, "recovery": 0.11,
		"hitbox": Vector2(85, 70),
		"lunge": 140.0,
		"knockback": Vector2(150, -40),
		"hitstop": 0.035, "shake": 2.0,
		"arc": Vector2(0, 0), "punch": 0.2,
	},
	{
		"name": "Hook",
		"damage": 10,
		"startup": 0.04, "active": 0.07, "recovery": 0.13,
		"hitbox": Vector2(90, 80),
		"lunge": 160.0,
		"knockback": Vector2(200, -60),
		"hitstop": 0.04, "shake": 2.5,
		"arc": Vector2(0, 0), "punch": -0.3,
	},
	{
		"name": "Uppercut",
		"damage": 22,
		"startup": 0.07, "active": 0.09, "recovery": 0.26,
		"hitbox": Vector2(100, 120),
		"lunge": 240.0,
		"knockback": Vector2(260, -640),
		"hitstop": 0.06, "shake": 6.0,
		"arc": Vector2(0, 0), "punch": 1.0,
	},
]
