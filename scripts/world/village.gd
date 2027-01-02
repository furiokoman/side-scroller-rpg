extends Node2D
## The village (data/village_data.gd): people, machines, the way out. main.gd
## adds this node instead of telling the story of a stage; the stage director
## has nothing to do here. The attack button talks to whoever is closest, and
## so do the door button and ↑ on the controller stick or the keyboard.

signal talk(who: Dictionary)
signal leave

const Villager := preload("res://scripts/world/villager.gd")
const REACH := 95.0
const GREEN := Color(0.4, 1.0, 0.6)
## Where the machines stand.
const PLACES := {"mill": 1200.0, "forge": 1690.0, "echo": 2290.0}

var main: Node             # set by main.gd
var spots: Array = []      # {x, h, label, what}
var _people: Array = []
var _near := {}
var _t := 0.0
var _wait := 0.0           # after a conversation, so its last press starts none
var _still: Node2D
var _moving: Node2D
var _canvas: Control


func _ready() -> void:
	for p: Dictionary in VillageData.PEOPLE:
		if not VillageData.here(p):
			continue
		var v := Villager.new()
		v.def = p
		v.position = Vector2(p.x, 0.0)
		add_child(v)
		_people.append(v)
	_still = Node2D.new()
	_still.z_index = -1
	_still.draw.connect(_draw_still)
	add_child(_still)
	_moving = Node2D.new()
	_moving.z_index = -1
	_moving.draw.connect(_draw_moving)
	add_child(_moving)
	var layer := CanvasLayer.new()
	layer.layer = 6   # above the HUD, below the touch buttons and menus
	add_child(layer)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_prompt)
	layer.add_child(_canvas)


## Something was built: draw it.
func refresh() -> void:
	_still.queue_redraw()


## "J: Reden" goes away under a menu.
func show_prompt(on: bool) -> void:
	_canvas.visible = on


## A conversation ends.
func resume() -> void:
	_wait = 0.25


func _process(delta: float) -> void:
	_t += delta
	_moving.queue_redraw()
	_canvas.queue_redraw()


func _physics_process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	_near = closest(main.player.global_position)
	if _near.is_empty() or _wait > 0.0:
		return
	if Input.is_action_just_pressed("attack") or Input.is_action_just_pressed("use") or (Input.is_action_just_pressed("fly_up") and main.player.is_on_floor()):
		_wait = 0.25
		if _near.has("who"):
			talk.emit(_near.who)
		else:
			leave.emit()


## Who or what stands in reach: {who, at, h, label} or {at, h, label}, {} = nobody.
func closest(from: Vector2) -> Dictionary:
	var best := {}
	var best_d := REACH
	if from.y < -120.0:
		return best   # on a roof
	for v: Node2D in _people:
		var d := absf(v.global_position.x - from.x)
		if d < best_d:
			best_d = d
			best = {"who": v.def, "at": v.global_position, "h": v.height(), "label": v.def.name}
	if absf(VillageData.GATE - from.x) < best_d:
		best = {"at": Vector2(VillageData.GATE, 0), "h": 190.0, "label": VillageData.GATE_TEXT}
	return best


# ---------------------------------------------------------------------------
# What stands there
# ---------------------------------------------------------------------------

const WOOD := Color(0.33, 0.24, 0.18)
const STONE := Color(0.36, 0.33, 0.36)
const IRON := Color(0.48, 0.5, 0.56)


func _draw_still() -> void:
	var b := MeshBrush.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_paint_fire_place(b, rng)
	_paint_mill(b, Economy.state().mill)
	_paint_forge(b, Economy.state().forge)
	_paint_echo(b, Economy.state().echo, rng)
	if GameState.best_stage >= 4:
		_paint_anvil(b, 1960.0)
	_paint_gate(b)
	# The healer's herbs hang under her roof.
	for i in 0 if FotoThings.put(b, "herbs", Vector2(800, -138)) else 5:
		var x := 800.0 + i * 38.0
		b.draw_line(Vector2(x, -138), Vector2(x, -116), Color(0.3, 0.25, 0.2), 2.0)
		b.draw_colored_polygon(PackedVector2Array([Vector2(x - 8, -98), Vector2(x, -120), Vector2(x + 8, -98)]), [Color(0.4, 0.62, 0.35), Color(0.62, 0.5, 0.7)][i % 2])
	b.commit(_still)


func _paint_fire_place(b: MeshBrush, rng: RandomNumberGenerator) -> void:
	if FotoThings.put(b, "campfire", Vector2(VillageData.FIRE, 0)):
		return
	var x := VillageData.FIRE
	for i in 6:
		b.rock(Vector2(x - 34 + i * 13.5, -4), 9, 8, STONE, rng)
	for s: float in [-1.0, 1.0]:
		b.draw_line(Vector2(x - s * 20, -4), Vector2(x + s * 14, -22), WOOD.darkened(0.3), 8.0)
	# A log to sit on, and the pot
	b.draw_rect(Rect2(x - 104, -18, 50, 16), WOOD)
	b.draw_circle(Vector2(x - 54, -10), 8, WOOD.lightened(0.25))
	b.draw_line(Vector2(x - 26, 0), Vector2(x, -76), WOOD, 4.0)
	b.draw_line(Vector2(x + 26, 0), Vector2(x, -76), WOOD, 4.0)
	b.draw_line(Vector2(x, -76), Vector2(x, -54), IRON, 2.0)
	b.draw_circle(Vector2(x, -44), 13, IRON.darkened(0.5))


func _paint_mill(b: MeshBrush, lvl: int) -> void:
	var x: float = PLACES.mill
	if lvl <= 0:
		_paint_site(b, x)
		return
	var h := 96.0 + lvl * 16.0
	if FotoThings.put(b, "mill", Vector2(x, 0), Color.WHITE, Vector2.ONE * (0.82 + 0.06 * lvl)):
		b.glow(Vector2(x - 30, -48), 70, 60, Color(EconomyData.EMBER, 0.45))
		return
	b.grad(Rect2(x - 62, -h, 124, h), STONE.lightened(0.1), STONE.darkened(0.25))
	for i in int(h / 24.0):
		b.draw_line(Vector2(x - 62, -i * 24.0), Vector2(x + 62, -i * 24.0), STONE.darkened(0.35), 2.0)
	b.draw_colored_polygon(PackedVector2Array([Vector2(x - 78, -h), Vector2(x + 78, -h), Vector2(x, -h - 52)]), Color(0.42, 0.22, 0.2))
	b.glow(Vector2(x - 30, -34), 46, 40, Color(EconomyData.EMBER, 0.4))
	b.draw_rect(Rect2(x - 42, -48, 24, 30), Color(1.0, 0.7, 0.35))
	# The chute, and the box below it
	b.draw_colored_polygon(PackedVector2Array([Vector2(x - 62, -40), Vector2(x - 62, -26), Vector2(x - 92, -12), Vector2(x - 92, -20)]), IRON)
	b.draw_rect(Rect2(x - 116, -20, 40, 20), WOOD)
	for i in lvl - 1:   # one more pipe per level
		var px := x + 18.0 - i * 18.0
		b.draw_rect(Rect2(px, -h - 40 - i * 4, 9, 44), IRON.darkened(0.2))
		b.draw_rect(Rect2(px - 2, -h - 44 - i * 4, 13, 6), IRON)


func _paint_forge(b: MeshBrush, lvl: int) -> void:
	if not Economy.machine_open("forge"):
		return
	var x: float = PLACES.forge
	if lvl <= 0:
		_paint_site(b, x)
		return
	var w := 46.0 + lvl * 8.0
	if FotoThings.put(b, "forge", Vector2(x, 0), Color.WHITE, Vector2.ONE * (0.8 + 0.07 * lvl)):
		return
	b.draw_polygon(PackedVector2Array([Vector2(x - w, 0), Vector2(x - w * 0.62, -92), Vector2(x + w * 0.62, -92), Vector2(x + w, 0)]),
		PackedColorArray([STONE.darkened(0.3), STONE.lightened(0.08), STONE, STONE.darkened(0.4)]))
	b.draw_rect(Rect2(x - 15, -150 - lvl * 14.0, 30, 62 + lvl * 14.0), STONE.darkened(0.15))
	b.draw_rect(Rect2(x - 19, -154 - lvl * 14.0, 38, 8), STONE.lightened(0.1))
	b.draw_circle(Vector2(x, -30), 25, Color(0.08, 0.05, 0.06))
	for i in lvl:
		b.draw_line(Vector2(x - w + 6 + i * 3, -14 - i * 26), Vector2(x + w - 6 - i * 3, -14 - i * 26), IRON, 4.0)


func _paint_echo(b: MeshBrush, lvl: int, rng: RandomNumberGenerator) -> void:
	if not Economy.machine_open("echo"):
		return
	var x: float = PLACES.echo
	if lvl <= 0:
		_paint_site(b, x)
		return
	for i in 0 if FotoThings.put(b, "echo", Vector2(x, 0)) else 3:
		b.draw_rect(Rect2(x - 58 + i * 12, -10 - i * 10, 116 - i * 24, 10), STONE.lightened(0.05 * i))
	for i in lvl:   # stones around it, one per level
		var a := PI + PI * (i + 0.5) / lvl
		b.rock(Vector2(x + cos(a) * 72.0, -78 + sin(a) * 62.0), 9, 12, Color(0.5, 0.42, 0.7), rng)


func _paint_anvil(b: MeshBrush, x: float) -> void:
	if FotoThings.put(b, "anvil", Vector2(x, 0)):
		FotoThings.put(b, "blades", Vector2(x + 84, -100))
		return
	b.draw_rect(Rect2(x - 16, -22, 32, 22), WOOD)
	b.draw_colored_polygon(PackedVector2Array([Vector2(x - 32, -42), Vector2(x + 24, -42), Vector2(x + 14, -30), Vector2(x + 10, -22), Vector2(x - 12, -22), Vector2(x - 14, -30)]), IRON)
	for i in 3:   # finished blades on the wall
		var at := Vector2(x + 84 + i * 26, -108)
		b.draw_line(at, at + Vector2(0, 54), Color(0.75, 0.8, 0.88), 5.0)
		b.draw_line(at + Vector2(-8, 0), at + Vector2(8, 0), Color(0.8, 0.65, 0.3), 4.0)


## Not built yet: stones, planks and a sign.
func _paint_site(b: MeshBrush, x: float) -> void:
	if FotoThings.put(b, "site", Vector2(x, 0)):
		return
	for i in 3:
		b.draw_rect(Rect2(x - 58 + i * 5, -10 - i * 10, 56, 9), STONE.lightened(0.04 * i))
		b.draw_line(Vector2(x + 8, -4 - i * 8), Vector2(x + 74, -7 - i * 8), WOOD.lightened(0.06 * i), 7.0)
	b.draw_rect(Rect2(x - 4, -74, 6, 74), WOOD)
	b.draw_rect(Rect2(x - 30, -88, 58, 28), WOOD.lightened(0.16))
	b.draw_line(Vector2(x - 12, -66), Vector2(x + 8, -82), Color(0.95, 0.85, 0.6), 4.0)
	b.draw_line(Vector2(x + 2, -84), Vector2(x + 14, -78), Color(0.95, 0.85, 0.6), 7.0)


func _paint_gate(b: MeshBrush) -> void:
	if FotoThings.put(b, "gate", Vector2(VillageData.GATE, 0)):
		for s: float in [-1.0, 1.0]:
			b.glow(Vector2(VillageData.GATE + s * 62, -120), 80, 80, Color(1.0, 0.45, 0.16, 0.5))
		return
	var x := VillageData.GATE
	for s: float in [-1.0, 1.0]:
		b.draw_rect(Rect2(x + s * 62 - 9, -176, 18, 176), WOOD)
		b.draw_rect(Rect2(x + s * 62 - 12, -14, 24, 14), STONE)
		b.glow(Vector2(x + s * 62, -120), 70, 70, Color(1.0, 0.55, 0.25, 0.4))
		b.draw_rect(Rect2(x + s * 62 - 8, -132, 16, 22), Color(1.0, 0.66, 0.3))
	b.draw_rect(Rect2(x - 88, -186, 176, 14), WOOD.lightened(0.08))
	b.eave(x - 104, x + 104, -204, 20, Color(0.42, 0.22, 0.2))


func _draw_moving() -> void:
	var c := _moving
	# Fire
	var x := VillageData.FIRE
	Ink.disc(c, Vector2(x, -26), 78.0 + sin(_t * 7.0) * 4.0, Color(1.0, 0.5, 0.2, 0.12))
	for i in 4:
		var h := 26.0 + 9.0 * sin(_t * 9.0 + i * 1.9)
		var fx := x - 12.0 + i * 8.0
		Ink.poly(c, PackedVector2Array([Vector2(fx - 7, -10), Vector2(fx + 7, -10), Vector2(fx + sin(_t * 6.0 + i) * 4.0, -10 - h)]), [Color(1.0, 0.45, 0.15), Color(1.0, 0.75, 0.3)][i % 2])
	var v := Economy.state()
	if v.mill > 0:
		_draw_wheel(c, Vector2(PLACES.mill + 40.0, -58), 40.0 + v.mill * 4.0)
		_draw_fill(c, Vector2(PLACES.mill - 96.0, -28), v.mill_store, Economy.room("mill"), EconomyData.EMBER)
	if v.forge > 0 and Economy.machine_open("forge"):
		var fx: float = PLACES.forge
		var hot: float = 0.75 + 0.25 * sin(_t * 5.0) if v.job != "" else 0.25
		Ink.disc(c, Vector2(fx, -30), 21.0, Color(1.0, 0.4, 0.12, hot))
		Ink.disc(c, Vector2(fx, -26), 13.0, Color(1.0, 0.8, 0.35, hot))
		if v.job != "":
			for i in 3:
				var k := fmod(_t * 0.4 + i / 3.0, 1.0)
				Ink.disc(c, Vector2(fx + sin(k * 5.0 + i) * 8.0, -160 - v.forge * 14.0 - k * 80.0), 7.0 + k * 12.0, Color(0.6, 0.58, 0.62, 0.35 * (1.0 - k)))
			if v.job_left == 0:
				_draw_ready(c, Vector2(fx, -84))
	if v.echo > 0 and Economy.machine_open("echo"):
		var at := Vector2(PLACES.echo, -78 + sin(_t * 1.6) * 5.0)
		var full := clampf(float(v.echo_store) / maxf(1.0, Economy.room("echo")), 0.0, 1.0)
		Ink.disc(c, at, 48.0 + 10.0 * full, Color(0.6, 0.5, 1.0, 0.12 + 0.12 * full))
		for s: float in [1.0, 0.6]:
			Ink.poly(c, PackedVector2Array([at + Vector2(0, -36) * s, at + Vector2(19, 0) * s, at + Vector2(0, 36) * s, at + Vector2(-19, 0) * s]), Color(0.55, 0.45, 0.95) if s == 1.0 else Color(0.8, 0.75, 1.0, 0.3 + 0.7 * full))
		_draw_fill(c, Vector2(PLACES.echo, -20), v.echo_store, Economy.room("echo"), Color(0.75, 0.65, 1.0))


func _draw_wheel(c: CanvasItem, at: Vector2, r: float) -> void:
	if FotoThings.has("wheel"):
		var b := MeshBrush.new()
		FotoThings.turn(b, "wheel", at, _t * 0.9, Color.WHITE, Vector2.ONE * r / 48.0)
		b.commit(c)
		return
	for i in 8:
		var a := _t * 0.9 + i * TAU / 8.0
		var d := Vector2(cos(a), sin(a))
		Ink.line(c, at, at + d * r, WOOD, 5.0)
		Ink.line(c, at + d * r + d.orthogonal() * 13.0, at + d * r - d.orthogonal() * 13.0, WOOD.lightened(0.15), 8.0)
		var e := Vector2(cos(a + TAU / 8.0), sin(a + TAU / 8.0))
		Ink.line(c, at + d * r * 0.86, at + e * r * 0.86, WOOD.darkened(0.15), 5.0)
	Ink.disc(c, at, 8.0, IRON)


## How full a store is.
func _draw_fill(c: CanvasItem, at: Vector2, n: int, room: int, col: Color) -> void:
	Ink.rect(c, Rect2(at.x - 22, at.y - 4, 44, 7), Color(0, 0, 0, 0.55))
	Ink.rect(c, Rect2(at.x - 21, at.y - 3, 42.0 * clampf(float(n) / maxf(1.0, room), 0.0, 1.0), 5), col)
	if n > 0:
		_draw_ready(c, at + Vector2(0, -20))


func _draw_ready(c: CanvasItem, at: Vector2) -> void:
	var p := at + Vector2(0, sin(_t * 4.0) * 3.0)
	Ink.poly(c, PackedVector2Array([p + Vector2(0, -9), p + Vector2(7, 0), p + Vector2(0, 9), p + Vector2(-7, 0)]), Color(GREEN, 0.9))


# ---------------------------------------------------------------------------
# "J: Reden"
# ---------------------------------------------------------------------------

func _draw_prompt() -> void:
	if _near.is_empty() or main.menu.screen != "" or main.tree.is_open:
		return
	var font := ThemeDB.fallback_font
	var key := SkillData.key_label("attack")
	var text: String = Lang.t(_near.label) if not _near.has("who") else Lang.t("Mit %s reden") % _near.label
	var at: Vector2 = main.player.get_canvas_transform() * (_near.at + Vector2(0, -float(_near.h) - 24.0))
	var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 16.0
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var vp := _canvas.get_viewport_rect().size
	var w := kw + tw + 26.0
	var r := Rect2(clampf(at.x - w * 0.5, 10.0, vp.x - w - 10.0), maxf(at.y - 34.0, 70.0), w, 34)
	_canvas.draw_rect(r, Color(0.05, 0.05, 0.1, 0.82))
	_canvas.draw_rect(Rect2(r.position + Vector2(6, 5), Vector2(kw, 24)), Color(GREEN, 0.25))
	_canvas.draw_rect(Rect2(r.position + Vector2(6, 5), Vector2(kw, 24)), Color(GREEN, 0.9), false, 2.0)
	_canvas.draw_string(font, r.position + Vector2(14, 23), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	_canvas.draw_string(font, r.position + Vector2(kw + 14, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.95, 0.85))
