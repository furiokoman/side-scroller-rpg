class_name TutorialData
## The hints of the tutorial, as plain data. scripts/ui/tutorial.gd shows
## them one at a time during the normal game; a hint is done as soon as the
## player did what it asks for.
##
## Order = priority: of all hints that fit the moment, the first one shows.
## (The tree comes first: it only fits once there are points to spend, and a
## player who ignores another hint must still hear about it.)
## Rule: never name anything the player hasn't unlocked yet. Skills and forms
## are named by the game at runtime (%s in `title`).
##
##   id      : saved in GameState.tutorial once done
##   when    : "run"   between the waves
##             "fight" while enemies are there
##             "play"  both of them
##             "tree"  while the skill tree is open
##   actions : their buttons are shown (key, controller or touch button)
##   core    : belongs to the introduction (the others come much later)
const STEPS := [
	# Outside the tree "learn" asks to open it, inside to spend a point.
	{"id": "learn", "when": "run", "core": true, "actions": ["skill_tree"],
	 "title": "Du hast Skillpunkte!", "text": "Jedes Level bringt neue. Öffne den Skillbaum und gib sie aus."},
	{"id": "learn", "when": "tree", "core": true, "command": "learn",
	 "title": "Lerne deinen ersten Skill", "text": "Leuchtende Felder kannst du lernen. Unten steht, was sie tun."},
	{"id": "mastery", "when": "tree", "core": true, "command": "mastery",
	 "title": "Gelernt!", "text": "Skills werden auch durch Benutzen besser. Schau in den Reiter „Meisterung“."},
	{"id": "close", "when": "tree", "core": true, "command": "close",
	 "title": "So wächst dein Baum", "text": "Punkte und Meisterungen öffnen neue Felder. Schließ den Baum und kämpf weiter."},
	{"id": "move", "when": "run", "core": true, "actions": ["move_left", "move_right"],
	 "title": "Laufen", "text": "Geh nach rechts, dort warten die ersten Gegner."},
	{"id": "jump", "when": "run", "core": true, "actions": ["jump"],
	 "title": "Springen", "text": "In der Luft nochmal drücken: Doppelsprung."},
	{"id": "dash", "when": "run", "core": true, "actions": ["dash"],
	 "title": "Ausweichen", "text": "Ein Dash rettet dich aus Angriffen, auch in der Luft."},
	{"id": "attack", "when": "fight", "core": true, "actions": ["attack"],
	 "title": "Kombo", "text": "Dreimal hintereinander drücken: Der letzte Treffer ist der stärkste."},
	{"id": "skill", "when": "play", "actions": [],
	 "title": "Neuer Skill: %s", "text": "Kostet Energie, den blauen Balken. Deine Treffer füllen ihn wieder auf."},
	{"id": "style", "when": "run", "core": true, "actions": ["switch_style"],
	 "title": "Schwert oder Faust", "text": "Wechsle den Kampfstil. Was du benutzt, wird mit der Zeit stärker."},
	{"id": "evolution", "when": "play", "actions": ["ultimate"],
	 "title": "Bereit: %s", "text": "Der gelbe Balken ist voll. Verwandle dich!"},
]

## Closing card after the introduction.
const DONE_TITLE := "Das war’s schon!"
const DONE_TEXT := "Alle Tasten stehen im Pausenmenü unter „Steuerung“."


## Every id once.
static func ids(core_only := false) -> Array:
	var out := []
	for s: Dictionary in STEPS:
		if not out.has(s.id) and (s.get("core", false) or not core_only):
			out.append(s.id)
	return out
