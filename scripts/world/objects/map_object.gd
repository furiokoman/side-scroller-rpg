extends Node2D
## Base of everything on the map that answers to a hit (see ObjectData).
##
## The player's attacks call strike() with the shape they hit. An object that
## is ready then runs trigger(), and tells the other players of a co-op game,
## who run the same trigger(). Every client shows the effect, but only the
## one that owns the enemies (solo or host) lets it hurt them: see hurt().
##
## A new kind: a script here that fills in hit_rect(), trigger(), _paint(),
## an entry in stage.gd OBJECTS and its numbers in ObjectData.

const GROUP := "map_objects"
const GOLD := Color(1.0, 0.83, 0.4)
## Objects further away than this from the camera rest.
const AWAKE := 1300.0
const EVERYWHERE := Rect2(-1e6, -1e6, 2e6, 2e6)

## How often the player here used one (the tutorial watches it).
static var uses := 0

var id := 0
var look := ""
## Colors of the region.
var ground := Color(0.3, 0.3, 0.3)
var edge := Color(0.6, 0.6, 0.6)

## > 0: can't be used again yet.
var _cool := 0.0
var _t := 0.0
var _glint: Node2D


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 2
	_glint = Node2D.new()
	_glint.draw.connect(_paint_glint)
	add_child(_glint)


# -- filled in by the kinds ----------------------------------------------------

## What an attack has to touch (world).
func hit_rect() -> Rect2:
	return Rect2(global_position - Vector2(30, 60), Vector2(60, 60))


## Does what the object does. dir: -1 / 1, where the hit pushed.
func trigger(_dir: float, _heavy: bool) -> void:
	pass


func can_use() -> bool:
	return _cool <= 0.0


func _tick(_delta: float) -> void:
	pass


func _paint(_b: MeshBrush) -> void:
	pass


# -- being hit -----------------------------------------------------------------

## Attack of the player here: everything `touches` (Rect2 -> bool) says yes to.
## Clones and the partners' puppets leave the scenery alone.
## `reach`: a box around the attack, to pass over the rest quickly.
static func strike(player: Node, touches: Callable, dir: float, heavy := false, reach := EVERYWHERE) -> void:
	if player == null or player.is_clone or player.puppet:
		return
	_look_around(player)
	for o in _close:
		if not is_instance_valid(o) or not o.can_use():
			continue
		var hit: Rect2 = o.hit_rect()
		if reach.intersects(hit) and touches.call(hit):
			o.struck(signf(dir) if dir != 0.0 else 1.0, heavy)
	if is_instance_valid(_life):
		_life.struck(touches, player, reach)


## Attacks ask many times per second, so what is close by is only looked up
## a few times per second.
static var _close: Array = []
static var _close_until := 0
static var _close_x := 0.0
static var _life: Node


static func _look_around(player: Node) -> void:
	var now := Engine.get_physics_frames()
	var x: float = player.global_position.x
	if now < _close_until and now > _close_until - 20 and absf(x - _close_x) < 200.0 and is_instance_valid(_life):
		return
	_close_until = now + 12
	_close_x = x
	_close = player.get_tree().get_nodes_in_group(GROUP).filter(func(o: Node) -> bool: return absf(o.global_position.x - x) < AWAKE)
	_life = player.get_tree().get_first_node_in_group("small_life")


static func strike_rect(player: Node, r: Rect2, dir: float, heavy := false) -> void:
	strike(player, func(hit: Rect2) -> bool: return hit.intersects(r), dir, heavy, r)


func struck(dir: float, heavy: bool) -> void:
	uses += 1
	if Net.is_coop():
		Net.send({"t": "obj", "i": id, "d": dir, "h": heavy})
	GameFeel.hit_spark(hit_rect().get_center(), dir, GOLD, 1.1)
	trigger(dir, heavy)


# -- what objects do to enemies --------------------------------------------------

## Everyone who can be hit, with the center of their body.
func foes() -> Array:
	if VersusData.on():   # every device looks after its own fighters
		return Versus.match_node.own_figures() if is_instance_valid(Versus.match_node) else []
	return get_tree().get_nodes_in_group("enemies").filter(func(e: Node) -> bool:
		return e.has_method("hurtbox_rect") and e.has_method("shove") and e.ai != e.AI.DEAD)


## Do we own the enemies? The guests of a co-op game only watch.
static func rules() -> bool:
	return VersusData.on() or not Net.is_guest()


static func is_boss(e: Node) -> bool:
	return e.type_key in ["boss", "decoy"]


## share: part of the enemy's full life.
static func hurt(e: Node, share: float, knockback: Vector2) -> void:
	if not rules():
		return
	if is_boss(e):
		share *= ObjectData.BOSS_PART
	elif e.elite:
		share *= ObjectData.ELITE_PART
	e.take_hit(maxi(1, int(e.max_hp * share)), knockback, false)


static func stun(e: Node, seconds: float) -> void:
	if not rules():
		return
	if is_boss(e):
		e.slowed = maxf(e.slowed, seconds)
	else:
		e.stunned = maxf(e.stunned, seconds)


# -- frame -----------------------------------------------------------------------

func _awake() -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam == null or absf(cam.get_screen_center_position().x - global_position.x) < AWAKE


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_cool = maxf(0.0, _cool - delta)
	_tick(delta)


func _process(delta: float) -> void:
	_t += delta
	_glint.visible = can_use() and _awake()
	if _glint.visible:
		_glint.modulate.a = 0.55 + 0.45 * sin(_t * 3.0 + id)


func _draw() -> void:
	var b := MeshBrush.new()
	_paint(b)
	b.commit(self)


## The golden shimmer that says "hit me", the same on every object.
func _paint_glint() -> void:
	var r := hit_rect()
	r.position -= global_position
	var b := MeshBrush.new()
	b.glow(r.get_center(), maxf(r.size.x, 60.0) * 0.85, maxf(r.size.y, 60.0) * 0.85, Color(GOLD, 0.2))
	for p: Vector2 in [Vector2(0.08, 0.12), Vector2(0.95, 0.3), Vector2(0.3, 0.92)]:
		var at := r.position + r.size * p
		var s := 7.0 if p.y < 0.2 else 5.0
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(1.5, 0), at + Vector2(0, s), at + Vector2(-1.5, 0)]), Color(1, 0.95, 0.75, 0.95))
		b.draw_colored_polygon(PackedVector2Array([at + Vector2(-s, 0), at + Vector2(0, 1.5), at + Vector2(s, 0), at + Vector2(0, -1.5)]), Color(1, 0.95, 0.75, 0.95))
	b.commit(_glint)
