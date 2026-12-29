extends MapBuilder
## Stage 12, "Die Fahrt in die Tiefe": on a great lift down a flooded shaft.
## It stops at side caves, a wave there, and on it goes, deeper.


func lay() -> void:
	must = true
	turns = false
	begin(420.0)
	var gy := y
	var door := Vector2(x - 110.0, gy)
	mark(door.x, gy)
	cap(x, x + 200.0, gy)
	# The shaft: one platform, the walls rush past.
	var a := x + 1500.0
	var w := 1240.0
	var c := a + w * 0.5
	ground_at(a, a + w, gy, {"look": "lift", "own": true, "thick": 40.0})
	var walls := a - 190.0
	block(walls - 260.0, gy - 1400.0, walls, gy + 900.0, "stone")
	block(a + w + 190.0, gy - 1400.0, a + w + 450.0, gy + 900.0, "stone")
	portal(door, Vector2(a + 170.0, gy), 0, {"look": "door"})
	view(walls, gy - 760.0, a + w + 190.0, gy + 250.0)
	plat(a + 90.0, gy - 145.0, 240.0, "deck")
	plat(a + w - 330.0, gy - 145.0, 240.0, "deck")
	plat(c - 130.0, gy - 270.0, 260.0, "deck")
	place("lift", walls, a + w + 190.0, gy, {"after": 0, "until": n, "deck": Rect2(a, gy, w, 40.0)})
	mark(a + 170.0, gy)
	var cave := a + w + 1700.0
	for i in n:
		if i % 2 == 0:
			arena(c, gy, 590.0, {"bare": true, "late": i - 1} if i > 0 else {"bare": true})
			mark(c, gy)
			continue
		# A side cave: through the door, and back.
		var half: float = [600.0, 540.0, 660.0][(i / 2) % 3]
		var cw := half * 2.0 + 260.0
		var into := Vector2(a + w - 90.0 if i % 4 == 1 else a + 170.0, gy)
		var inside := Vector2(cave + 100.0, gy)
		ground_at(cave, cave + cw, gy)
		var style: String = ["cave", "hold", "temple"][(i / 2) % 3]
		var h: float = [520.0, 420.0, 640.0][(i / 2) % 3]
		room(cave, gy - h, cave + cw, gy, style)
		block(cave - 300.0, gy - h - 300.0, cave, gy + 900.0)
		block(cave + cw, gy - h - 300.0, cave + cw + 300.0, gy + 900.0)
		block(cave, gy - h - 300.0, cave + cw, gy - h)
		view(cave - 60.0, gy - h - 60.0, cave + cw + 60.0, gy + 110.0)
		var m := cave + cw * 0.5 + 50.0
		arena(m, gy, half)
		fill(["scatter", "storey", "stack"][(i / 2) % 3], m - half + 130.0, m + half - 80.0, gy)
		portal(into, inside + Vector2(110.0, 0.0), i, {"until": i + 1})
		portal(inside, into + Vector2(130.0 if into.x < c else -130.0, 0.0), 0)
		mark(into.x, gy)
		mark(inside.x + 110.0, gy)
		mark(m, gy)
		mark(inside.x + 110.0, gy)
		mark(inside.x, gy)
		mark(into.x, gy)
		if i == 1:
			stash(cave + cw - 70.0, gy)
		shard(m, gy - h + 70.0)
		cave += cw + 1500.0
	mark(c, gy)
	leave = Vector2(a + w - 90.0, gy)
	mark(leave.x, gy)
	door_out = true
	if n == 1:
		stash(c - 480.0, gy)
