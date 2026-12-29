extends MapBuilder
## Stage 4, "Tempel der Türen": one hall, a door for every wave, and nobody
## says in which order. When every seal is lit, the last door opens.

const HALL := 560.0


func lay() -> void:
	must = true
	free_order = true
	door_out = true
	turns = false
	var doors := n + 1
	var w := 420.0 + 230.0 * doors
	w = maxf(w, 1350.0)
	var a := x
	ground_at(a, a + w, y, {"skin": "stone"})
	_shell(a, w, HALL, y, "temple")
	mark(a + 140.0, y)
	var gap := (w - 420.0) / doors
	var hub := []
	for i in doors:
		hub.append(Vector2(a + 330.0 + gap * i, y))
	leave = hub[n]
	place("seals", a, a + w, y, {"h": HALL, "count": n, "base": 0, "after": 0})
	for k in 2:
		plat(a + w * (0.3 + 0.4 * k) - 120.0, y - 290.0, 240.0)
	var at := a + w + 900.0
	for i in n:
		mark(hub[i].x, y)
		var kind: int = i if story else rng.randi() % 6
		at = _chamber(i, kind % 6, at, hub[i]) + 900.0
		mark(hub[i].x, y)
	mark(hub[n].x, y)


## Rock around a room and the picture inside.
func _shell(a: float, w: float, h: float, gy: float, style: String) -> void:
	room(a, gy - h, a + w, gy, style)
	block(a - 420.0, gy - h - 420.0, a, gy + 900.0)
	block(a + w, gy - h - 420.0, a + w + 420.0, gy + 900.0)
	block(a, gy - h - 420.0, a + w, gy - h)
	view(a - 60.0, gy - h - 60.0, a + w + 60.0, gy + 110.0)


func _chamber(i: int, kind: int, a: float, back: Vector2) -> float:
	var half: float = [600.0, 520.0, 640.0, 680.0, 560.0, 640.0][kind]
	var h: float = [430.0, 900.0, 480.0, 560.0, 620.0, 520.0][kind]
	var w := half * 2.0 + 240.0
	var gy := y
	var style: String = ["temple", "cave", "temple", "cave", "dojo", "throne"][kind]
	_shell(a, w, h, gy, style)
	var door := Vector2(a + 110.0, gy)
	var c := a + w * 0.5 + 60.0
	match kind:
		0:   # low, with a gallery
			ground_at(a, a + w, gy, {"skin": "stone"})
			fill("storey", c - half + 100.0, c + half - 120.0, gy)
		1:   # a well: narrow and tall
			ground_at(a, a + w, gy)
			for k in 6:
				plat(c - 420.0 + (330.0 if k % 2 == 1 else 0.0) + 90.0 * float(k % 3), gy - 128.0 * (k + 1), 240.0, "plat" if k < 2 else "stone")
			shard(c, gy - 128.0 * 6.0 - 60.0)
		2:   # dark
			ground_at(a, a + w, gy, {"skin": "stone"})
			zones.append({"kind": "dark", "x0": a - 200.0, "x1": a + w + 200.0, "y": gy})
			fill("scatter", c - half + 100.0, c + half - 100.0, gy)
		3:   # stones in a pond
			var p := 170.0
			ground_at(a, c - 330.0, gy)
			ground_at(c - 330.0 + p, c + 330.0 - p, gy)
			ground_at(c + 330.0, a + w, gy)
			pool(c - 330.0, c - 330.0 + p, gy + 70.0, "water", 240.0)
			pool(c + 330.0 - p, c + 330.0, gy + 70.0, "water", 240.0)
			fill("scatter", c - half + 60.0, c + half - 60.0, gy)
		4:   # a training hall with beams
			ground_at(a, a + w, gy, {"skin": "boards"})
			plat(c - 430.0, gy - 140.0, 220.0, "plank")
			plat(c + 210.0, gy - 140.0, 220.0, "plank")
			plat(c - 330.0, gy - 270.0, 660.0, "plank")
			object("log", c - 60.0, gy)
		5:   # steps up to an altar
			ground_at(a, c - 360.0, gy, {"skin": "stone"})
			ground_at(c - 360.0, c - 200.0, gy - 64.0, {"skin": "stone"})
			ground_at(c - 200.0, c + 200.0, gy - 128.0, {"skin": "stone"})
			ground_at(c + 200.0, c + 360.0, gy - 64.0, {"skin": "stone"})
			ground_at(c + 360.0, a + w, gy, {"skin": "stone"})
			plat(c - 130.0, gy - 270.0, 260.0)
	arena(c, gy - (64.0 if kind == 5 else 0.0), half, {} if kind in [0, 3] else {"bare": true})
	portal(back, door + Vector2(120.0, 0.0), 0, {"arena": i})
	portal(door, back + Vector2(-90.0, 0.0))
	mark(door.x, gy)
	mark(door.x + 120.0, gy)
	if kind == 5:
		mark(c - 420.0, gy)
		mark(c - 280.0, gy - 64.0)
	elif kind == 3:
		mark(c - 380.0, gy)
		mark(c - 100.0, gy)
	mark(c, gy - (128.0 if kind == 5 else 0.0))
	if kind == 5:
		mark(c - 280.0, gy - 64.0)
		mark(c - 420.0, gy)
	elif kind == 3:
		mark(c - 100.0, gy)
		mark(c - 380.0, gy)
	mark(door.x + 120.0, gy)
	mark(door.x, gy)
	if i == n - 1 or i == 0:
		stash(a + w - 75.0, gy)
	return a + w
