extends MapBuilder
## Stage 13, "Der Spiegelturm": a stair that winds around a tower. Whoever
## walks out of the picture on one side comes back in on the other, one turn
## higher. Crystals of glass bend the sun until it opens the bars.

const STEPS := 7
const FLAT := 1500.0


func lay() -> void:
	turns = false
	begin(420.0)
	if story:
		n -= 1
		_mirror_hall()
	var a := x
	var w := FLAT + STEPS * 110.0
	var gy := y
	var end := Vector2.ZERO
	for i in n:
		ground_at(a, a + FLAT, gy, {"skin": "brick", "thick": 74.0} if i > 0 else {})
		mark(a + 110.0, gy)
		var c := a + 700.0
		arena(c, gy, 560.0, {"bare": true})
		mark(c, gy)
		fill(["storey", "scatter", "stack", "stairs"][(i + (0 if story else rng.randi() % 4)) % 4], c - 440.0, c + 430.0, gy)
		# The beam: a source on the left, the glass, and the eye over the bars.
		var gx := a + FLAT - 130.0
		object("prism", c + 480.0, gy, str(i))
		place("sun_lock", c - 520.0, gx + 40.0, gy, {"after": i + 1, "lock": str(i), "glass": Vector2(c + 480.0, gy - 90.0), "eye": Vector2(gx + 18.0, gy - 262.0), "from": Vector2(c - 160.0, gy - 330.0)})
		gate(gx, gy, 220.0, i + 1, {"look": "iron", "lock": "sun_%d" % i})
		block(gx - 24.0, gy - 390.0, gx + 60.0, gy - 246.0, "brick")
		mark(gx - 60.0, gy)
		mark(gx + 90.0, gy)
		for k in STEPS:
			var top := gy - 64.0 * (k + 1)
			ground_at(a + FLAT + 110.0 * k, a + FLAT + 110.0 * (k + 1), top, {"skin": "brick", "thick": 100.0} if i > 0 else {"skin": "brick"})
			mark(a + FLAT + 110.0 * k + 60.0, top)
		gy -= 64.0 * STEPS
		end = Vector2(a + w - 50.0, gy)
		if i < n - 1:
			portal(end, Vector2(a + 110.0, gy), i + 1, {"look": "turn"})
		if i % 3 == 1:
			shard(a + 300.0, gy + 64.0 * STEPS - 330.0)
	place("tower_wall", a - 60.0, a + w + 60.0, y, {"top": gy - 700.0, "extra": 0.0})
	stash(a + 60.0, y - 64.0 * STEPS if n > 1 else y)
	leave = end
	door_out = true
	if story:
		n += 1
