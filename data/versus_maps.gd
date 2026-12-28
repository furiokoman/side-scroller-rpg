class_name VersusMaps
## The nine maps of the versus mode, built by hand. All of them are the same on
## the left and on the right, so no team has the better side.
##
## layout() gives the same plain data as the map generator (data/map_gen.gd),
## and on top of it:
##   spawns  [Vector2] from left to right; a team gets its half of them
##   fires   [Vector2] five watchfires (medium and large maps)
##   extras  [{kind, ...}] what the map does on its own (scripts/versus/arena.gd)
##   ceiling how far above the ground one can fly

const SIZES := {
	"small": {"name": "Klein", "players": "2 bis 4"},
	"medium": {"name": "Mittel", "players": "4 bis 8"},
	"large": {"name": "Groß", "players": "8 bis 12"},
}
## stage: the story stage whose region, light and music it borrows.
const MAPS := {
	"square": {"name": "Dorfplatz", "size": "small", "stage": 1, "desc": "Zwei Dächer, die unter dir wegbrechen"},
	"storm": {"name": "Sturmdeck", "size": "small", "stage": 2, "desc": "Brecher spülen alle weg, die unten stehen"},
	"throne": {"name": "Throntreppe", "size": "small", "stage": 3, "desc": "Wer oben steht, füllt den Overdrive schneller"},
	"mirrors": {"name": "Spiegelsaal", "size": "medium", "stage": 13, "desc": "Schlag einen Spiegel, und er wirft einen Lichtstrahl"},
	"doors": {"name": "Tempel der Türen", "size": "medium", "stage": 4, "desc": "Türen führen jede Minute woandershin"},
	"fleet": {"name": "Sinkende Flotte", "size": "medium", "stage": 7, "desc": "Drei Schiffe, eins davon sinkt immer wieder"},
	"bells": {"name": "Glockenstadt", "size": "large", "stage": 6, "desc": "Gassen und Dächer, eine Glocke betäubt alle in der Nähe"},
	"tree": {"name": "Riesenbaum", "size": "large", "stage": 14, "desc": "Pilze schleudern dich in die Krone"},
	"sky": {"name": "Zerbrochener Himmel", "size": "large", "stage": 5, "desc": "Inseln, Wind und Risse, die den Rand verbinden"},
}

const THICK := 20.0


static func layout(id: String) -> Dictionary:
	var m := {"layered": true, "versus": id, "ground": [], "platforms": [], "kinds": [], "groups": {}, "pieces": [], "arenas": [], "waves": [],
		"free": [], "path": [], "rooms": [], "blocks": [], "solids": [], "views": [], "areas": [], "pools": [], "shards": [], "movers": [],
		"zones": [], "objects": [], "places": [], "forks": [], "mechanic": "", "boss_at": INF, "bottom": 700.0, "ceiling": -900.0,
		"spawns": [], "fires": [], "extras": []}
	match id:
		"square":
			_square(m)
		"storm":
			_storm(m)
		"throne":
			_throne(m)
		"mirrors":
			_mirrors(m)
		"doors":
			_doors(m)
		"fleet":
			_fleet(m)
		"bells":
			_bells(m)
		"tree":
			_tree(m)
		_:
			_sky(m)
	m.spawns.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	m["start"] = m.spawns[0]
	# Where the player is put back after a fall.
	m.path = m.spawns.duplicate()
	return m


# -- building blocks, everything twice: here and on the other side -----------------

## Ground from x0 to the same distance from the right edge.
static func _floor(m: Dictionary, x0: float, y := 0.0) -> void:
	m.ground.append({"x0": x0, "x1": m.length - x0, "y": y})


static func _ground(m: Dictionary, x0: float, x1: float, y := 0.0) -> void:
	m.ground.append({"x0": x0, "x1": x1, "y": y})
	m.ground.append({"x0": m.length - x1, "x1": m.length - x0, "y": y})


## A platform, x = its middle. In the middle of the map there is only one.
static func _plat(m: Dictionary, x: float, y: float, w: float, kind := "plat") -> void:
	for c: float in ([x] if absf(x - m.length * 0.5) < 1.0 else [x, m.length - x]):
		m.platforms.append(Rect2(c - w * 0.5, y, w, THICK))
		m.kinds.append(kind)


static func _spawn(m: Dictionary, x: float, y := 0.0) -> void:
	m.spawns.append(Vector2(x, y))
	m.spawns.append(Vector2(m.length - x, y))


static func _object(m: Dictionary, kind: String, look: String, x: float, y := 0.0) -> void:
	for c: float in ([x] if absf(x - m.length * 0.5) < 1.0 else [x, m.length - x]):
		m.objects.append({"kind": kind, "look": look, "x": c, "y": y})


## Five fires: one in the middle, two on each side.
static func _fires(m: Dictionary, middle: Vector2, near: Vector2, far: Vector2) -> void:
	m.fires = [far, near, middle, Vector2(m.length - near.x, near.y), Vector2(m.length - far.x, far.y)]


static func _pool(m: Dictionary, x0: float, x1: float, look: String, y := 130.0) -> void:
	m.pools.append({"x0": x0, "x1": x1, "y": y, "look": look, "fall": y + 260.0})


# -- small ---------------------------------------------------------------------------

static func _square(m: Dictionary) -> void:
	m.length = 1400.0
	m.ceiling = -640.0
	_floor(m, 0.0)
	_plat(m, 380.0, -122.0, 260.0)
	_plat(m, 380.0, -244.0, 220.0, "crumble")
	_plat(m, 700.0, -200.0, 180.0, "plank")
	_object(m, "bell", "", 700.0)
	_spawn(m, 180.0)
	_spawn(m, 520.0)


static func _storm(m: Dictionary) -> void:
	m.length = 1440.0
	m.ceiling = -660.0
	_floor(m, 120.0)
	_pool(m, 0.0, 120.0, "water")
	_pool(m, m.length - 120.0, m.length, "water")
	_plat(m, 340.0, -120.0, 230.0, "deck")
	_plat(m, 720.0, -150.0, 170.0, "deck")
	_plat(m, 530.0, -262.0, 150.0, "deck")
	m.extras.append({"kind": "breakers", "top": -70.0, "every": 13.0})
	_spawn(m, 240.0)
	_spawn(m, 560.0)


static func _throne(m: Dictionary) -> void:
	m.length = 1480.0
	m.ceiling = -780.0
	_ground(m, 0.0, 330.0)
	_ground(m, 330.0, 500.0, -96.0)
	_ground(m, 500.0, 640.0, -192.0)
	_floor(m, 640.0, -288.0)
	_plat(m, 180.0, -210.0, 180.0)
	_plat(m, 420.0, -330.0, 140.0, "stone")
	m.extras.append({"kind": "throne", "x0": 640.0, "x1": 840.0, "y": -288.0})
	_spawn(m, 130.0)
	_spawn(m, 410.0, -96.0)


# -- medium ----------------------------------------------------------------------------

static func _mirrors(m: Dictionary) -> void:
	m.length = 4200.0
	m.ceiling = -1000.0
	_ground(m, 0.0, 900.0)
	_ground(m, 900.0, 1500.0, -110.0)
	_floor(m, 1500.0)
	for x: float in [420.0, 1200.0, 1750.0]:
		_object(m, "mirror", "", x, -110.0 if x == 1200.0 else 0.0)
	_object(m, "mirror", "", 2100.0)
	_plat(m, 240.0, -122.0, 260.0)
	_plat(m, 640.0, -160.0, 280.0)
	_plat(m, 440.0, -284.0, 220.0)
	_plat(m, 1020.0, -236.0, 230.0)
	_plat(m, 1380.0, -236.0, 230.0)
	_plat(m, 1200.0, -358.0, 260.0)
	_plat(m, 1760.0, -170.0, 260.0)
	_plat(m, 2100.0, -260.0, 320.0)
	_plat(m, 1900.0, -380.0, 160.0, "stone")
	_plat(m, 800.0, -400.0, 180.0, "stone")
	for x: float in [160.0, 560.0, 1000.0, 1900.0]:
		_spawn(m, x, -110.0 if x == 1000.0 else 0.0)
	_fires(m, Vector2(2100, -260), Vector2(1200, -358), Vector2(320, 0))


static func _doors(m: Dictionary) -> void:
	m.length = 4000.0
	m.ceiling = -1100.0
	_floor(m, 0.0)
	# Three storeys, open at the sides.
	for x: float in [300.0, 900.0, 1500.0]:
		_plat(m, x, -125.0, 210.0, "branch")
	for x: float in [600.0, 1200.0]:
		_plat(m, x, -245.0, 300.0)
	_plat(m, 2000.0, -190.0, 340.0)
	for x: float in [320.0, 900.0, 1520.0]:
		_plat(m, x, -368.0, 260.0)
	_plat(m, 2000.0, -430.0, 280.0)
	_plat(m, 1200.0, -490.0, 200.0, "branch")
	m.extras.append({"kind": "doors", "every": 60.0, "at": [Vector2(130, 0), Vector2(1200, -245), Vector2(900, -368),
		Vector2(m.length - 900, -368), Vector2(m.length - 1200, -245), Vector2(m.length - 130, 0), Vector2(2000, 0), Vector2(2000, -430)]})
	_object(m, "fruit", "fruit", 760.0)
	_object(m, "fruit", "fruit", 1650.0)
	for x: float in [240.0, 560.0, 1050.0, 1800.0]:
		_spawn(m, x)
	_fires(m, Vector2(2000, -190), Vector2(1200, 0), Vector2(320, -368))


static func _fleet(m: Dictionary) -> void:
	m.length = 4300.0
	m.ceiling = -1000.0
	_pool(m, 0.0, m.length, "water", 150.0)
	# Three ships; the arena lets one after the other go down and come up again.
	var decks := [[150.0, 1300.0], [1550.0, 2750.0], [3000.0, 4150.0]]
	for i in decks.size():
		var a: float = decks[i][0]
		var b: float = decks[i][1]
		m.extras.append({"kind": "ship", "no": i, "x0": a, "x1": b, "y": 0.0})
		m.ground.append({"x0": a, "x1": b, "y": 0.0, "own": true})
		var c := (a + b) * 0.5
		for p: Array in [[-330.0, -125.0, 220.0], [330.0, -125.0, 220.0], [0.0, -230.0, 260.0], [-210.0, -350.0, 140.0], [210.0, -350.0, 140.0]]:
			m.extras.append({"kind": "mast", "no": i, "rect": Rect2(c + p[0] - p[2] * 0.5, p[1], p[2], THICK)})
	# Between the ships: rafts that always float.
	_plat(m, 1425.0, -40.0, 130.0, "plank")
	for x: float in [300.0, 700.0, 1150.0, 1800.0]:
		_spawn(m, x)
	_fires(m, Vector2(2150, 0), Vector2(1425, -40), Vector2(500, 0))


# -- large -------------------------------------------------------------------------------

static func _bells(m: Dictionary) -> void:
	m.length = 8000.0
	m.ceiling = -1200.0
	_ground(m, 0.0, 1500.0)
	_ground(m, 1500.0, 2150.0, -115.0)
	_ground(m, 2150.0, 3200.0)
	_floor(m, 3200.0, 110.0)
	# Houses with two or three roofs; the highest ones break.
	for h: Array in [[380.0, 0.0, 300.0, 2], [820.0, 0.0, 260.0, 3], [1260.0, 0.0, 280.0, 2], [1820.0, -115.0, 320.0, 3], [2420.0, 0.0, 280.0, 2], [2900.0, 0.0, 300.0, 3], [3480.0, 110.0, 280.0, 2]]:
		for k in int(h[3]):
			_plat(m, h[0], float(h[1]) - 124.0 * (k + 1), float(h[2]) - 36.0 * k, "crumble" if k == 2 else "plat")
	for x: float in [600.0, 1040.0, 2660.0, 3180.0]:
		_plat(m, x, -270.0, 110.0, "plank")
	_plat(m, 4000.0, -20.0, 300.0)
	_plat(m, 4000.0, -144.0, 240.0)
	for x: float in [1530.0, 4000.0]:
		_object(m, "bell", "", x + (100.0 if x < 2000.0 else 0.0), -115.0 if x < 2000.0 else 110.0)
	for x: float in [600.0, 2660.0, 3700.0]:
		_object(m, "fruit", "pot", x, 110.0 if x > 3200.0 else 0.0)
	for x: float in [160.0, 640.0, 1100.0, 1900.0, 2700.0, 3400.0]:
		_spawn(m, x, -115.0 if x == 1900.0 else 110.0 if x == 3400.0 else 0.0)
	_fires(m, Vector2(4000, -20), Vector2(2300, 0), Vector2(1040, 0))


static func _tree(m: Dictionary) -> void:
	m.length = 7600.0
	m.ceiling = -1700.0
	_ground(m, 0.0, 1300.0)
	_ground(m, 1300.0, 2000.0, 100.0)
	_ground(m, 2000.0, 2900.0)
	_floor(m, 2900.0, -100.0)
	for p: Array in [[300.0, -125.0, 240.0], [620.0, -245.0, 260.0], [960.0, -130.0, 220.0], [1500.0, -25.0, 220.0], [1780.0, -145.0, 260.0], [2250.0, -125.0, 260.0],
			[2600.0, -245.0, 240.0], [2100.0, -370.0, 220.0], [1250.0, -365.0, 240.0], [820.0, -480.0, 220.0], [3050.0, -220.0, 240.0], [3400.0, -340.0, 260.0]]:
		_plat(m, p[0], p[1], p[2], "branch" if int(p[0]) % 2 == 0 and p[2] < 230.0 else "plat")
	# The crown.
	_plat(m, 3800.0, -460.0, 420.0, "branch")
	for p: Array in [[3440.0, -640.0, 300.0], [3000.0, -760.0, 320.0], [2500.0, -700.0, 260.0], [1950.0, -760.0, 260.0]]:
		_plat(m, p[0], p[1], p[2], "branch")
	_plat(m, 3800.0, -880.0, 460.0, "branch")
	for x: float in [480.0, 1650.0, 2450.0, 3250.0]:
		for c: float in [x, m.length - x]:
			m.extras.append({"kind": "mushroom", "at": Vector2(c, 100.0 if x == 1650.0 else -100.0 if x == 3250.0 else 0.0), "up": 1500.0 if x > 3000.0 else 1300.0})
	_object(m, "fruit", "fruit", 1100.0)
	_object(m, "fruit", "fruit", 2750.0)
	_object(m, "log", "", 3650.0, -100.0)
	for x: float in [160.0, 760.0, 1400.0, 2200.0, 2850.0, 3500.0]:
		_spawn(m, x, 100.0 if x == 1400.0 else -100.0 if x == 3500.0 else 0.0)
	_fires(m, Vector2(3800, -460), Vector2(2100, 0), Vector2(900, 0))


static func _sky(m: Dictionary) -> void:
	m.length = 8000.0
	m.ceiling = -1300.0
	_pool(m, 0.0, m.length, "void", 320.0)
	# Big islands to stand on, small ones between them.
	for g: Array in [[0.0, 620.0, 0.0], [980.0, 1700.0, -60.0], [2080.0, 2700.0, 40.0], [3050.0, 3620.0, -40.0]]:
		m.ground.append({"x0": g[0], "x1": g[1], "y": g[2], "thick": 90.0})
		m.ground.append({"x0": m.length - g[1], "x1": m.length - g[0], "y": g[2], "thick": 90.0})
	m.ground.append({"x0": 3850.0, "x1": 4150.0, "y": 30.0, "thick": 90.0})
	for p: Array in [[800.0, -30.0, 150.0], [1890.0, -10.0, 150.0], [2875.0, 0.0, 150.0], [3735.0, 0.0, 120.0], [300.0, -150.0, 200.0], [700.0, -260.0, 180.0], [1340.0, -210.0, 260.0],
			[1750.0, -330.0, 180.0], [2390.0, -110.0, 260.0], [2150.0, -230.0, 180.0], [2800.0, -300.0, 200.0], [3330.0, -190.0, 260.0], [3650.0, -310.0, 180.0], [1100.0, -390.0, 180.0]]:
		_plat(m, p[0], p[1], p[2], "island")
	_plat(m, 4000.0, -210.0, 280.0, "island")
	_plat(m, 4000.0, -430.0, 220.0, "island")
	_object(m, "crystal", "", 1500.0, -60.0)
	_object(m, "crystal", "", 3200.0, -40.0)
	_object(m, "fruit", "shard", 2500.0, 40.0)
	m.mechanic = "wind"
	m.extras.append({"kind": "rifts"})
	for x: float in [180.0, 480.0, 1150.0, 2300.0, 3150.0, 3500.0]:
		_spawn(m, x, {180.0: 0.0, 480.0: 0.0, 1150.0: -60.0, 2300.0: 40.0}.get(x, -40.0))
	_fires(m, Vector2(4000, 30), Vector2(2390, 40), Vector2(1340, -60))
