extends MapBuilder
## Stage 2, "Die sinkende Flotte": from ship to ship over open water. Every
## ship is built differently, and once a wave is won it begins to sink.


func lay() -> void:
	weather = "tide"
	begin(560.0)
	var from := x
	for i in n:
		_water(i)
		match (i + (0 if story else rng.randi() % 3)) % 4:
			0: _cog(i)
			1: _galley(i)
			2:
				if story and i == 2:
					_ship()
					x -= 220.0   # no pier behind it
					ground.pop_back()
					pieces.pop_back()
					path.resize(path.size() - 2)
				else:
					_wreck(i)
			3: _raft(i)
	_water(n)
	pool(from, x, y + 70.0, "water", 420.0)
	_flat(240.0, "walk")
	end_right()


## Open water with something to jump on.
func _water(i: int) -> void:
	var w := 330.0
	match i % 3:
		0:
			plat(x + 105.0, y + 6.0, 120.0, "plank")
			mark(x + 165.0, y + 6.0)
		1:
			w = 520.0
			movers.append({"rect": Rect2(x + 40.0, y, 150.0, 22.0), "travel": Vector2(w - 230.0, 0.0), "period": 5.5, "phase": 0.0})
			mark(x + 115.0, y)
			mark(x + 260.0, y)
			mark(x + w - 115.0, y)
		2:
			w = 470.0
			plat(x + 80.0, y + 10.0, 110.0, "plank")
			plat(x + 285.0, y - 40.0, 110.0, "plank")
			mark(x + 135.0, y + 10.0)
			mark(x + 340.0, y - 40.0)
			object("vine", x + 235.0, y, "rope")   # torn off some mast
	x += w


## One deck, a castle at both ends, a tall mast.
func _cog(i: int) -> void:
	var a := x
	var w := 1400.0
	_deck(a, w, i, "cog", [[24.0, 132.0, 290.0], [w - 314.0, 132.0, 290.0], [600.0, 150.0, 200.0], [540.0, 280.0, 130.0], [730.0, 400.0, 130.0]])
	shard(a + 795.0, y - 460.0)


## Low and wide, with a second deck over its whole length.
func _galley(i: int) -> void:
	var a := x
	var w := 1520.0
	# The hold: down the hatch, fight between the ribs, out at the bow.
	var low := y + 330.0
	ground_at(a, a + w, low, {"skin": "boards", "thick": 60.0})
	ground_at(a, a + 60.0, y, {"skin": "boards", "thick": 390.0})
	ground_at(a + 320.0, a + w - 320.0, y, {"skin": "boards", "thick": 46.0})
	ground_at(a + w - 60.0, a + w, y, {"skin": "boards", "thick": 390.0})
	room(a + 40.0, y, a + w - 40.0, low, "hold")
	plat(a + 180.0, y + 110.0, 130.0, "plank")
	plat(a + 70.0, y + 220.0, 130.0, "plank")
	mark(a + 40.0, y)
	mark(a + 245.0, y + 110.0)
	mark(a + 135.0, y + 220.0)
	mark(a + 330.0, low)
	arena(a + w * 0.5, low, 600.0, {"bare": true})
	mark(a + w * 0.5, low)
	mark(a + w - 330.0, low)
	plat(a + w - 200.0, y + 220.0, 130.0, "plank")
	plat(a + w - 310.0, y + 110.0, 130.0, "plank")
	mark(a + w - 135.0, y + 220.0)
	mark(a + w - 245.0, y + 110.0)
	mark(a + w - 40.0, y)
	plat(a + 470.0, low - 140.0, 220.0, "plank")
	plat(a + w - 690.0, low - 140.0, 220.0, "plank")
	stash(a + w * 0.5 + 40.0, y)
	place("ship", a, a + w, y, {"after": i + 1, "style": "galley", "decks": [], "h": 330.0})
	x = a + w


## Broken in two, the halves lie at different heights.
func _wreck(i: int) -> void:
	var a := x
	ground_at(a, a + 640.0, y - 60.0, {"skin": "boards", "thick": 80.0})
	ground_at(a + 640.0, a + 1360.0, y + 20.0, {"skin": "boards", "thick": 80.0})
	mark(a + 60.0, y - 60.0)
	arena(a + 680.0, y - 10.0, 620.0)
	mark(a + 680.0, y + 20.0)
	mark(a + 1300.0, y + 20.0)
	fill("scatter", a + 120.0, a + 620.0, y - 60.0)
	fill("scatter", a + 700.0, a + 1240.0, y + 20.0)
	place("ship", a, a + 1360.0, y, {"after": i + 1, "style": "wreck", "decks": [], "h": 80.0})
	x = a + 1360.0


## No ship at all: what is left of one, held together by ropes.
func _raft(i: int) -> void:
	var w := 1240.0
	_deck(x, w, i, "raft", [[120.0, 138.0, 240.0], [500.0, 150.0, 240.0], [880.0, 138.0, 240.0]])


func _deck(a: float, w: float, i: int, style: String, decks: Array) -> void:
	ground_at(a, a + w, y, {"look": "ship", "own": true, "thick": 60.0})
	mark(a + 60.0, y)
	arena(a + w * 0.5, y, minf(w * 0.5 - 30.0, 680.0), {"bare": true})
	mark(a + w * 0.5, y)
	mark(a + w - 60.0, y)
	var boxes := []
	for d: Array in decks:
		boxes.append(Rect2(a + d[0], y - d[1], d[2], 24.0))
	place("ship", a, a + w, y, {"after": i + 1, "style": style, "decks": boxes, "h": 60.0})
	x = a + w
