extends MapBuilder
## Stage 10, "Der eine Saal": the whole stage is one throne room. It rebuilds
## itself for every wave, and in the end for its lord.

const W := 1960.0
const H := 780.0


func lay() -> void:
	must = true
	begin(340.0)
	var a := x
	var c := a + W * 0.5
	var gy := y
	ground_at(a, a + W, gy, {"skin": "stone"})
	room(a, gy - H, a + W, gy, "throne")
	block(a, gy - H - 420.0, a + W, gy - H, "stone")
	block(a, gy - H, a + 40.0, gy - 210.0, "stone")
	mark(a + 80.0, gy)
	mark(c, gy)
	var ids := []
	for i in n:
		arena(c, gy, 700.0, {"bare": true, "late": i - 1} if i > 0 else {"bare": true})
		var from := platforms.size()
		_furnish(i if story else rng.randi() % 9, c, gy)
		bundle(i + 1, from)
		ids.append(i + 1)
	place("morph", a, a + W, gy, {"after": 0, "groups": ids})
	stash(a + 210.0, gy)
	shard(c, gy - H + 90.0)
	if closing and story:
		# The lord of the hall comes to meet you here.
		var from := platforms.size()
		_boss_arena(c, gy)
		bundle(n + 1, from)
		ids.append(n + 1)
		block(a + W - 10.0, gy - H - 420.0, a + W + 260.0, gy + 600.0, "stone")
		boss_here = c
		leave = Vector2(c, gy)
		pieces.append({"kind": "boss", "x0": c - MapGen.BOSS_HALF, "x1": c + MapGen.BOSS_HALF, "y": gy})
		return
	block(a + W - 40.0, gy - H, a + W, gy - 210.0, "stone")
	gate(a + W - 38.0, gy, 210.0, n, {"look": "iron"})
	mark(a + W - 90.0, gy)
	x = a + W
	_flat(260.0, "walk")
	end_right()


## The furniture for one wave: [dx, height, width] each.
func _furnish(k: int, c: float, gy: float) -> void:
	var sets := [
		[[-560, 140, 300], [260, 140, 300], [-160, 270, 320]],
		[[-620, 130, 200], [-400, 255, 200], [-180, 380, 360], [200, 255, 200], [420, 130, 200]],
		[[-600, 140, 1200], [-420, 280, 220], [200, 280, 220]],
		[[-520, 150, 160], [-250, 260, 160], [90, 260, 160], [360, 150, 160], [-80, 390, 160], [-80, 130, 160]],
		[[-640, 130, 420], [-640, 260, 260], [220, 130, 420], [380, 260, 260]],
		[[-150, 140, 300], [-150, 270, 300], [-150, 400, 300]],
		[[-600, 130, 180], [-330, 200, 180], [-90, 130, 180], [150, 200, 180], [420, 130, 180], [-200, 330, 400]],
		[[-650, 350, 260], [390, 350, 260], [-460, 220, 200], [260, 220, 200], [-130, 130, 260]],
		[[-420, 140, 840], [-260, 270, 520], [-110, 400, 220]],
	]
	for p: Array in sets[k % sets.size()]:
		plat(c + p[0], gy - p[1], p[2], "plat")
