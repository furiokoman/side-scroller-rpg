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


func _draw_still() -> void:
	var b := MeshBrush.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	FotoThings.put(b, "campfire", Vector2(VillageData.FIRE, 0))
	_paint_mill(b, Economy.state().mill)
	_paint_forge(b, Economy.state().forge)
	_paint_echo(b, Economy.state().echo, rng)
	if GameState.best_stage >= 4:
		_paint_anvil(b, 1960.0)
	_paint_gate(b)
	# The healer's herbs hang under her roof.
	FotoThings.put(b, "herbs", Vector2(800, -138))
	b.commit(_still)


func _paint_mill(b: MeshBrush, lvl: int) -> void:
	var x: float = PLACES.mill
	if lvl <= 0:
		_paint_site(b, x)
		return
	FotoThings.put(b, "mill", Vector2(x, 0), Color.WHITE, Vector2.ONE * (0.82 + 0.06 * lvl))
	b.glow(Vector2(x - 30, -48), 70, 60, Color(EconomyData.EMBER, 0.45))


func _paint_forge(b: MeshBrush, lvl: int) -> void:
	if not Economy.machine_open("forge"):
		return
	var x: float = PLACES.forge
	if lvl <= 0:
		_paint_site(b, x)
		return
	FotoThings.put(b, "forge", Vector2(x, 0), Color.WHITE, Vector2.ONE * (0.8 + 0.07 * lvl))


func _paint_echo(b: MeshBrush, lvl: int, rng: RandomNumberGenerator) -> void:
	if not Economy.machine_open("echo"):
		return
	var x: float = PLACES.echo
	if lvl <= 0:
		_paint_site(b, x)
		return
	FotoThings.put(b, "echo", Vector2(x, 0))
	for i in lvl:   # stones around it, one per level
		var a := PI + PI * (i + 0.5) / lvl
		b.rock(Vector2(x + cos(a) * 72.0, -78 + sin(a) * 62.0), 9, 12, Color(0.5, 0.42, 0.7), rng)


func _paint_anvil(b: MeshBrush, x: float) -> void:
	FotoThings.put(b, "anvil", Vector2(x, 0))
	FotoThings.put(b, "blades", Vector2(x + 84, -100))


## Not built yet: stones, planks and a sign.
func _paint_site(b: MeshBrush, x: float) -> void:
	FotoThings.put(b, "site", Vector2(x, 0))


func _paint_gate(b: MeshBrush) -> void:
	FotoThings.put(b, "gate", Vector2(VillageData.GATE, 0))
	for s: float in [-1.0, 1.0]:
		b.glow(Vector2(VillageData.GATE + s * 62, -120), 80, 80, Color(1.0, 0.45, 0.16, 0.5))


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
	var b := MeshBrush.new()
	FotoThings.turn(b, "wheel", at, _t * 0.9, Color.WHITE, Vector2.ONE * r / 48.0)
	b.commit(c)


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
