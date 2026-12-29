class_name DifficultyData
## The four difficulties. Chosen before a new game starts, saved with it
## (GameState.difficulty) and fixed from then on.
##
##   DifficultyData.val("damage")     factor of the running game
##
## "normal" is the balance everything else is tuned for: all its factors are 1.
## The numbers of the others were checked with tests/run_playtest.sh
## (BOT_DIFFICULTY).
##
##   hp         HP of all enemies
##   damage     damage the player takes
##   windup     how long bosses show an attack before it comes
##   wits       how often bosses dodge, chain attacks and aim ahead
##   heal       healing after each wave
##   elite_add  added to the chance of an elite

## Used where nothing has been chosen (e.g. a guest in co-op with a new save),
## and for saves from before there was a choice.
const NORMAL := "normal"

const LEVELS := {
	"easy": {
		"name": "Leicht",
		"desc": "Gegner halten weniger aus und treffen schwächer. Für die Story.",
		"color": Color(0.45, 1.0, 0.6),
		"hp": 0.75, "damage": 0.6, "windup": 1.2, "wits": 0.7, "heal": 1.5, "elite_add": -0.05,
	},
	"normal": {
		"name": "Mittel",
		"desc": "So ist das Spiel gedacht.",
		"color": Color(0.5, 0.8, 1.0),
		"hp": 1.0, "damage": 1.0, "windup": 1.0, "wits": 1.0, "heal": 1.0, "elite_add": 0.0,
	},
	"hard": {
		"name": "Schwer",
		"desc": "Gegner halten mehr aus und treffen härter. Bosse sind schneller.",
		"color": Color(1.0, 0.75, 0.35),
		"hp": 1.25, "damage": 1.4, "windup": 0.9, "wits": 1.2, "heal": 0.75, "elite_add": 0.05,
	},
	"merciless": {
		"name": "Gnadenlos",
		"desc": "Jeder Fehler tut weh. Keine Heilung nach besiegten Gruppen, mehr Elitegegner.",
		"color": Color(1.0, 0.4, 0.4),
		"hp": 1.5, "damage": 2.2, "windup": 0.8, "wits": 1.4, "heal": 0.0, "elite_add": 0.1,
	},
}

## Co-op: the host's difficulty counts for everyone (net/coop.gd sets it).
static var room := ""


## The difficulty that counts right now.
static func current() -> String:
	if Net.is_guest() and LEVELS.has(room):
		return room
	return GameState.difficulty if LEVELS.has(GameState.difficulty) else NORMAL


static func val(key: String) -> float:
	return float(LEVELS[current()][key])


## Name for a saved id, "" if none was chosen yet.
static func name_of(id: String) -> String:
	return Lang.t(LEVELS[id].name) if LEVELS.has(id) else ""
