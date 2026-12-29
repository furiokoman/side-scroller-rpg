extends MapBuilder
## Stage 3, "Der Sturm auf die Feste": the way leads up, terrace over terrace,
## back and forth, through one barred gate after the other.

const RISE := 560.0
const W := 1900.0


func lay() -> void:
	must = true
	var a := x
	var base := y
	var end_right_side := n % 2 == 1
	for i in n:
		var fy := base - RISE * i
		var right := i % 2 == 0          # one walks to the right here
		var last := i == n - 1
		# The floor stops where the ladder from below comes up.
		var x0 := a
		var x1 := a + W
		if i > 0:
			if right:
				x0 = a + 330.0
			else:
				x1 = a + W - 330.0
		ground_at(x0, x1, fy, {} if i == 0 else {"thick": 90.0, "skin": "brick"})
		var way := 1.0 if right else -1.0
		var from := x0 if right else x1
		mark(from + way * 100.0, fy)
		if i == 0:
			mark(from + way * 330.0, fy)
		var c := from + way * (900.0 if i == 0 else 610.0)
		arena(c, fy, 540.0 if i > 0 else 600.0)
		mark(c, fy)
		fill(["stairs", "storey", "stack", "scatter"][(i + (0 if story else rng.randi() % 4)) % 4], c - 410.0, c + 410.0, fy)
		var far := a + W if right else a
		gate(far - way * 370.0 - (0.0 if right else 36.0), fy, 230.0, i + 1, {"look": "iron"})
		if not last:
			block(minf(far - way * 420.0, far - way * 300.0), fy - RISE + 90.0, maxf(far - way * 420.0, far - way * 300.0), fy - 230.0, "brick")
			mark(far - way * 440.0, fy)
			mark(far - way * 160.0, fy)
			var la := far - way * 300.0 if right else far + 20.0
			climb_ledges(la, la + 280.0, fy, fy - RISE, "ledge")
		else:
			mark(far - way * 440.0, fy)
			mark(far - way * 100.0, fy)
		if i % 2 == 1 or i == 2:
			place("boulders", a, a + W, fy, {"after": i, "until": i + 1, "dir": -int(way), "from": Vector2(far - way * 460.0, fy)})
	# The mountain on both sides; on the last terrace one side is open.
	var top := base - RISE * (n - 1)
	block(a - 120.0, top - (0.0 if not end_right_side else 900.0), a, base + 200.0, "brick")
	block(a + W, top - (0.0 if end_right_side else 900.0), a + W + 120.0, base + 200.0, "brick")
	stash(a + 60.0 if n > 1 else a + 130.0, base)
	shard(a + W * 0.5, top - 470.0)
	y = top
	out_dir = 1 if end_right_side else -1
	x = a + W if end_right_side else a
	if closing:
		leave = Vector2(x, y)
	else:
		var e := x + out_dir * 460.0
		ground_at(minf(x, e), maxf(x, e), y)
		mark(x + out_dir * 200.0, y)
		leave = Vector2(x + out_dir * 280.0, y)
		cap(minf(e, e + out_dir * 200.0), maxf(e, e + out_dir * 200.0), y)
