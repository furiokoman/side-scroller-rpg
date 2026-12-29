class_name EconomyData
## The small economy around the village: what things cost, what the machines
## make, the weapons. Only numbers and texts; the rules are in
## scripts/core/economy.gd, the people in data/village_data.gd.
##
## Everything here is kept on death (Mira saves it, scripts/world/rescue_owl.gd).
## Machines run while one plays: every beaten group of enemies is one step, a
## boss counts as BOSS_STEPS. Nothing depends on real time.

const BOSS_STEPS := 2

# --- Glutsplitter ----------------------------------------------------------------
const EMBER := Color(1.0, 0.55, 0.25)
## Glutsplitter an enemy drops, per point of its XP, and how much that and the
## prices of daily things grow per stage.
const EMBERS_PER_XP := 0.4
const GROWTH := 0.08

# --- Materials: one per region -----------------------------------------------------
const MATERIALS := [
	{"name": "Glutstahl", "color": Color(1.0, 0.5, 0.35)},
	{"name": "Tiefeneisen", "color": Color(0.45, 0.75, 1.0)},
	{"name": "Sonnenglas", "color": Color(1.0, 0.85, 0.4)},
	{"name": "Kernholz", "color": Color(0.55, 0.9, 0.5)},
	{"name": "Rissglas", "color": Color(0.78, 0.6, 1.0)},
]
const MATS_ELITE := 1
const MATS_BOSS := 3
const MATS_TREASURE := 1
const MATS_RICH := 2

# --- Potions -----------------------------------------------------------------------
const POTION_HEAL := 0.5       # of the full life
const POTION_COOLDOWN := 1.0
const POTION_PRICE := 20       # grows with the furthest stage
## Places on the belt: [stage one must have reached, price]. The first is free.
const BELT := [[1, 0], [4, 120], [8, 350], [12, 800], [16, 1500]]

# --- Machines: price per level, the first is building it ----------------------------
## from: stage one must have reached.
const MACHINES := {
	"mill": {"name": "Splittermühle", "from": 1, "price": [40, 150, 450, 1000, 2000],
		"make": [4, 7, 11, 16, 22], "room": [60, 140, 300, 600, 1100]},
	"forge": {"name": "Schmelzofen", "from": 2, "price": [60, 350, 900],
		"steps": [4, 3, 2]},
	# make: share of the mastery XP earned while playing that is stored on top.
	"echo": {"name": "Echospeicher", "from": 6, "price": [300, 700, 1400, 2400, 4000],
		"make": [0.06, 0.08, 0.10, 0.12, 0.15], "room": [200, 500, 1100, 2200, 4000]},
}
## The Echospeicher holds this much more per act of the story.
const ECHO_ROOM_PER_ACT := 0.5

# --- Weapons ------------------------------------------------------------------------
## bonus: more damage of sword or fists, step: more per refinement (steps times).
## simple = level of the Schmelzofen that makes it; the others are the smith's.
## mat = region whose material it takes.
const WEAPONS := {
	"iron_sword": {"slot": "sword", "name": "Eisenklinge", "simple": 1, "mat": 0, "color": Color(0.72, 0.76, 0.82)},
	"iron_fists": {"slot": "fist", "name": "Eisenfäuste", "simple": 1, "mat": 0, "color": Color(0.72, 0.76, 0.82)},
	"steel_sword": {"slot": "sword", "name": "Stahlklinge", "simple": 2, "mat": 1, "color": Color(0.8, 0.9, 1.0)},
	"steel_fists": {"slot": "fist", "name": "Stahlfäuste", "simple": 2, "mat": 1, "color": Color(0.8, 0.9, 1.0)},
	"glass_sword": {"slot": "sword", "name": "Glasschwert", "simple": 3, "mat": 2, "color": Color(1.0, 0.93, 0.7)},
	"glass_fists": {"slot": "fist", "name": "Glasfäuste", "simple": 3, "mat": 2, "color": Color(1.0, 0.93, 0.7)},
	"ember_sword": {"slot": "sword", "name": "Glutschwert", "mat": 0, "trait": "burn", "color": Color(1.0, 0.5, 0.25)},
	"ember_fists": {"slot": "fist", "name": "Glutfäuste", "mat": 0, "trait": "burn", "color": Color(1.0, 0.5, 0.25)},
	"tide_sword": {"slot": "sword", "name": "Flutklinge", "mat": 1, "trait": "bleed", "color": Color(0.4, 0.75, 1.0)},
	"tide_fists": {"slot": "fist", "name": "Ankerfäuste", "mat": 1, "trait": "push", "color": Color(0.4, 0.75, 1.0)},
	"sun_sword": {"slot": "sword", "name": "Sonnenklinge", "mat": 2, "trait": "energy", "color": Color(1.0, 0.85, 0.35)},
	"sun_fists": {"slot": "fist", "name": "Sonnenfäuste", "mat": 2, "trait": "energy", "color": Color(1.0, 0.85, 0.35)},
	"root_sword": {"slot": "sword", "name": "Wurzelklinge", "mat": 3, "trait": "speed", "color": Color(0.5, 0.9, 0.45)},
	"root_fists": {"slot": "fist", "name": "Wurzelfäuste", "mat": 3, "trait": "speed", "color": Color(0.5, 0.9, 0.45)},
	"rift_sword": {"slot": "sword", "name": "Himmelsklinge", "mat": 4, "trait": "reach", "color": Color(0.75, 0.5, 1.0)},
	"rift_fists": {"slot": "fist", "name": "Himmelsfäuste", "mat": 4, "trait": "stun", "color": Color(0.75, 0.5, 1.0)},
}
const SLOTS := ["sword", "fist"]
const SIMPLE := {"bonus": [0.10, 0.14, 0.18], "step": 0.03, "steps": 3, "price": [50, 160, 350], "mats": [2, 4, 6]}
const FINE := {"bonus": 0.25, "step": 0.07, "steps": 5, "price": 400, "mats": 8}
## Refining: this times the number of the step, in Glutsplitter and material.
const REFINE_SIMPLE := [40, 1]
const REFINE_FINE := [200, 3]
const TRAITS := {
	"burn": "Treffer setzen in Brand",
	"bleed": "Doppelte Blutung",
	"push": "Mehr Rückstoß",
	"energy": "Mehr Energie pro Treffer",
	"speed": "Schnellere Hiebe",
	"reach": "Größere Reichweite",
	"stun": "Betäubt öfter",
}
const BURN := [0.25, 2.5]      # of the hit per second, seconds
const BLEED := 2.0
const PUSH := 1.5
const ENERGY := 1.5
const SPEED := 0.15
const REACH := 1.25
const STUN := 0.1
