class_name Economy
## Rules of the village economy (numbers: EconomyData). The state is
## GameState.village, one dictionary that is saved with everything else:
##   embers              Glutsplitter
##   mats                [n, n, n, n, n], one per region
##   belt, potions       places on the belt, full bottles
##   mill, forge, echo   levels of the machines, 0 = not built
##   mill_store, echo_store
##   job, job_left       weapon in the Schmelzofen ("" = none), groups it still takes
##   weapons             {id: refinements}
##   sword, fist         weapon in use ("" = the old one)
##   talks               {villager: how often one talked to them}
## In co-op everybody has their own.

const NEW := {"embers": 0, "mats": [0, 0, 0, 0, 0], "belt": 1, "potions": 1, "mill": 0, "forge": 0, "echo": 0,
	"mill_store": 0, "echo_store": 0, "job": "", "job_left": 0, "weapons": {}, "sword": "", "fist": "", "talks": {}}

## Mastery XP earned since the last beaten group, for the Echospeicher.
static var _earned := 0.0
static var _rest := 0.0


static func fresh() -> Dictionary:
	_earned = 0.0
	_rest = 0.0
	return NEW.duplicate(true)


## A saved village, without anything that can't be.
static func load_state(saved: Variant) -> Dictionary:
	var v := fresh()
	if not saved is Dictionary:
		return v
	for key: String in NEW:
		var got: Variant = saved.get(key)
		if NEW[key] is int and (got is int or got is float):
			v[key] = maxi(0, int(got))
		elif NEW[key] is String and got is String and (got == "" or EconomyData.WEAPONS.has(got)):
			v[key] = got
	if saved.get("mats") is Array:
		for i in mini(v.mats.size(), saved.mats.size()):
			if saved.mats[i] is int or saved.mats[i] is float:
				v.mats[i] = maxi(0, int(saved.mats[i]))
	for key: String in ["weapons", "talks"]:
		if saved.get(key) is Dictionary:
			for id: Variant in saved[key]:
				var n: Variant = saved[key][id]
				if (n is int or n is float) and (key == "talks" or EconomyData.WEAPONS.has(id)):
					v[key][String(id)] = maxi(0, int(n))
	for id: String in v.weapons:
		v.weapons[id] = mini(v.weapons[id], steps(id))
	for slot: String in EconomyData.SLOTS:
		if v[slot] != "" and (not v.weapons.has(v[slot]) or EconomyData.WEAPONS[v[slot]].slot != slot):
			v[slot] = ""
	for id: String in EconomyData.MACHINES:
		v[id] = mini(v[id], EconomyData.MACHINES[id].price.size())
	v.belt = clampi(v.belt, 1, EconomyData.BELT.size())
	return v


static func state() -> Dictionary:
	return GameState.village


static func embers() -> int:
	return state().embers


# ---------------------------------------------------------------------------
# While playing
# ---------------------------------------------------------------------------

## Does what happens right now count for the village?
static func counts() -> bool:
	return not VersusData.on() and not StageData.peaceful()


static func ember_drop(xp: int) -> int:
	return maxi(1, roundi(xp * EconomyData.EMBERS_PER_XP * (1.0 + EconomyData.GROWTH * (GameState.power_stage() - 1))))


static func add_embers(n: int) -> void:
	state().embers += n


static func add_material(region: int, n: int) -> void:
	state().mats[region] += n


## Mastery XP was earned by playing (GameState.add_prof).
static func earned(amount: int) -> void:
	if state().echo > 0 and counts():
		_earned += amount


## A group of enemies was beaten (n = 1) or a boss (BOSS_STEPS): the machines
## work. Returns the name of a weapon that is ready now, or "".
static func work(n: int) -> String:
	if not counts():
		return ""
	var v := state()
	if v.mill > 0:
		var made := roundi(n * EconomyData.MACHINES.mill.make[v.mill - 1] * (1.0 + EconomyData.GROWTH * (GameState.power_stage() - 1)))
		v.mill_store = mini(v.mill_store + made, maxi(v.mill_store, room("mill")))
	if v.echo > 0:
		_rest += _earned * EconomyData.MACHINES.echo.make[v.echo - 1]
		v.echo_store = mini(v.echo_store + int(_rest), maxi(v.echo_store, room("echo")))
		_rest -= int(_rest)
	_earned = 0.0
	if v.job != "" and v.job_left > 0:
		v.job_left = maxi(0, v.job_left - n)
		if v.job_left == 0:
			return EconomyData.WEAPONS[v.job].name
	return ""


# ---------------------------------------------------------------------------
# Potions
# ---------------------------------------------------------------------------

## Bottles that fit on the belt. "Gnadenlos" allows one per run.
static func belt() -> int:
	return 1 if DifficultyData.current() == "merciless" else int(state().belt)


## A new run starts with a full belt.
static func refill() -> void:
	state().potions = belt()


static func take_potion() -> bool:
	if state().potions <= 0:
		return false
	# (A guest in a room on "Gnadenlos" may carry more: still only one.)
	state().potions = 0 if belt() == 1 else state().potions - 1
	return true


static func potion_price() -> int:
	return roundi(EconomyData.POTION_PRICE * (1.0 + EconomyData.GROWTH * (GameState.best_stage - 1)))


## Why there is no potion to buy, "" = there is.
static func potion_block() -> String:
	if DifficultyData.current() == "merciless":
		return "Nur einer pro Run"
	return "Gürtel ist voll" if state().potions >= belt() else ""


static func buy_potion() -> bool:
	if potion_block() != "" or not pay(potion_price()):
		return false
	state().potions += 1
	return true


## The next place on the belt: [stage, price], [] = it has all of them.
static func next_belt() -> Array:
	return EconomyData.BELT[state().belt] if state().belt < EconomyData.BELT.size() else []


static func buy_belt() -> bool:
	var next := next_belt()
	if next.is_empty() or GameState.best_stage < next[0] or not pay(next[1]):
		return false
	state().belt += 1
	state().potions = mini(state().potions + 1, belt())
	return true


# ---------------------------------------------------------------------------
# Machines
# ---------------------------------------------------------------------------

static func machine_open(id: String) -> bool:
	return GameState.best_stage >= int(EconomyData.MACHINES[id].from)


## Price of the next level, -1 = nothing left to build.
static func machine_price(id: String) -> int:
	var list: Array = EconomyData.MACHINES[id].price
	return list[state()[id]] if state()[id] < list.size() else -1


static func build(id: String) -> bool:
	var price := machine_price(id)
	if price < 0 or not machine_open(id) or not pay(price):
		return false
	state()[id] += 1
	return true


## What the store of the mill or the Echospeicher holds at most.
static func room(id: String) -> int:
	var lvl: int = state()[id]
	if lvl <= 0:
		return 0
	var n: int = EconomyData.MACHINES[id].room[lvl - 1]
	return roundi(n * (1.0 + EconomyData.ECHO_ROOM_PER_ACT * (act() - 1))) if id == "echo" else n


## Act the player has reached, 5 = the endless watch.
static func act() -> int:
	return clampi((GameState.best_stage - 1) / 5 + 1, 1, 5)


static func collect_mill() -> int:
	var n: int = state().mill_store
	state().embers += n
	state().mill_store = 0
	return n


## Pours the Echospeicher into a mastery. Returns the XP it got.
static func pour_echo(id: String) -> int:
	var n: int = state().echo_store
	if n <= 0 or not id in GameState.disciplines() or GameState.prof_capped(id):
		return 0
	state().echo_store = 0
	GameState.gain_prof(id, n)
	return n


# ---------------------------------------------------------------------------
# Weapons
# ---------------------------------------------------------------------------

static func simple(id: String) -> bool:
	return EconomyData.WEAPONS[id].has("simple")


static func steps(id: String) -> int:
	return EconomyData.SIMPLE.steps if simple(id) else EconomyData.FINE.steps


static func bonus_at(id: String, step: int) -> float:
	var w: Dictionary = EconomyData.WEAPONS[id]
	return EconomyData.SIMPLE.bonus[w.simple - 1] + EconomyData.SIMPLE.step * step if simple(id) else EconomyData.FINE.bonus + EconomyData.FINE.step * step


static func owned(id: String) -> bool:
	return state().weapons.has(id)


## What making it takes: [Glutsplitter, material].
static func craft_cost(id: String) -> Array:
	if simple(id):
		var i: int = EconomyData.WEAPONS[id].simple - 1
		return [EconomyData.SIMPLE.price[i], EconomyData.SIMPLE.mats[i]]
	return [EconomyData.FINE.price, EconomyData.FINE.mats]


## ... and the next refinement, [] = it is as good as it gets.
static func refine_cost(id: String) -> Array:
	var next: int = state().weapons.get(id, 0) + 1
	if next > steps(id):
		return []
	var c: Array = EconomyData.REFINE_SIMPLE if simple(id) else EconomyData.REFINE_FINE
	return [c[0] * next, c[1] * next]


static func can_pay(cost: Array, id := "") -> bool:
	return embers() >= cost[0] and (id == "" or state().mats[EconomyData.WEAPONS[id].mat] >= cost[1])


static func pay(price: int) -> bool:
	if embers() < price:
		return false
	state().embers -= price
	return true


static func _pay_for(id: String, cost: Array) -> bool:
	if not can_pay(cost, id):
		return false
	state().embers -= cost[0]
	state().mats[EconomyData.WEAPONS[id].mat] -= cost[1]
	return true


## Simple weapons go into the Schmelzofen and take a while, the smith's are
## ready at once.
static func craft(id: String) -> bool:
	if owned(id):
		return false
	if simple(id):
		if state().job != "" or state().forge < EconomyData.WEAPONS[id].simple or not _pay_for(id, craft_cost(id)):
			return false
		state().job = id
		state().job_left = EconomyData.MACHINES.forge.steps[state().forge - 1]
		return true
	if not _pay_for(id, craft_cost(id)):
		return false
	_got(id)
	return true


## Takes the finished weapon out of the Schmelzofen.
static func collect_forge() -> String:
	var id: String = state().job
	if id == "" or state().job_left > 0:
		return ""
	state().job = ""
	_got(id)
	return id


## A new weapon is taken into use if it is better than the old one.
static func _got(id: String) -> void:
	state().weapons[id] = 0
	var slot: String = EconomyData.WEAPONS[id].slot
	var now: String = state()[slot]
	if now == "" or bonus_at(id, 0) > bonus_at(now, state().weapons[now]):
		state()[slot] = id


static func refine(id: String) -> bool:
	if not owned(id):
		return false
	var cost := refine_cost(id)
	if cost.is_empty() or not _pay_for(id, cost):
		return false
	state().weapons[id] += 1
	return true


static func equip(id: String) -> void:
	if owned(id):
		state()[EconomyData.WEAPONS[id].slot] = id


## Weapon in use for a fighting style, "" = the old one. Never in versus.
static func weapon(style: String) -> String:
	return "" if VersusData.on() else String(state().get(style, ""))


static func damage_mult(style: String) -> float:
	var id := weapon(style)
	return 1.0 if id == "" else 1.0 + bonus_at(id, state().weapons[id])


static func has_trait(style: String, which: String) -> bool:
	var id := weapon(style)
	return id != "" and EconomyData.WEAPONS[id].get("trait", "") == which
