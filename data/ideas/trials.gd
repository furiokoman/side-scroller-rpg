extends MapBuilder
## Stage 11, "Die Prüfungen": a pagoda of the masters. Every storey is a hall
## with its own trial, and the door to the next one opens for whoever passes.

const KINDS := ["air", "circle", "combo", "calm", "thunder", "swift"]
const UP := 760.0


func lay() -> void:
	must = true
	turns = false
	begin(520.0)
	place("pagoda", x, x + 1700.0, y, {"floors": n, "up": UP, "extra": 0.0})
	_flat(300.0, "bare")
	var door := Vector2(x + 60.0, y)
	mark(door.x, y)
	_flat(160.0, "bare")
	cap(x, x + 220.0, y)
	var a := x + 1500.0
	var base := y
	for i in n:
		var kind: String = KINDS[(i if story else rng.randi()) % KINDS.size()]
		var w := 1560.0 - 60.0 * float(i % 3)
		var h: float = [470.0, 560.0, 500.0][i % 3]
		var gy := base - UP * i
		var skin := "boards" if i % 2 == 0 else "stone"
		ground_at(a, a + w, gy, {"skin": skin, "thick": 80.0})
		room(a, gy - h, a + w, gy, "dojo" if i % 2 == 0 else "temple")
		block(a - 60.0, gy - h - 60.0, a, gy + 80.0, "wood")
		block(a + w, gy - h - 60.0, a + w + 60.0, gy + 80.0, "wood")
		block(a, gy - UP + 80.0 if i < n - 1 else gy - h - 400.0, a + w, gy - h, "wood")
		view(a - 60.0, gy - h - 60.0, a + w + 60.0, gy + 100.0)
		var from_left := i % 2 == 0
		var inside := Vector2(a + 110.0 if from_left else a + w - 110.0, gy)
		var out := Vector2(a + w - 100.0 if from_left else a + 100.0, gy)
		portal(door, inside, i)
		door = out
		mark(inside.x, gy)
		var c := a + w * 0.5
		arena(c, gy, w * 0.5 - 190.0, {"bare": true})
		mark(c, gy)
		mark(out.x, gy)
		_hall(kind, c, gy, w * 0.5 - 230.0)
		place("trial", a, a + w, gy, {"after": i, "rule": kind, "h": h})
		if i == mini(2, n - 1):
			stash(c + 20.0, gy)
		if i % 3 == 1:
			shard(c, gy - h + 70.0)
	leave = door
	door_out = true
	x = a
	y = base


func _hall(kind: String, c: float, gy: float, half: float) -> void:
	match kind:
		"air":   # much to jump from
			for k in 5:
				plat(c - half + k * half * 0.42, gy - (130.0 if k % 2 == 0 else 250.0), 190.0, "plank")
		"circle":
			plat(c - half, gy - 140.0, 280.0, "plank")
			plat(c + half - 280.0, gy - 140.0, 280.0, "plank")
		"combo":
			plat(c - 200.0, gy - 145.0, 400.0, "plank")
		"calm":
			pass
		"thunder":
			for k in 3:
				plat(c - half * 0.9 + k * half * 0.7, gy - 150.0, 230.0, "plank")
		"swift":
			plat(c - half, gy - 135.0, 240.0, "plank")
			plat(c - 170.0, gy - 260.0, 340.0, "plank")
			plat(c + half - 240.0, gy - 135.0, 240.0, "plank")
