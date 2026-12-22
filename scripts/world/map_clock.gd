class_name MapClock
## One clock for everything on the map that moves on its own (tide, crane
## platforms). Solo it is game time, so pausing pauses the map. In co-op it
## is the wall clock, so every player sees the tide and the platforms in
## the same place without any network traffic.

static var _solo := 0.0
static var _frame := -1


## Call from _physics_process of anything that uses the clock; the first
## caller of a physics frame advances it.
static func tick(delta: float) -> void:
	var f := Engine.get_physics_frames()
	if f != _frame:
		_frame = f
		_solo += delta


static func now() -> float:
	# Net is an autoload; a class_name script is compiled before autoloads
	# exist, so it is looked up at run time.
	var tree := Engine.get_main_loop() as SceneTree
	var net: Node = tree.root.get_node_or_null("Net") if tree else null
	if net and net.is_coop():
		return fmod(Time.get_unix_time_from_system(), 86400.0)
	return _solo
