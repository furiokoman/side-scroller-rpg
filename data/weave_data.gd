class_name WeaveData
## The Skilltree ("Geflecht") as plain data: 14 strands (one per mastery) that
## grow upwards, and the crossings where two of them meet.
##
## Lower floor: the five base skills, every pair crosses once. Upper floor:
## their five evolutions, again every pair once. The four outer strands
## (jump, energy, fist, sword) span both floors.
## What a strand unlocks on its way is in MasteryData.PERKS; the screen that
## draws all this is scripts/ui/skill_tree_screen.gd.
##
## Nothing here is bought. A crossing opens by itself once both masteries
## reach its levels (GameState.linked). Between two base skills or two
## evolutions it also allows to fuse them; a fusion of more parts needs every
## crossing between its parts.

## Strands by number. The numbers are only used by the layout below.
const STRANDS := ["getsuga", "kamehameha", "rasengan", "clones", "haoshoku",
	"bankai", "super_saiyan", "sage", "dusk", "gear",
	"flight", "energy_mastery", "fist", "sword"]
const BASE := 5              # strands 0..4 = base skills
const EVO := 10              # strands 5..9 = evolutions
## Base skill -> the evolution it wakes at EVO_LEVEL of its mastery.
const EVO_OF := {"getsuga": "bankai", "kamehameha": "super_saiyan", "rasengan": "sage", "clones": "dusk", "haoshoku": "gear"}
const EVO_LEVEL := 50

## Symbol of every strand (ICONS), and what it is.
const INFO := {
	"getsuga": {"icon": "cut", "color": Color("a67bff"), "desc": "Riss in der Luft, durchschlägt Gegner. Mit ↑ / ↓ auch nach oben und unten."},
	"kamehameha": {"icon": "beam", "color": Color("ffc93d"), "desc": "Antippen für Lichtpfeile, halten und loslassen für den Strahl. Sofort wieder halten: Dauerstrahl."},
	"rasengan": {"icon": "swirl", "color": Color("3fdcb5"), "desc": "Wirbelkugel, schiebt Gegner vor sich her und mahlt den vordersten."},
	"clones": {"icon": "two", "color": Color("c3cdf2"), "desc": "Ruft Klone, die mitkämpfen. Mit der Meisterung werden es mehr."},
	"haoshoku": {"icon": "waves", "color": Color("4aa6ff"), "desc": "Druckwelle ohne Schaden: schaltet Schwächere aus, betäubt Gleichstarke."},
	"bankai": {"icon": "fire", "color": Color("ff7038"), "desc": "Hiebe schießen Wellen, der Dash schneidet. Wächst, solange du verwandelt bist."},
	"super_saiyan": {"icon": "sun", "color": Color("ffb52e"), "desc": "Skills kosten keine Energie, mehr Schaden. Wächst, solange du verwandelt bist."},
	"sage": {"icon": "leaf", "color": Color("8fd95e"), "desc": "Verlangsamt Gegner und heilt dich. Wächst, solange du verwandelt bist."},
	"dusk": {"icon": "moon", "color": Color("8f8cf0"), "desc": "Klone verschmelzen mit dir und wiederholen jeden Angriff. Wächst, solange du verwandelt bist."},
	"gear": {"icon": "tide", "color": Color("2fd3ee"), "desc": "Schild und Schockwellen. Wächst, solange du verwandelt bist."},
	"flight": {"icon": "jump", "color": Color("8fe3ff"), "desc": "Wächst mit jedem Sprung. Du springst immer höher."},
	"energy_mastery": {"icon": "bolt", "color": Color("ffe08a"), "desc": "Wächst mit verbrauchter Energie."},
	"fist": {"icon": "fist", "color": Color("ff9a5c"), "desc": "Wächst mit jedem Fausttreffer."},
	"sword": {"icon": "sword", "color": Color("d6dcf5"), "desc": "Wächst mit jedem Schwerttreffer."},
}

## The crossings: [strand a, strand b, level of a, level of b, key, name,
## effect, symbol]. The key is what the code asks for: GameState.linked(key).
## The order matters: the layout takes them from the bottom to the top.
const CROSSINGS := [
	[0, 1, 14, 14, "light_blade", "Lichtklinge", "Licht fließt in die Klinge: Schwert +50 % Reichweite.", "sword"],
	[2, 3, 14, 14, "whirl_watch", "Strudelwacht", "Jeder Klon wirft eine kleine Wirbelkugel mit.", "swirl"],
	[12, 4, 12, 14, "will_fist", "Willensfaust", "Der Aufwärtshaken löst eine kleine Druckwelle aus.", "fist"],
	[0, 3, 28, 28, "shadow_cut", "Schattenschnitt", "Klone wiederholen deinen Leerenschnitt.", "cut"],
	[2, 4, 28, 28, "stun_whirl", "Bannstrudel", "Der Mahlstrom betäubt, was er loslässt.", "magnet"],
	[11, 1, 20, 28, "sun_store", "Sonnenspeicher", "Treffer mit der Sonnenlanze geben Energie zurück.", "bolt"],
	[1, 3, 38, 38, "mirror_sun", "Spiegelsonne", "Klone lenken deinen Strahl auf weitere Gegner.", "sun"],
	[0, 4, 38, 38, "judge_cut", "Richterhieb", "Nach der Druckwelle trifft der nächste Schnitt doppelt.", "exec"],
	[12, 2, 28, 38, "whirl_fist", "Wirbelfaust", "Der letzte Schlag der Kombo stößt eine kleine Wirbelkugel ab.", "swirl"],
	[10, 11, 28, 28, "updraft", "Aufwind", "Springen und Dashen lädt Energie auf.", "jump2"],
	[1, 4, 65, 65, "spring_tide", "Springflut", "Dauer-Aura: stößt Gegner weg, regeneriert HP.", "tide"],
	[0, 2, 65, 65, "rift_break", "Rissbruch", "Der Dash endet mit einer Explosion.", "burst"],
	[10, 3, 42, 65, "shadow_dash", "Schattensprung", "Beim Dash bleibt ein Schatten stehen, der einmal zuschlägt.", "two"],
	[13, 12, 42, 42, "flow_switch", "Fließender Wechsel", "Wechsel zwischen Schwert und Faust mitten in der Kombo, der nächste Treffer zählt doppelt.", "spin"],
	[3, 4, 83, 83, "ghost_watch", "Geisterwacht", "Auch Klone lösen eine kleine Druckwelle aus.", "two"],
	[1, 2, 83, 83, "sun_storm", "Sonnensturm", "Der Strahl reißt einen Wirbel mit, der Gegner hineinzieht.", "wind"],
	[13, 0, 48, 83, "rift_blade", "Rissklinge", "Jeder fünfte Schwerthieb schickt einen kleinen Leerenschnitt los.", "cut"],
	[8, 9, 5, 5, "night_tide", "Nachtflut", "", "tide"],
	[6, 7, 5, 5, "summer_grove", "Sommerwald", "", "leaf"],
	[13, 5, 58, 5, "ember_blade", "Glutklinge", "Verwandelt brennen Schwerttreffer nach.", "fire"],
	[6, 9, 20, 20, "tidal_sun", "Gezeitensonne", "", "sun"],
	[5, 7, 20, 20, "ash_grove", "Aschenwald", "", "fire"],
	[10, 8, 66, 20, "dusk_jump", "Zwielichtsprung", "Jeder Luftsprung lässt einen Schatten auf Gegner los.", "jump2"],
	[13, 12, 66, 66, "duel_master", "Kampfmeister", "Beide Stile teilen sich ihre Kombo-Abschlüsse.", "crown"],
	[6, 8, 40, 40, "half_light", "Dämmerlicht", "", "moon"],
	[5, 9, 40, 40, "lava_tide", "Lavaflut", "", "drop"],
	[12, 7, 72, 40, "root_fist", "Wurzelfaust", "Faustschläge halten Gegner mit Wurzeln fest.", "leaf"],
	[10, 11, 72, 72, "weightless", "Schwerelos", "In der Luft kosten Skills weniger Energie.", "wind"],
	[5, 8, 60, 60, "ember_shade", "Glutschatten", "", "two"],
	[7, 9, 60, 60, "deep_root", "Tiefenwurzel", "", "magnet"],
	[11, 6, 80, 60, "endless_day", "Ewiger Tag", "Volle Energie verlängert die Sonnenform.", "clock"],
	[5, 6, 80, 80, "world_fire", "Weltenbrand", "", "burst"],
	[7, 8, 80, 80, "shade_grove", "Schattenhain", "", "eye"],
	[12, 9, 88, 80, "surf_fist", "Brandungsfaust", "Faustschläge laden den Schild der Flutform auf.", "shield"],
]


## Every pair of evolutions fuses into both at once; there is no more to say.
const EVO_FUSION_DESC := "%s und %s laufen gleichzeitig."

static var _by_key := {}


## Crossing by its key, as an index into CROSSINGS (-1 = no such key).
static func crossing(key: String) -> int:
	if _by_key.is_empty():
		for i in CROSSINGS.size():
			_by_key[CROSSINGS[i][4]] = i
	return int(_by_key.get(key, -1))


## Crossing between two base skills or two evolutions, by id (-1 = none).
static func between(a: String, b: String) -> int:
	var x := STRANDS.find(a)
	var y := STRANDS.find(b)
	for i in CROSSINGS.size():
		var c: Array = CROSSINGS[i]
		if (c[0] == x and c[1] == y) or (c[0] == y and c[1] == x):
			return i
	return -1


## Does this crossing allow a fusion? (The others only give their effect.)
static func is_fusion(i: int) -> bool:
	return int(CROSSINGS[i][0]) < EVO and int(CROSSINGS[i][1]) < EVO


## Base skill whose mastery wakes this evolution.
static func skill_of_evo(mode: String) -> String:
	return String(EVO_OF.find_key(mode))


# ---------------------------------------------------------------------------
# Layout: where every strand runs. Same numbers for everybody, so the tree
# looks the same whatever is unlocked; the screen hides what is not there yet.
# ---------------------------------------------------------------------------

const WIDTH := 1226.0
const STEP := 132.0          # distance between two strands
const CROSS_H := 120.0       # height of a row of crossings
const MID_H := 430.0         # between the two floors: the Allkern

## Pieces between two rows of crossings: [from level, up to level, height].
const FLOOR_1 := [[0, 14, 240], [14, 28, 290], [28, 38, 230], [38, 65, 370], [65, 83, 240], [83, 99.5, 130]]
const FLOOR_2 := [[0, 5, 50], [5, 20, 150], [20, 40, 240], [40, 60, 150], [60, 80, 240], [80, 99.5, 130]]
## Levels of the outer strands beside those pieces.
const OUTER_1 := [[0, 12], [12, 20], [20, 28], [28, 42], [42, 48]]
const OUTER_2 := [[58, 66], [66, 72], [72, 80], [80, 88], [88, 99.5]]
const OUTER_GAP := [48, 58]
## What the outer strands do in every row: [slot] = it changes places with its
## neighbour (and crosses it), [a, b] = it touches that inner strand.
const OUTER_ROWS := [[[12, 4]], [[11, 1]], [[0], [12, 2]], [[10, 3], [7]], [[13, 0]],
	[[13, 5]], [[10, 8], [7]], [[0], [12, 7]], [[11, 6]], [[12, 9]]]
const START := [10, 11, 0, 1, 2, 3, 4, 12, 13]

static var _layout := {}


## {"height", "all" (y of the Allkern), "evo" (y where the evolutions start),
##  "top" (point where everything meets), "lines": per strand its points from
##  the bottom up, "crossings": index -> point}
## A point: {"at": Vector2} and one of "base", "perk" (index), "cross" (index).
static func layout() -> Dictionary:
	if _layout.is_empty():
		_layout = _build()
	return _layout


static func _x(slot: float) -> float:
	return 85.0 + STEP * slot


static func _build() -> Dictionary:
	var lines := []
	for t in STRANDS.size():
		lines.append([])
	var crossings := {}
	var height := 205.0 + 10.0 * CROSS_H + MID_H + 260.0
	for s: Array in FLOOR_1 + FLOOR_2:
		height += float(s[2])
	var order := START.duplicate()
	var state := {"y": height - 125.0, "row": 0, "last": 0, "outer_y": 0.0}
	for i in order.size():
		lines[order[i]].append({"at": Vector2(_x(i), state.y), "base": true})
	state.y -= 30.0
	_floor(FLOOR_1, OUTER_1, false, order, lines, crossings, state)
	_ends(order, lines, state.y, true)
	var all_y: float = state.y - 165.0
	var evo_y: float = state.y - MID_H + 90.0
	for i in order.size():
		if order[i] < BASE:
			order[i] += BASE
			lines[order[i]].append({"at": Vector2(_x(i), evo_y), "base": true})
	state.y = evo_y - 40.0
	_floor(FLOOR_2, OUTER_2, true, order, lines, crossings, state)
	_ends(order, lines, state.y, false)
	return {"height": height, "all": all_y, "evo": evo_y, "top": Vector2(_x(4), 95.0), "lines": lines, "crossings": crossings}


static func _inner(slot: int) -> bool:
	return slot > 1 and slot < 7


## The last unlock of the strands, above the last row of crossings.
static func _ends(order: Array, lines: Array, y: float, inner_only: bool) -> void:
	for i in order.size():
		if _inner(i) or not inner_only:
			var perks: Array = MasteryData.PERKS[STRANDS[order[i]]]
			lines[order[i]].append({"at": Vector2(_x(i), y - 30.0), "perk": perks.size() - 1})


## Unlocks of strand `t` between two levels, spread over a piece of the way up.
static func _spread(lines: Array, t: int, levels: Array, y0: float, y1: float, x: float) -> void:
	var perks: Array = MasteryData.PERKS[STRANDS[t]]
	var found := []
	for k in perks.size():
		if perks[k].lvl >= levels[0] and perks[k].lvl < levels[1]:
			found.append(k)
	for k in found.size():
		lines[t].append({"at": Vector2(x, y0 + (y1 - y0) * (k + 1) / (found.size() + 1)), "perk": found[k]})


static func _floor(pieces: Array, outer: Array, upper: bool, order: Array, lines: Array, crossings: Dictionary, state: Dictionary) -> void:
	for k in pieces.size():
		var y0: float = state.y
		var y1: float = y0 - float(pieces[k][2])
		if not upper and k == 5:
			state.outer_y = y0
		for i in order.size():
			var t: int = order[i]
			if _inner(i):
				_spread(lines, t, pieces[k], y0, y1, _x(i))
			elif upper and k == 0:
				_spread(lines, t, OUTER_GAP, state.outer_y, y1, _x(i))
			elif upper or k < outer.size():
				_spread(lines, t, outer[k - 1 if upper else k], y0, y1, _x(i))
		state.y = y1
		for i in order.size():
			if _inner(i) or k < 5 or upper:
				lines[order[i]].append({"at": Vector2(_x(i), y1)})
		if k < 5:
			_crossing_row(k, order, lines, crossings, state)
			state.y -= CROSS_H
			for i in order.size():
				lines[order[i]].append({"at": Vector2(_x(i), state.y)})


static func _crossing_row(k: int, order: Array, lines: Array, crossings: Dictionary, state: Dictionary) -> void:
	var highest := 0
	var y: float = state.y - CROSS_H * 0.5
	var pairs := []      # [strand, strand, x, slot to swap or -1]
	for i in range(2 + k % 2, 6, 2):
		pairs.append([order[i], order[i + 1], _x(i + 0.5), i])
	for o: Array in OUTER_ROWS[state.row]:
		if o.size() == 1:
			pairs.append([order[o[0]], order[o[0] + 1], _x(o[0] + 0.5), o[0]])
	for p: Array in pairs:
		order[p[3]] = p[1]
		order[p[3] + 1] = p[0]
	for o: Array in OUTER_ROWS[state.row]:
		if o.size() == 2:
			pairs.append([o[0], o[1], (_x(order.find(o[0])) + _x(order.find(o[1]))) * 0.5, -1])
	for p: Array in pairs:
		var i: int = state.last
		while not (CROSSINGS[i][0] in [p[0], p[1]] and CROSSINGS[i][1] in [p[0], p[1]]):
			i += 1
		highest = maxi(highest, i)
		var at := Vector2(p[2], y)
		crossings[i] = at
		for t: int in [p[0], p[1]]:
			lines[t].append({"at": at, "cross": i})
	state.last = highest + 1
	state.row += 1


# ---------------------------------------------------------------------------
# Symbols
# ---------------------------------------------------------------------------

## Line drawings on a 24 x 24 grid: name, then the SVG path.
const ICONS := """
cut M4 20Q15 17 20 4M9 21Q18 18 21 10
cross M4 4Q12 10 20 20M20 4Q12 10 4 20
deflect M5 4Q14 12 5 20M21 12H12M15 9l-3 3 3 3
dash M3 8h9M3 12h6M3 16h9M13 5l7 7-7 7
clock M12 4a8 8 0 1 0 .01 0M12 8v4l3 2
big M3 21Q5 7 21 3Q17 17 3 21z
back M20 8H9a5 5 0 0 0 0 10h7M16 4l4 4-4 4
crack M12 3l8 3v6q0 6-8 9q-8-3-8-9V6zM12 3l-2 6 4 3-3 8
sword M12 2v14M7 16h10M12 16v6
arrows M3 6h14M14 3l3 3-3 3M3 12h18M18 9l3 3-3 3M3 18h14M14 15l3 3-3 3
beam M2 9h13M2 15h13M2 12h16M15 5q8 7 0 14z
fist M6 11V8q0-2 2-2t2 2q0-2 2-2t2 2q0-2 2-2t2 2v7q0 5-6 5t-6-5zM10 8v4M14 8v4
fire M12 3q6 6 6 11a6 6 0 0 1-12 0q0-3 2-5q1 3 3 3q-1-5 1-9z
sun M12 8a4 4 0 1 0 .01 0M12 1v3M12 20v3M1 12h3M20 12h3M4 4l2 2M18 18l2 2M20 4l-2 2M6 18l-2 2
aim M12 5a7 7 0 1 0 .01 0M12 1v6M12 17v6M1 12h6M17 12h6
twin M2 12h20M6 7l-4 5 4 5M18 7l4 5-4 5
wind M3 9h11a3 3 0 1 0-3-3M3 13h15a3 3 0 1 1-3 3M3 17h7
bolt M13 2L5 14h6l-1 8 8-12h-6z
drop M12 3q7 8 7 12a7 7 0 0 1-14 0q0-4 7-12z
rock M4 19l3-10 6-4 6 5 2 9zM7 9l5 4 7-3M12 13l-1 6
burst M12 2l2 6 6-3-3 6 5 3-6 1 1 6-5-4-5 4 1-6-6-1 5-3-3-6 6 3z
mix M9 4a5 5 0 1 0 .01 0M15 4a5 5 0 1 0 .01 0M12 10a5 5 0 1 0 .01 0
swirl M12 12q2-3 4 0t-4 5q-7 0-7-6t7-7q9 0 9 8
magnet M5 4v8a7 7 0 0 0 14 0V4h-4v8a3 3 0 0 1-6 0V4z
balls M8 7a5 5 0 1 0 .01 0M18 9a3 3 0 1 0 .01 0
eye M2 12q10-14 20 0q-10 14-20 0M12 9a3 3 0 1 0 .01 0
jump M5 21h14M12 17V4M7 9l5-5 5 5
jump2 M12 21V11M7 15l5-5 5 5M7 8l5-5 5 5
one M12 3a4 4 0 1 0 .01 0M4 21q0-9 8-9t8 9
two M8 5a3 3 0 1 0 .01 0M2 19q0-7 6-7t6 7M16 5a3 3 0 1 0 .01 0M16 12q6 0 6 7
heart M12 20Q2 13 4 7q4-5 8 1q4-6 8-1q2 6-8 13z
shield M12 3l8 3v6q0 6-8 9q-8-3-8-9V6z
slow M6 3h12M6 21h12M7 3q0 6 5 9q-5 3-5 9M17 3q0 6-5 9q5 3 5 9
waves M12 10a2 2 0 1 0 .01 0M7 7a7 7 0 0 0 0 10M17 7a7 7 0 0 1 0 10M4 4a11 11 0 0 0 0 16M20 4a11 11 0 0 1 0 16
crown M3 18h18l1-11-6 5-4-8-4 8-6-5z
tide M2 9q3-5 7 0t7 0 6-1M2 16q3-5 7 0t7 0 6-1
leaf M5 19Q3 5 20 4q0 17-15 15zM5 19l8-8
moon M14 3a9 9 0 1 0 7 13a9 9 0 0 1-7-13z
spin M20 12a8 8 0 1 1-3-6M17 2v4h-4
exec M9 2h6M12 2v5M6 7h12M9 7l3 15 3-15
wing M3 19Q4 6 21 4Q20 9 15 10Q17 13 11 14Q11 18 3 19z
boot M8 3v10l-3 4v3h14q0-5-6-6V3z
land M12 3v11M7 9l5 5 5-5M3 20h18M5 17l-2 3M19 17l2 3
stars M12 2l2 6h6l-5 4 2 6-5-4-5 4 2-6-5-4h6z
plus M12 4v16M4 12h16
q M8 8a4 4 0 1 1 5 4q-1 1-1 3M12 19v.5
"""

static var _textures := {}


## White symbol as a texture (drawn once, tinted by whoever uses it).
static func icon(name: String) -> Texture2D:
	if _textures.is_empty():
		for line in ICONS.strip_edges().split("\n"):
			var cut := line.find(" ")
			var image := Image.new()
			image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24'><path d='%s' fill='none' stroke='#fff' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'/></svg>" % line.substr(cut + 1), 3.0)
			image.generate_mipmaps()
			_textures[line.left(cut)] = ImageTexture.create_from_image(image)
	return _textures.get(name)
