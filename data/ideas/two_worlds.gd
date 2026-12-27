extends MapBuilder
## Stage 15, "Zwei Welten": the same place twice. A blow against a crystal
## turns one world into the other; what is a bridge here is a chasm there.

const LIGHT := 1
const DARK := 2


func lay() -> void:
	begin(480.0)
	var ids := [LIGHT, DARK]
	place("two_worlds", x - 740.0, x + 10.0, y, {"groups": ids, "wide": true})
	for i in n:
		match (i + (0 if story else rng.randi() % 3)) % 3:
			0: _bridge_of(DARK if i % 2 == 0 else LIGHT)
			1: _weave()
			2: _wall_of(i)
		var a := x
		var half: float = [660.0, 580.0, 700.0][i % 3]
		_flat(half * 2.0, "arena")
		arena(a + half, y, half, {"bare": true})
		var first := platforms.size()
		fill(["storey", "stack", "scatter"][i % 3], a + 130.0, a + half * 2.0 - 130.0, y)
		bundle(LIGHT, first)
		first = platforms.size()
		fill(["scatter", "storey", "stairs"][i % 3], a + 130.0, a + half * 2.0 - 130.0, y)
		bundle(DARK, first)
		object("shift", a + half + 60.0, y)
		if i % 3 == 2:
			shard(a + half, y - 430.0)
	_flat(200.0, "walk")
	places[0].x1 = x
	end_right()


func _crystal(px: float) -> void:
	object("shift", px, y)


## A chasm with a bridge in only one of the worlds.
func _bridge_of(world: int) -> void:
	_flat(300.0, "bare")
	_crystal(x - 90.0)
	var a := x
	var w := 720.0
	pool(a, a + w, y + 80.0, "void", 300.0)
	var first := platforms.size()
	for k in 5:
		var px := a + 30.0 + 138.0 * k
		plat(px, y + sin(k / 4.0 * PI) * 24.0, 118.0, "stone")
		mark(px + 59.0, y + sin(k / 4.0 * PI) * 24.0)
	bundle(world, first)
	# Two stones of the other world lie too far apart.
	first = platforms.size()
	plat(a + 40.0, y - 30.0, 80.0, "island")
	plat(a + w - 120.0, y - 30.0, 80.0, "island")
	bundle(3 - world, first)
	x = a + w
	_flat(280.0, "bare")
	_crystal(x - 190.0)


## Stones of both worlds in turn: one crystal floats in the middle.
func _weave() -> void:
	_flat(280.0, "bare")
	_crystal(x - 90.0)
	var a := x
	var w := 1120.0
	pool(a, a + w, y + 80.0, "void", 300.0)
	var first := platforms.size()
	for k in 3:
		plat(a + 40.0 + 150.0 * k, y - 20.0 * k, 110.0, "island")
		mark(a + 95.0 + 150.0 * k, y - 20.0 * k)
	bundle(LIGHT, first)
	plat(a + 490.0, y - 60.0, 170.0, "plank")
	mark(a + 575.0, y - 60.0)
	object("shift", a + 575.0, y - 60.0)
	first = platforms.size()
	for k in 3:
		plat(a + 710.0 + 140.0 * k, y - 40.0 + 20.0 * k, 105.0, "island")
		mark(a + 762.0 + 140.0 * k, y - 40.0 + 20.0 * k)
	bundle(DARK, first)
	x = a + w
	_flat(260.0, "bare")
	_crystal(x - 170.0)


## A step too high to jump, with ledges in one world only.
func _wall_of(i: int) -> void:
	_flat(420.0, "bare")
	_crystal(x - 330.0)
	var first := platforms.size()
	for k in 3:
		plat(x - 180.0 - (90.0 if k % 2 == 0 else -20.0), y - 118.0 * (k + 1), 130.0, "stone")
		mark(x - 115.0 - (90.0 if k % 2 == 0 else -20.0), y - 118.0 * (k + 1))
	bundle(LIGHT if i % 2 == 0 else DARK, first)
	y -= 440.0
	_flat(300.0, "bare")
	if i == 2 or n < 3:
		stash(x - 60.0, y)
	# And down again.
	y += 220.0
	_flat(260.0, "bare")
	y += 220.0
	_flat(240.0, "bare")
