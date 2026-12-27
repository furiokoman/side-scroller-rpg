extends MapBuilder
## Stage 9, "Die schwarze Nacht": down through a pitch-dark thicket in long
## turns. Lamps have to be struck to light; when all lamps of a floor burn, its
## gate opens. Whatever fights in their light is slow.

const DROP := 540.0
const W := 1950.0


func lay() -> void:
	begin(420.0)
	var a := x
	var base := y
	for i in n:
		var fy := base + DROP * i
		var right := i % 2 == 0
		var way := 1.0 if right else -1.0
		var from := a if right else a + W
		var far := a + W if right else a
		var last := i == n - 1
		var hole := 0.0 if last else 230.0
		ground_at(minf(from, far - way * hole), maxf(from, far - way * hole), fy, {} if last else {"thick": 90.0})
		if i > 0:
			mark(from + way * 115.0, fy)
		var c := from + way * 860.0
		arena(c, fy, 580.0, {"bare": true})
		mark(from + way * 330.0, fy)
		mark(c, fy)
		fill(["scatter", "storey", "stairs"][(i + (0 if story else rng.randi() % 3)) % 3], c - 420.0, c + 420.0, fy)
		# The first lamp stands where one comes in, the others among the enemies.
		object("lamp", from + way * 260.0, fy, str(i))
		object("lamp", c - way * 40.0, fy, str(i))
		object("lamp", c + way * 500.0, fy, str(i))
		var gx := far - way * 390.0
		gate(minf(gx, gx + way * 36.0), fy, 220.0, 0, {"look": "wood", "lock": "lamps_%d" % i})
		block(minf(gx - way * 20.0, gx + way * 60.0), fy - DROP + (90.0 if i > 0 else -200.0), maxf(gx - way * 20.0, gx + way * 60.0), fy - 220.0)
		mark(gx - way * 60.0, fy)
		if last:
			mark(far - way * 100.0, fy)
		else:
			mark(far - way * 260.0, fy)
	var low := base + DROP * (n - 1)
	var right_out := n % 2 == 1
	if not right_out:
		# The rock behind the start ends above the way out.
		solids[0].size.y = low - 330.0 - solids[0].position.y
		blocks[0].rect = solids[0]
	# Undergrowth on both sides, open where one goes on.
	if n > 1:
		block(a - 90.0, base + 1.0, a, low - (0.0 if right_out else 330.0))
	block(a + W, base - 900.0, a + W + 90.0, low - (330.0 if right_out else 0.0))
	zones.append({"kind": "dark", "x0": a - 300.0, "x1": a + W + 300.0, "y": low, "top": base - 900.0})
	stash(a + W - 70.0 if n > 1 else a + W * 0.5 + 220.0, low if not right_out or n == 1 else base + DROP)
	y = low
	out_dir = 1 if right_out else -1
	x = a + W if right_out else a
	var e := x + out_dir * (560.0 if not closing else 200.0)
	ground_at(minf(x, e), maxf(x, e), y)
	mark(x + out_dir * 120.0, y)
	if closing:
		leave = Vector2(e, y)
	else:
		leave = Vector2(x + out_dir * 330.0, y)
		mark(leave.x, y)
		cap(minf(e, e + out_dir * 200.0), maxf(e, e + out_dir * 200.0), y)
