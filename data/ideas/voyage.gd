extends MapBuilder
## Stage 17, "Die Überfahrt": ships that sail through the rift. While a crew is
## fought on one deck the next ship comes alongside, and over one goes.


func lay() -> void:
	turns = false
	begin(520.0)
	var from := x - 60.0
	x += 130.0
	var ships := int(ceilf(n / 2.0))
	var w := 0
	for i in ships:
		var both := w + 1 < n
		_airship(i, w, both)
		w += 2 if both else 1
		x += 150.0
	pool(from, x, y + 420.0, "void", 420.0)
	place("voyage", from + 60.0, x, y, {"after": 0, "until": n})
	_flat(300.0, "walk")
	end_right()


## A big ship: a wave on deck, and one below in the hold if there are `both`.
func _airship(i: int, w: int, both: bool) -> void:
	var a := x
	var wide: float = [1560.0, 1700.0, 1480.0][i % 3]
	var low := y + 330.0
	var b := a + wide
	var decks := []
	if both:
		# Two hatches lead down into the hold and up again.
		ground_at(a, a + 60.0, y, {"own": true, "look": "airship", "ship": i, "thick": 390.0})
		ground_at(a + 60.0, b - 330.0, y, {"own": true, "look": "airship", "ship": i, "thick": 40.0})
		ground_at(b - 60.0, b, y, {"own": true, "look": "airship", "ship": i, "thick": 390.0})
		ground_at(a + 60.0, b - 60.0, low, {"own": true, "look": "airship", "ship": i, "thick": 60.0})
	else:
		ground_at(a, b, y, {"own": true, "look": "airship", "ship": i, "thick": 60.0})
	mark(a + 50.0, y)
	var c := a + (wide - 330.0 * float(both)) * 0.5
	arena(c, y, minf(600.0, c - a - 30.0), {"bare": true})
	mark(c, y)
	# Castles, a yard, the crow's nest
	decks.append(Rect2(a + 30.0, y - 135.0, 280.0, 24.0))
	decks.append(Rect2(c - 130.0, y - 150.0, 260.0, 24.0))
	decks.append(Rect2(c - 230.0, y - 285.0, 170.0, 24.0))
	decks.append(Rect2(c + 70.0, y - 285.0, 170.0, 24.0))
	decks.append(Rect2(c - 65.0, y - 415.0, 130.0, 24.0))
	if i % 2 == 0:
		shard(c, y - 480.0)
	if both:
		mark(b - 360.0, y)
		decks.append(Rect2(b - 330.0, y + 215.0, 120.0, 24.0))
		decks.append(Rect2(b - 190.0, y + 110.0, 125.0, 24.0))
		decks.append(Rect2(b - 190.0, y, 130.0, 24.0))
		mark(b - 270.0, y + 215.0)
		mark(b - 340.0, low)
		var m := a + wide * 0.5 - 60.0
		arena(m, low, wide * 0.5 - 170.0, {"bare": true})
		mark(m, low)
		mark(b - 340.0, low)
		mark(b - 270.0, y + 215.0)
		mark(b - 127.0, y + 110.0)
		mark(b - 125.0, y)
		decks.append(Rect2(a + 230.0, low - 140.0, 230.0, 24.0))
		decks.append(Rect2(a + 640.0, low - 140.0, 230.0, 24.0))
		if i == 0:
			stash(a + 130.0, low)
	mark(b - 50.0, y)
	place("airship", a, b, y, {"ship": i, "from_wave": w, "decks": decks, "hold": both, "h": 330.0, "style": i % 3})
	x = b
