class_name World
extends RefCounted
## The whole match as plain data, stepped 60 times a second. It never touches a
## node, so it runs the same in the game, in a test and (later) on a server.
## Everything the player should see or hear leaves through `event`.

signal event(what: String, d: Dictionary)

const DT := 1.0 / 60.0
## How many blows each of these basic attacks has before it starts over.
const CHAIN := {"doorsteel": 3, "twin_knives": 4, "longbow": 2}
const WAVE_EVERY := 24.0
const COLOSSUS_FIRST := 150.0
const COLOSSUS_AGAIN := 200.0
const FONT_EVERY := 40.0
const LAST_HOUR := 345.0
## Seconds between the pulses of a spell that strikes more than once.
const PULSE := 0.42
## What a Lanternkeeper's spark on a champion gives back to a friend.
const SHARED_LIGHT := 17.0
## An ember falls on one flank, then the other. Whoever holds the ground takes it.
const EMBER_FIRST := 70.0
const EMBER_EVERY := 115.0
const EMBER_WARN := 10.0
const EMBER_REACH := 3.4
const EMBER_HOLD := 2.4
const EMBER_TIME := 45.0
## From here both Oathstones crack by themselves, so no match runs forever.
const CRACK_AT := 900.0

class Bolt:
	extends RefCounted
	var id := 0
	var team := 0
	var owner := 0
	var ability: Ability
	var pos := Vector2.ZERO
	var last_pos := Vector2.ZERO
	var dir := Vector2.ZERO
	var left := 0.0
	var power := 1.0
	var target := 0
	var hits: Array[int] = []

class Zone:
	extends RefCounted
	var id := 0
	var team := 0
	var owner := 0
	var ability: Ability
	var pos := Vector2.ZERO
	var t := 0.0
	var strikes := 1
	var linger := 0.0

## What someone asked of their team, and for how long it holds.
class Plea:
	extends RefCounted
	var by := 0
	var fall_back := false
	var at := Vector2.ZERO
	var target := 0  ## An enemy to strike, or 0.
	var until := 0.0

const PLEA_TIME := 9.0

var practice := false  ## Targets instead of foes, and no war around them.
var pleas: Array = [null, null]
var hushed := PackedFloat32Array([0.0, 0.0])  ## No bot speaks before this.
var time := 0.0
var units: Array[Unit] = []
var by_id := {}
var champions: Array[Unit] = []
var bolts: Array[Bolt] = []
var zones: Array[Zone] = []
var towers: Array = [[], []]
var cores: Array[Unit] = []
var score := PackedInt32Array([0, 0])
var winner := -1
var colossus: Unit  ## The wild one, while it sleeps in the court.
## Until then a tower's old wards hold and it takes less than half the damage, so nobody
## loses one before the first real fight.
const BRACED := 180.0
## What happened, for the results screen: big moments, and who was ahead every LEAD_EVERY seconds.
const LEAD_EVERY := 10.0
var story: Array[Dictionary] = []
var leads := PackedFloat32Array()
var marching: Unit  ## The one that walks for a team.
## A takedown or a fallen tower fires up a team's soldiers until this time.
var rally := PackedFloat32Array([0.0, 0.0])
var _heart := Vector2.ZERO  ## Middle of the zone that is striking now.
var colossus_at := COLOSSUS_FIRST
var font_at := 30.0
var ember_at := EMBER_FIRST
var ember_spot := Field.EMBERS[0]
## 0 waiting, 1 on its way down, 2 burning on the ground.
var ember := 0
var ember_team := -1  ## Who is taking it, and how far along (0 to 1).
var ember_hold := 0.0
var first_blood := false
var rng := RandomNumberGenerator.new()
var skill := 1.0

var _next_id := 1
var _wave_at := 4.0
var _wave := 0
var _odd := false


func start(lineups: Array, random_seed: int, player_slot := 0) -> void:
	Field.setup()
	rng.seed = random_seed
	for team in 2:
		var side := side_of(team)
		for i in Field.TOWERS.size():
			var at := Field.TOWERS[i]
			var t := _spawn(Unit.Kind.TOWER, "tower", team, Vector2(at.x, at.y * side))
			t.label = "Outer tower" if i == 0 else "Inner tower"
			towers[team].append(t)
		var c := _spawn(Unit.Kind.CORE, "core", team, Vector2(Field.CORE.x, Field.CORE.y * side))
		c.label = "Oathstone"
		cores.append(c)
	for team in 2:
		for i in lineups[team].size():
			var key: String = lineups[team][i]
			var at := Vector2((i - 1) * 2.6, Field.SPAWN.y * side_of(team))
			var u := _spawn(Unit.Kind.CHAMPION, key, team, at)
			var d: Dictionary = Kits.CHAMPIONS[key]
			u.label = d.title
			u.kit = Kits.abilities(key)
			u.is_bot = not (team == 0 and i == player_slot)
			u.brain = Bot.new(self, u, i)
			champions.append(u)


## One champion at full strength, and three targets between the towers.
func start_practice(key: String, random_seed: int) -> void:
	practice = true
	start([[key], Kits.sides(key, random_seed)[1]], random_seed)
	var u := champions[0]
	u.pos = Vector2(0, 9)
	u.last_pos = u.pos
	u.xp = 1e6
	_gain_xp(u, 0.0)
	for i in 3:
		var t := champions[1 + i]
		t.home = Vector2((i - 1) * 4.5, -3.0 - absf(i - 1.0) * 2.0)
		t.pos = t.home
		t.last_pos = t.home


## The targets stand still, but the middle one paces, to teach leading a shot.
func _target_order(u: Unit) -> Unit.Command:
	var c := Unit.Command.new()
	c.aim = champions[0].pos
	var post := u.home
	if u == champions[2]:
		post.x += sin(time * 0.9) * 3.0
	c.move = (post - u.pos).limit_length(1.0) if u.pos.distance_to(post) > 0.3 else Vector2.ZERO
	return c


## +1 for Oath (its base is at +y), -1 for Ruin.
static func side_of(team: int) -> float:
	return 1.0 if team == 0 else -1.0


## Bots hold the World and the World holds them; this lets both go.
func close() -> void:
	for u in champions:
		u.brain.w = null
		u.brain = null


func unit(id: int) -> Unit:
	return by_id.get(id)


func _spawn(kind: Unit.Kind, key: String, team: int, at: Vector2) -> Unit:
	var u := Unit.new()
	u.id = _next_id
	_next_id += 1
	u.kind = kind
	u.key = key
	u.team = team
	u.pos = at
	u.last_pos = at
	u.home = at
	u.face(Vector2(0, -side_of(team)))
	var d: Dictionary = Kits.CHAMPIONS[key] if kind == Unit.Kind.CHAMPION else Kits.UNITS[key]
	u.base_hp = d.hp
	u.base_speed = d.speed
	u.radius = d.radius
	if kind != Unit.Kind.CHAMPION and Kits.attack(key):
		u.kit = [Kits.attack(key)]
	u.max_hp = d.hp
	u.hp = d.hp
	units.append(u)
	by_id[u.id] = u
	event.emit("spawn", {"unit": u})
	return u


# --- The tick ---------------------------------------------------------------

## `orders` maps a unit id to its Command. Champions without one play themselves.
func step(orders := {}) -> void:
	if winner >= 0:
		return
	time += DT
	if time >= leads.size() * LEAD_EVERY:
		leads.append(lead())
	if not practice:
		_waves()
		_wild()
	if time > CRACK_AT and not practice:
		_crack()
		if winner >= 0:
			return
	for u in units:
		u.last_pos = u.pos
		if u.alive:
			_timers(u)
		elif u.is_champion():
			u.respawn -= DT
			_recover(u)
			if u.respawn <= 0.0:
				_revive(u)
	# Every other tick runs backwards, so neither team always acts first.
	_odd = not _odd
	var count := units.size()
	for i in count:
		var u := units[count - 1 - i if _odd else i]
		if not u.alive:
			continue
		match u.kind:
			Unit.Kind.CHAMPION:
				_run_champion(u, orders[u.id] if orders.has(u.id) else (_target_order(u) if practice else u.brain.think()))
			Unit.Kind.TOWER:
				_run_tower(u)
			Unit.Kind.MINION, Unit.Kind.COLOSSUS:
				_run_soldier(u)
		_move(u)
	_separate()
	_step_bolts()
	_step_zones()
	_sweep()


## Abilities come back at the same pace whether their owner stands or has fallen.
func _recover(u: Unit) -> void:
	var pace := DT * (1.35 if u.ember_t > 0.0 else 1.0)
	for i in 5:
		u.cooldowns[i] = maxf(0.0, u.cooldowns[i] - (DT * 4.0 if practice and i > 0 else pace))


## Walking is not the game: out of a fight a champion runs, and fastest from home.
func _stride(u: Unit) -> void:
	u.calm_t += DT
	u.launch_t -= DT
	if u.pos.distance_to(u.home) < 9.0:
		u.launch_t = 4.0
	var want := 0.0
	if minf(u.hurt_t, u.calm_t) > 3.0:
		want = 0.8 if u.launch_t > 0.0 else 0.45
	u.run = move_toward(u.run, want, DT * 0.6) if want > 0.0 else 0.0


func _timers(u: Unit) -> void:
	_recover(u)
	u.stun_t -= DT
	u.root_t -= DT
	u.slow_t -= DT
	u.guard_t -= DT
	u.haste_t -= DT
	u.inscribed_t -= DT
	u.keen_t -= DT
	u.struck_champion_t -= DT
	u.defy_cd -= DT
	u.ember_t -= DT
	u.hurt_t += DT
	u.quarry_t -= DT
	if u.quarry_t <= 0.0:
		u.quarry = 0
	u.shield_t -= DT
	if u.shield_t <= 0.0:
		u.shield = 0.0
	u.swing_t -= DT
	if u.swing_t <= 0.0:
		u.swing = 0
	if u.burn_t > 0.0:
		u.burn_t -= DT
		_hurt(unit(u.burn_by), u, u.burn * DT, null)
	if u.is_champion() and u.alive:
		_stride(u)
		var regen := 0.0
		if u.hurt_t > 6.0:
			regen = 0.022 * u.mod("regen")
		if practice:
			regen = 0.5 if u.hurt_t > 2.5 else 0.0
		elif u.pos.distance_to(u.home) < 9.0:
			regen = 0.22
		u.hp = minf(u.max_hp, u.hp + u.max_hp * regen * DT)
		_gain_xp(u, 2.2 * DT)
	elif u.kind == Unit.Kind.COLOSSUS and u.team == 2 and u.hurt_t > 7.0:
		u.hp = minf(u.max_hp, u.hp + 120.0 * DT)
	if u.expires > 0.0 and time > u.expires:
		_kill(null, u)


# --- Champions --------------------------------------------------------------

func _run_champion(u: Unit, c: Unit.Command) -> void:
	if c.vow > 0:
		take_vow(u, c.vow - 1)
	if c.plea > 0:
		_ask(u, c.plea == 2, c.aim)
	var move := c.move.limit_length(1.0)
	var busy := u.acting != null
	if u.can_act() and not (busy and u.act_released):
		u.face(c.aim - u.pos)
	if c.recall and not busy and u.recall_t <= 0.0 and u.pos.distance_to(u.home) > 9.0:
		u.recall_t = 5.0
		event.emit("recall", {"unit": u})
	if u.recall_t > 0.0:
		if move.length_squared() > 0.04 or c.press or u.hurt_t < 0.1 or u.stun_t > 0.0:
			u.recall_t = 0.0
			event.emit("recall_stop", {"unit": u})
		else:
			u.recall_t -= DT
			if u.recall_t <= 0.0:
				var from := u.pos
				u.pos = u.home
				u.last_pos = u.home
				u.face(-u.home)
				event.emit("recall_done", {"unit": u, "from": from})
	# A press during another action is kept for a moment, so inputs never vanish.
	for slot in range(4, -1, -1):
		if c.press & (1 << slot) and u.unlocked(slot) and u.cooldowns[slot] < 0.25:
			if slot > 0 or u.queued <= 0:
				u.queued = slot
				u.queued_t = 0.25
			break
	u.queued_t -= DT
	if u.queued_t <= 0.0:
		u.queued = -1
	_act(u, c.aim, move)
	if u.queued >= 0 and u.can_act() and u.cooldowns[u.queued] <= 0.0:
		var slot := u.queued
		# Escapes cancel a recovery. Nothing cancels a windup.
		var free := u.acting == null or (u.act_released and slot > 0 and u.kit[slot].ai == "escape")
		if free and not (u.root_t > 0.0 and u.kit[slot].shape in [Ability.Shape.DASH, Ability.Shape.BLINK]):
			u.queued = -1
			_begin(u, slot, c.aim)
	u.velocity = move * u.speed() if u.can_act() and u.root_t <= 0.0 else Vector2.ZERO


## Calls to the team. Allies who can come say so; the badly hurt say no.
func _ask(u: Unit, fall_back: bool, at: Vector2) -> void:
	var old: Plea = pleas[u.team]
	if old and old.by == u.id and time < old.until - PLEA_TIME + 1.0:
		return
	var p := Plea.new()
	p.by = u.id
	p.fall_back = fall_back
	p.until = time + PLEA_TIME
	p.at = at if at.distance_to(u.pos) < 45.0 else u.pos + (at - u.pos).normalized() * 45.0
	if fall_back:
		p.at = u.home
		for t: Unit in towers[u.team]:
			if t.alive:
				p.at = t.pos + Vector2(0, 5.0 * side_of(u.team))
				break
	else:
		for e in units:
			if e.team != u.team and e.alive and e.is_champion() and e.pos.distance_to(at) < 1.6:
				p.target = e.id
				p.at = e.pos
	pleas[u.team] = p
	event.emit("plea", {"unit": u, "plea": p})
	for f in champions:
		if f.team == u.team and f != u and f.alive and f.is_bot:
			event.emit("answer", {"unit": f, "yes": fall_back or f.hp > f.max_hp * 0.3})


func plea_for(u: Unit) -> Plea:
	var p: Plea = pleas[u.team]
	return p if p and time < p.until and p.by != u.id else null


func _begin(u: Unit, slot: int, aim: Vector2) -> void:
	var a := u.kit[slot]
	u.acting = a
	u.act_slot = slot
	u.act_t = 0.0
	u.act_released = false
	u.act_aim = aim
	u.recall_t = 0.0
	u.calm_t = 0.0
	if CHAIN.has(a.id):
		u.swing = u.swing % int(CHAIN[a.id]) + 1
		u.swing_t = 2.5 if a.tag == "third_swing" else 1.6
	if not (u.is_champion() and u.pos.distance_to(u.home) < 0.0):
		u.cooldowns[slot] = u.cooldown_of(slot)
	event.emit("begin", {"unit": u, "ability": a, "slot": slot})


func _act(u: Unit, aim: Vector2, move := Vector2.ZERO) -> void:
	if u.acting == null:
		return
	if u.stun_t > 0.0:
		if not u.act_released:
			event.emit("broken", {"unit": u})
		u.acting = null
		return
	u.act_t += DT
	if not u.act_released:
		u.act_aim = aim
		if u.act_t >= u.acting.windup:
			u.act_released = true
			_release(u, u.acting, aim, move)
	elif u.act_t >= u.acting.windup + u.acting.recover and u.dash_left <= 0.0:
		u.acting = null


func _release(u: Unit, a: Ability, aim: Vector2, move: Vector2) -> void:
	var to := aim - u.pos
	var dir := to.normalized() if to.length() > 0.05 else u.facing()
	var power := 1.0
	var big := false
	if a.tag == "third_swing" and u.swing == 3:
		power = 1.5
		big = true
	if a.basic and u.keen_t > 0.0 and a.shape == Ability.Shape.BOLT:
		power *= 1.4
		u.keen_t = 0.0
		big = true
	if a.basic and u.keen_t > 0.0 and a.shape == Ability.Shape.ARC:
		power *= 1.6
		u.keen_t = 0.0
		big = true
	event.emit("release", {"unit": u, "ability": a, "dir": dir, "aim": aim, "big": big})
	match a.shape:
		Ability.Shape.BOLT:
			for i in a.fan:
				var b := Bolt.new()
				b.id = _next_id
				_next_id += 1
				b.team = u.team
				b.owner = u.id
				b.ability = a
				b.dir = dir.rotated(deg_to_rad((i - (a.fan - 1) * 0.5) * a.fan_gap))
				b.pos = u.pos + b.dir * (u.radius * 0.5)
				b.last_pos = b.pos
				b.left = a.reach
				b.power = power
				if u.kind != Unit.Kind.CHAMPION:
					b.target = u.target
				bolts.append(b)
				event.emit("bolt", {"bolt": b, "big": big})
			if a.id == "longbow" and u.swing == 2 and move.length() > 0.3:
				_slip(u, move.normalized(), 2.0, 11.0)
		Ability.Shape.ARC:
			var reach := a.reach * (1.15 if big else 1.0)
			var half := deg_to_rad(a.arc * (1.35 if big else 1.0)) * 0.5
			var struck := false
			for t in enemies_near(u.team, u.pos, reach):
				var d := t.pos - u.pos
				if absf(dir.angle_to(d)) <= half + atan2(t.radius, maxf(d.length(), 0.3)):
					_strike(u, t, a, power, dir, big)
					struck = true
			if struck:
				event.emit("connect", {"unit": u, "ability": a, "big": big})
			if a.id == "twin_knives":
				_step_in(u, dir, reach)
		Ability.Shape.DASH:
			var way := move.normalized() if a.tag == "free_dash" and move.length() > 0.1 else dir
			u.dash_dir = way
			u.dash_left = a.reach
			u.dash_speed = a.speed
			u.dash_hits.clear()
			if a.tag == "over":
				# Land on the aimed spot, or on the last open ground before it.
				u.dash_left = clampf(to.length(), 3.0, a.reach)
				while u.dash_left > 0.5 and Field.clearance(u.pos + way * u.dash_left) < u.radius:
					u.dash_left -= 0.25
				u.keen_t = 4.0
				event.emit("swing", {"unit": u, "to": u.pos + way * u.dash_left})
			if a.tag == "free_dash":
				u.keen_t = 4.0
			else:
				u.face(way)
		Ability.Shape.BLINK:
			var way := move.normalized() if move.length() > 0.1 else dir
			var from := u.pos
			var far := a.reach
			while far > 0.5 and Field.clearance(from + way * far) < u.radius:
				far -= 0.25
			u.pos = from + way * far
			u.last_pos = u.pos
			event.emit("blink", {"unit": u, "from": from, "to": u.pos})
		Ability.Shape.ZONE:
			var z := Zone.new()
			z.id = _next_id
			_next_id += 1
			z.team = u.team
			z.owner = u.id
			z.ability = a
			z.pos = u.pos + to.limit_length(a.reach)
			z.t = a.delay
			z.strikes = a.strikes
			zones.append(z)
			event.emit("zone", {"zone": z})
		Ability.Shape.NOVA:
			for t in enemies_near(u.team, u.pos, a.radius):
				if a.damage > 0.0:
					_strike(u, t, a, power, (t.pos - u.pos).normalized())
			for f in champions:
				if (f == u or a.tag != "self_only") and f.team == u.team and f.alive and f.pos.distance_to(u.pos) <= a.radius:
					if a.guard > 0.0:
						f.guard = a.guard
						f.guard_t = a.guard_t
					if a.shield > 0.0:
						give_shield(f, a.shield * _growth(u), a.shield_t)
						f.helped_by[u.id] = time
					if a.haste > 0.0:
						f.haste = maxf(a.haste, f.haste if f.haste_t > 0.0 else 0.0)
						f.haste_t = maxf(f.haste_t, a.haste_t)
					if a.tag == "cleanse":
						f.stun_t = 0.0
						f.root_t = 0.0
						f.slow_t = 0.0
					if a.heal > 0.0:
						mend(u, f, a.heal * _growth(u))
			event.emit("nova", {"unit": u, "ability": a})


## One champion heals another. It helps most when it is nearly too late.
func mend(by: Unit, f: Unit, amount: float) -> void:
	if not f.alive:
		return
	if by.key == "lanternkeeper" and f.hp < f.max_hp * 0.4:
		amount *= 1.5
	amount = minf(amount, f.max_hp - f.hp)
	f.helped_by[by.id] = time
	if amount < 1.0:
		return
	f.hp += amount
	by.healed += amount
	event.emit("heal", {"unit": f, "by": by, "amount": amount})


## A spark that lands sends its light on to the friend who needs it most.
func _share_light(by: Unit, t: Unit) -> void:
	var worst: Unit = null
	for f in champions:
		if f.team == by.team and f.alive and f.hp < f.max_hp - 1.0 and f.pos.distance_to(by.pos) < 12.0:
			if worst == null or f.hp / f.max_hp < worst.hp / worst.max_hp:
				worst = f
	if worst:
		event.emit("light", {"from": t, "unit": worst, "by": by})
		mend(by, worst, (SHARED_LIGHT if t.is_champion() else SHARED_LIGHT * 0.5) * _growth(by))


func give_shield(u: Unit, amount: float, seconds: float) -> void:
	u.shield = maxf(u.shield, amount)
	u.shield_t = maxf(u.shield_t, seconds)
	event.emit("shield", {"unit": u})


func take_vow(u: Unit, choice: int) -> void:
	if u.offers.is_empty() or choice >= u.offers.size():
		return
	var v := u.offers[choice]
	u.vows.append(v)
	u.offers.clear()
	u.rewrite_kit()
	u.recompute()
	event.emit("vow", {"unit": u, "vow": v})
	if u.owed > 0:
		u.owed -= 1
		_offer(u)


func _offer(u: Unit) -> void:
	if not u.offers.is_empty():
		u.owed += 1
		return
	# First three that anyone can swear. Then the champion's own two against each
	# other, so taking one costs the other. Last, the great ones.
	var own: Array[String] = []
	var pool: Array[String] = []
	var great := u.vows.size() >= 2
	for v: String in Kits.VOWS:
		var d: Dictionary = Kits.VOWS[v]
		if v in u.vows or d.has("great") != great:
			continue
		if not d.has("champion"):
			pool.append(v)
		elif d.champion == u.key:
			own.append(v)
	if u.vows.size() > 0:
		u.offers.append_array(own)
	while u.offers.size() < 3:
		var pick := rng.randi_range(0, pool.size() - 1)
		u.offers.append(pool[pick])
		pool.remove_at(pick)
	event.emit("offer", {"unit": u})


func _gain_xp(u: Unit, amount: float) -> void:
	u.earned += amount
	if u.level >= Kits.MAX_LEVEL:
		return
	u.xp += amount
	while u.level < Kits.MAX_LEVEL and u.xp >= Kits.xp_to_next(u.level):
		u.xp -= Kits.xp_to_next(u.level)
		u.level += 1
		u.recompute()
		event.emit("level", {"unit": u})
		if u.level in Kits.VOW_LEVELS:
			_offer(u)


func _share_xp(killer_team: int, at: Vector2, amount: float) -> void:
	var near: Array[Unit] = []
	for c in champions:
		if c.team == killer_team and c.alive and c.pos.distance_to(at) < 24.0:
			near.append(c)
	for c in near:
		# Sharing costs less than it splits, so walking together is not a mistake.
		_gain_xp(c, amount * [1.0, 0.7, 0.55][mini(near.size(), 3) - 1])


# --- Towers, soldiers and the Colossus ---------------------------------------

func _run_tower(u: Unit) -> void:
	var a := u.kit[0]
	var t := unit(u.target)
	if t and (not t.alive or t.pos.distance_to(u.pos) > a.reach + t.radius):
		t = null
	var best := t
	# A champion who strikes a champion under the tower becomes the target.
	for c in champions:
		if c.team != u.team and c.alive and c.struck_champion_t > 0.0 and c.pos.distance_to(u.pos) < a.reach:
			best = c
			break
	if best == null:
		var score_best := 1e9
		for e in enemies_near(u.team, u.pos, a.reach):
			var s := e.pos.distance_to(u.pos) + (100.0 if e.is_champion() else 0.0)
			if s < score_best:
				score_best = s
				best = e
	var id := best.id if best else 0
	if id != u.target and best and best.is_champion():
		event.emit("tower_lock", {"unit": u, "target": best})
	u.target = id
	if u.acting:
		_act(u, best.pos if best else u.act_aim)
	elif best and u.cooldowns[0] <= 0.0:
		_begin(u, 0, best.pos)


func _run_soldier(u: Unit) -> void:
	var a := u.kit[0]
	u.velocity = Vector2.ZERO
	if u.stun_t > 0.0:
		u.acting = null
		return
	u.think_t -= DT
	if u.think_t <= 0.0:
		u.think_t = 0.25
		u.target = _soldier_target(u)
	var t := unit(u.target)
	if t and not t.alive:
		t = null
	if u.acting:
		_act(u, t.pos if t else u.act_aim)
		return
	var goal: Vector2
	if t:
		var gap := t.pos.distance_to(u.pos) - t.radius
		if gap <= a.reach * 0.92:
			u.face(t.pos - u.pos)
			if u.cooldowns[0] <= 0.0:
				_begin(u, 0, t.pos)
			return
		goal = t.pos
	elif u.team == 2:
		if u.pos.distance_to(u.home) < 0.4:
			u.face(Vector2(-1, 0))
			return
		goal = u.home
	else:
		var s := side_of(u.team)
		goal = Vector2(u.lane_x, u.pos.y - 6.0 * s)
		if absf(u.pos.x) > Field.LANE - 0.5 and absf(u.pos.y) < 56.0:
			# Walk out of the court to the lane before turning to the enemy.
			goal = Vector2(0, 11.0 * signf(u.pos.y + 0.01)) if absf(u.pos.y) > 8.0 and absf(u.pos.y) < 14.0 else Vector2(u.pos.x, 11.0 * (1.0 if u.pos.y >= 0.0 else -1.0))
	var dir := (goal - u.pos).normalized()
	for list: Array in towers:
		for w: Unit in list:
			var d := u.pos - w.pos
			var room := w.radius + u.radius + 1.0
			if w.alive and w != t and d.length() < room + 1.0:
				var around := Vector2(-d.y, d.x).normalized()
				dir = (dir + around * signf(around.dot(dir) + 0.01) + d.normalized() * 0.5).normalized()
	u.face(u.facing().lerp(dir, 0.15))
	u.velocity = dir * u.speed() * (1.12 if u.kind == Unit.Kind.MINION and rallied(u.team) else 1.0)


func _soldier_target(u: Unit) -> int:
	var wild := u.team == 2
	var siege := u.kind == Unit.Kind.COLOSSUS and not wild
	var sight := 11.0
	if wild and u.pos.distance_to(u.home) > 13.0:
		return 0
	var best := 0
	var best_s := 1e9
	for e in enemies_near(u.team, u.pos, sight):
		if e.team == 2 or (wild and (not e.is_champion() or u.hurt_t > 6.0)):
			continue
		if e.kind == Unit.Kind.CORE and not core_open(e.team):
			continue
		if e.kind == Unit.Kind.TOWER and not tower_open(e):
			continue
		var s := e.pos.distance_to(u.pos)
		if siege:
			s += 0.0 if e.is_structure() else 6.0
		elif e.is_champion():
			s += -4.0 if e.struck_champion_t > 0.0 else 3.0
		elif e.is_structure():
			s += 2.0
		if e.id == u.target:
			s -= 1.0
		if s < best_s:
			best_s = s
			best = e.id
	return best


func _waves() -> void:
	if time < _wave_at:
		return
	_wave_at += WAVE_EVERY
	_wave += 1
	for team in 2:
		var s := side_of(team)
		var melee := 3 + (1 if time > 300.0 else 0)
		for i in melee + 2:
			var front := i < melee
			var key := "soldier" if front else "acolyte"
			var x: float = (i - (melee - 1) * 0.5) * 1.5 if front else (i - melee - 0.5) * 2.2
			var u := _spawn(Unit.Kind.MINION, key, team, Vector2(x, (59.0 if front else 61.0) * s))
			u.lane_x = clampf(x, -3.0, 3.0)
			u.base_hp *= 1.0 + 0.06 * minf(time / 60.0, 12.0)
			u.max_hp = u.base_hp
			u.hp = u.base_hp
	event.emit("wave", {"n": _wave})


func _wild() -> void:
	if time > colossus_at and colossus == null:
		colossus = _spawn(Unit.Kind.COLOSSUS, "colossus", 2, Field.COURT)
		colossus.label = "Bound Colossus"
		colossus.face(Vector2(-1, 0))
		colossus.base_hp += 220.0 * time / 60.0
		colossus.max_hp = colossus.base_hp
		colossus.hp = colossus.base_hp
		colossus.hurt_t = 99.0
		event.emit("colossus", {"unit": colossus})
	if time > font_at:
		for c in champions:
			if c.alive and c.pos.distance_to(Field.FONT) < 3.4 and (c.hp < c.max_hp * 0.98 or not c.is_bot):
				font_at = time + FONT_EVERY
				c.hp = minf(c.max_hp, c.hp + c.max_hp * 0.35)
				c.haste = 0.3
				c.haste_t = 4.0
				event.emit("font", {"unit": c})
				break
	if marching and not marching.alive:
		marching = null
	_step_ember()
	if absf(time - LAST_HOUR) < DT * 0.5:
		event.emit("last_hour", {})


## Both sides hear it coming. It is taken by standing in its light with no foe there.
func _step_ember() -> void:
	if ember == 0:
		if time > ember_at - EMBER_WARN:
			ember = 1
			event.emit("ember_soon", {"at": ember_spot})
		return
	if ember == 1:
		if time > ember_at:
			ember = 2
			ember_team = -1
			ember_hold = 0.0
			event.emit("ember", {"at": ember_spot})
		return
	var here := [0, 0]
	for c in champions:
		if c.alive and c.pos.distance_to(ember_spot) < EMBER_REACH + c.radius:
			here[c.team] += 1
	if here[0] > 0 and here[1] > 0:
		return
	var by := 0 if here[0] > 0 else (1 if here[1] > 0 else -1)
	if by < 0 or (ember_team >= 0 and by != ember_team):
		ember_hold = maxf(0.0, ember_hold - DT / EMBER_HOLD)
		if ember_hold <= 0.0:
			ember_team = by
		return
	ember_team = by
	ember_hold += DT / EMBER_HOLD * (1.0 + 0.4 * (here[by] - 1))
	if ember_hold < 1.0:
		return
	for c in champions:
		if c.team == by:
			if c.alive and c.pos.distance_to(ember_spot) < EMBER_REACH + c.radius:
				c.embers += 1
			c.ember_t = EMBER_TIME
			_gain_xp(c, 45.0)
	story.append({"t": time, "what": "ember", "team": by})
	event.emit("ember_taken", {"team": by, "at": ember_spot})
	ember = 0
	ember_at = time + EMBER_EVERY
	ember_spot = Field.EMBERS[1 if ember_spot == Field.EMBERS[0] else 0]


## A whole stone lasts under six minutes, and each lost tower makes it go faster.
func _crack() -> void:
	if time - DT <= CRACK_AT:
		event.emit("crack", {})
	var first: Unit = null
	for core in cores:
		var lost := 0
		for t: Unit in towers[core.team]:
			lost += 0 if t.alive else 1
		core.hp -= core.max_hp * (0.003 + 0.0012 * lost) * DT
		if core.hp <= 0.0 and (first == null or core.hp < first.hp):
			first = core
	if first:
		_kill(null, first)


## How much harder soldiers hit structures as the match runs long, so it ends.
func tide() -> float:
	return 1.0 + clampf((time - LAST_HOUR) / 60.0, 0.0, 8.0) * 0.7


# --- Movement ---------------------------------------------------------------

func _move(u: Unit) -> void:
	if u.is_structure():
		return
	if u.dash_left > 0.0:
		_step_dash(u)
		return
	# A swing cut short over a wall still has to come down on open ground.
	if u.velocity != Vector2.ZERO or (u.keen_t > 0.0 and Field.clearance(u.pos) < 0.0):
		u.pos = Field.push_out(u.pos + u.velocity * DT, u.radius)


## The feet of the knives: each cut closes the gap, the fourth goes right through.
func _step_in(u: Unit, dir: Vector2, reach: float) -> void:
	var near: Unit = null
	for t in enemies_near(u.team, u.pos, reach + 0.8):
		if t.is_structure() or absf(dir.angle_to(t.pos - u.pos)) > 1.1:
			continue
		if near == null or t.pos.distance_to(u.pos) < near.pos.distance_to(u.pos):
			near = t
	if near == null:
		return
	var way := near.pos - u.pos
	var gap := way.length() - near.radius - u.radius
	if u.swing == 4 and near.is_champion():
		var far := way.length() + near.radius + u.radius + 0.3
		if Field.clearance(u.pos + way.normalized() * far) > u.radius:
			_slip(u, way.normalized(), far, 17.0)
			u.behind_id = near.id
			u.behind_until = time + 1.0
			event.emit("crossed", {"unit": u, "over": near})
	elif gap > 0.25:
		_slip(u, way.normalized(), minf(gap - 0.1, 0.9), 9.0)


## A few quick steps that are part of an attack, not an ability of their own.
func _slip(u: Unit, way: Vector2, far: float, pace: float) -> void:
	u.dash_dir = way
	u.dash_left = far
	u.dash_speed = pace
	u.dash_hits.clear()
	event.emit("slip", {"unit": u, "way": way, "far": far, "pace": pace})


func _step_dash(u: Unit) -> void:
	var a := u.acting
	var hop := minf(u.dash_speed * DT, u.dash_left)
	u.dash_left -= hop
	var over := a != null and a.tag == "over"
	var next := u.pos + u.dash_dir * hop
	if not over:
		next = Field.push_out(next, u.radius)
	if next.distance_to(u.pos) < hop * 0.35:
		u.dash_left = 0.0
	u.pos = next
	if a == null or a.damage <= 0.0 or a.basic:
		return
	for t in enemies_near(u.team, u.pos, a.width + 0.3):
		if t.id in u.dash_hits:
			continue
		u.dash_hits.append(t.id)
		_strike(u, t, a, 1.0, u.dash_dir)
		event.emit("connect", {"unit": u, "ability": a, "big": true})
		if a.tag not in ["pass_through", "last_debt", "plough"] and (t.is_champion() or t.is_structure() or t.kind == Unit.Kind.COLOSSUS):
			u.dash_left = 0.0


func _separate() -> void:
	var n := units.size()
	for i in n:
		var a := units[i]
		if not a.alive:
			continue
		for j in range(i + 1, n):
			var b := units[j]
			var room := a.radius + b.radius
			var dy := a.pos.y - b.pos.y
			if dy > room or dy < -room or not b.alive:
				continue
			var d := a.pos - b.pos
			var l := d.length()
			if l >= room or a.dash_left > 0.0 or b.dash_left > 0.0:
				if not (l < room and (a.is_structure() or b.is_structure())):
					continue
			var fix := (d / l if l > 0.01 else Vector2(1, 0)) * (room - l)
			var wa := 0.0 if a.is_structure() else (0.15 if a.kind == Unit.Kind.COLOSSUS else (0.35 if a.is_champion() else 1.0))
			var wb := 0.0 if b.is_structure() else (0.15 if b.kind == Unit.Kind.COLOSSUS else (0.35 if b.is_champion() else 1.0))
			if wa + wb <= 0.0:
				continue
			var give := 1.0 if a.is_structure() or b.is_structure() else 0.3
			if a.team == b.team and a.is_champion() and b.is_champion():
				give = 0.03  # allies slip past each other, and drift apart at rest
			if wa > 0.0:
				a.pos = Field.push_out(a.pos + fix * give * wa / (wa + wb), a.radius)
			if wb > 0.0:
				b.pos = Field.push_out(b.pos - fix * give * wb / (wa + wb), b.radius)


# --- Shots and zones --------------------------------------------------------

func _step_bolts() -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b := bolts[i]
		b.last_pos = b.pos
		var homing := unit(b.target)
		if homing and homing.alive:
			b.dir = (homing.pos - b.pos).normalized()
			b.left = 5.0
		elif b.target:
			b.target = 0
			b.left = minf(b.left, 3.0)
		var hop := minf(b.ability.speed * DT, b.left)
		b.left -= hop
		var next := b.pos + b.dir * hop
		var done := b.left <= 0.0
		if homing == null and Field.clearance(next) < 0.05:
			done = true
			event.emit("wall_hit", {"bolt": b, "at": next})
		var src := unit(b.owner)
		var first: Unit = null
		var first_d := 1e9
		for t in enemies_near(b.team, (b.pos + next) * 0.5, hop * 0.5 + b.ability.width):
			if t.id in b.hits or (homing and t != homing):
				continue
			var near := Geometry2D.get_closest_point_to_segment(t.pos, b.pos, next)
			if near.distance_to(t.pos) > t.radius + b.ability.width:
				continue
			if b.ability.pierce:
				b.hits.append(t.id)
				_strike(src, t, b.ability, b.power, b.dir)
			elif b.pos.distance_to(t.pos) < first_d:
				first_d = b.pos.distance_to(t.pos)
				first = t
		if first:
			_strike(src, first, b.ability, b.power, b.dir)
			next = first.pos - b.dir * first.radius
			done = true
		b.pos = next
		if done:
			event.emit("bolt_end", {"bolt": b, "hit": first})
			bolts.remove_at(i)


func _step_zones() -> void:
	for i in range(zones.size() - 1, -1, -1):
		var z := zones[i]
		var a := z.ability
		if a.tag == "follow":
			var by := unit(z.owner)
			if by and by.alive:
				z.pos = by.pos
		z.t -= DT
		if z.linger > 0.0:
			z.linger -= DT
			for t in enemies_near(z.team, z.pos, a.radius):
				if not t.is_structure():
					_slow(t, a.slow, 0.25)
			if z.linger <= 0.0:
				event.emit("zone_end", {"zone": z})
				zones.remove_at(i)
			continue
		if z.t > 0.0:
			continue
		z.strikes -= 1
		event.emit("burst", {"zone": z})
		var src := unit(z.owner)
		_heart = z.pos
		for t in enemies_near(z.team, z.pos, a.radius):
			_strike(src, t, a, 1.0, (t.pos - z.pos).normalized())
		if a.heal > 0.0 and src:
			for f in champions:
				if f.team == z.team and f.alive and f.pos.distance_to(z.pos) <= a.radius + f.radius:
					mend(src, f, a.heal * _growth(src))
		if z.strikes > 0:
			z.t = PULSE
		elif a.linger > 0.0:
			z.linger = a.linger
		else:
			event.emit("zone_end", {"zone": z})
			zones.remove_at(i)


# --- Damage -----------------------------------------------------------------

func _growth(u: Unit) -> float:
	return 1.0 + 0.075 * (u.level - 1)


func tower_open(t: Unit) -> bool:
	var list: Array = towers[t.team]
	return t == list[0] or not list[0].alive


func core_open(team: int) -> bool:
	return not towers[team][0].alive and not towers[team][1].alive


## An ability landing on a target: damage, then whatever else it does.
func _strike(src: Unit, t: Unit, a: Ability, power: float, dir: Vector2, big := false) -> void:
	if src == null or not t.alive:
		return
	if (t.kind == Unit.Kind.TOWER and not tower_open(t)) or (t.kind == Unit.Kind.CORE and not core_open(t.team)):
		event.emit("blocked", {"unit": t, "by": src})
		return
	var amount := a.damage * power
	if src.is_champion():
		amount *= _growth(src) * (1.2 if src.ember_t > 0.0 else 1.0) * src.mod("damage") * (src.mod("basic") if a.basic else src.mod("skill"))
		if t.is_structure():
			amount *= src.mod("siege") * (0.75 if a.basic else 0.45)
			if not _soldiers_near(src.team, t.pos):
				amount *= 0.35
		elif t.is_champion():
			amount *= src.mod("duel") * (src.mod("execute") if t.hp < t.max_hp * 0.5 else src.mod("opener"))
			match a.tag:
				"seam", "pass_through", "last_debt":
					if a.tag == "pass_through":
						src.behind_id = t.id
						src.behind_until = time + 1.3
					# The first cuts after passing through a foe count as from behind.
					if (t.pos - src.pos).normalized().dot(t.facing()) > 0.35 or (a.tag == "seam" and src.behind_id == t.id and time < src.behind_until):
						amount *= 1.35
						event.emit("seam", {"unit": t, "by": src})
					if a.tag == "last_debt":
						amount *= 2.0 - t.hp / t.max_hp
				"inscribe":
					t.inscribed_t = 5.0
				"read_clause":
					if t.inscribed_t > 0.0:
						t.inscribed_t = 0.0
						amount *= 1.6
						give_shield(src, 110.0 * _growth(src), 3.5)
						event.emit("clause", {"unit": t, "by": src})
				"quarry":
					t.quarry = mini(3, t.quarry + 1)
					t.quarry_t = 6.0
				"spend_quarry":
					amount *= 1.0 + 0.25 * t.quarry
					t.quarry = 0
	elif src.kind == Unit.Kind.MINION:
		amount *= 1.0 + 0.05 * time / 60.0
		if t.is_structure():
			amount *= 1.5 * tide()
		elif t.is_champion():
			amount *= 0.75
	elif src.kind == Unit.Kind.COLOSSUS and src.team != 2:
		amount *= 3.0 * tide() if t.is_structure() else 0.8
	elif src.kind == Unit.Kind.TOWER and not t.is_champion():
		amount *= 1.35 if t.kind == Unit.Kind.MINION else 1.0
	_hurt(src, t, amount, a, big)
	if not t.alive or t.is_structure():
		return
	if a.tag == "share_light":
		_share_light(src, t)
	var firm := t.kind == Unit.Kind.COLOSSUS
	if a.stun > 0.0 and not firm:
		t.stun_t = maxf(t.stun_t, a.stun)
		t.dash_left = 0.0
		event.emit("stun", {"unit": t, "t": a.stun})
	if a.tag == "hook" and not firm:
		_drag(t, src, src.pos + (t.pos - src.pos).normalized() * (src.radius + t.radius + 0.9))
		src.keen_t = 4.0
	elif a.tag == "gather" and not firm:
		_drag(t, src, t.pos - dir * maxf(0.0, dir.dot(t.pos - _heart) - 0.8))
	if a.root > 0.0 and not firm:
		t.root_t = maxf(t.root_t, a.root)
	if a.slow > 0.0:
		_slow(t, a.slow, a.slow_t)
	if big and a.tag == "third_swing":
		_slow(t, 0.3, 1.0)
	if a.push > 0.0 and not firm:
		var goal := t.pos + dir * a.push
		t.pos = Field.push_out(goal, t.radius) if Field.clear_line(t.pos, goal, t.radius * 0.5) else t.pos
	if a.basic and src.is_champion():
		if src.mods.has("burn"):
			t.burn = amount * src.mods.burn / 3.0
			t.burn_t = 3.0
			t.burn_by = src.id
		if src.mods.has("echo"):
			src.echo_count += 1
			if src.echo_count % 4 == 0:
				event.emit("echo", {"at": t.pos, "by": src})
				for e in enemies_near(src.team, t.pos, 3.2):
					_hurt(src, e, amount * 0.7, null)


## Hauls a body to a spot on the end of a chain.
func _drag(t: Unit, by: Unit, to: Vector2) -> void:
	var way := to - t.pos
	if not t.alive or way.length() < 0.3:
		return
	t.acting = null
	t.recall_t = 0.0
	t.dash_dir = way.normalized()
	t.dash_left = way.length()
	t.dash_speed = 24.0
	event.emit("drag", {"unit": t, "by": by})


func _slow(t: Unit, amount: float, seconds: float) -> void:
	if t.slow_t <= 0.0 or amount >= t.slow:
		t.slow = amount
		t.slow_t = maxf(t.slow_t, seconds)


func _hurt(src: Unit, t: Unit, amount: float, a: Ability, big := false) -> void:
	if not t.alive or amount <= 0.0 or winner >= 0:
		return
	if t.kind == Unit.Kind.TOWER and not tower_open(t) or t.kind == Unit.Kind.CORE and not core_open(t.team):
		return
	amount *= t.mod("taken")
	if t.kind == Unit.Kind.TOWER and time < BRACED and not practice:
		amount *= 0.45
	if t.guard_t > 0.0:
		amount *= 1.0 - t.guard
	t.hurt_t = 0.0
	t.endured += amount
	if src and src.is_champion():
		src.dealt += amount
		if t.is_champion():
			src.dealt_champions += amount
			var how := a.id if a else "vows"
			src.dealt_by[how] = src.dealt_by.get(how, 0.0) + amount
			t.hurt_by[src.id] = time
			src.struck_champion_t = 2.0
			if t.mods.has("thorns") and a != null:
				_hurt(t, src, amount * t.mods.thorns, null)
		if src.mods.has("leech") and src.alive:
			src.hp = minf(src.max_hp, src.hp + amount * src.mods.leech * (1.0 if t.is_champion() else 0.375))
	var soaked := minf(t.shield, amount)
	t.shield -= soaked
	t.hp -= amount - soaked
	if a != null:
		event.emit("hit", {"unit": t, "by": src, "amount": amount, "ability": a, "big": big, "soaked": soaked > 0.0})
	elif src and src.is_champion() and amount > 4.0:
		event.emit("hit", {"unit": t, "by": src, "amount": amount, "ability": null, "big": false, "soaked": false})
	if t.mods.has("defy") and t.defy_cd <= 0.0 and t.hp > 0.0 and t.hp < t.max_hp * 0.35:
		t.defy_cd = 40.0
		give_shield(t, t.max_hp * t.mods.defy, 4.0)
	if t.hp <= 0.0:
		_kill(src, t)


func _kill(src: Unit, t: Unit) -> void:
	t.alive = false
	t.hp = 0.0
	t.acting = null
	t.dash_left = 0.0
	t.recall_t = 0.0
	t.velocity = Vector2.ZERO
	event.emit("death", {"unit": t, "by": src})
	if t.is_champion():
		_champion_down(src, t)
		return
	if t.kind == Unit.Kind.COLOSSUS and t.team == 2:
		colossus = null
		colossus_at = time + COLOSSUS_AGAIN
		if src and src.team < 2:
			_share_xp(src.team, t.pos, Kits.UNITS.colossus.xp)
			var c := _spawn(Unit.Kind.COLOSSUS, "colossus", src.team, Field.push_out(t.pos, 1.6))
			c.label = "Bound Colossus"
			c.base_hp = 2600.0 + 200.0 * time / 60.0
			c.max_hp = c.base_hp
			c.hp = c.base_hp
			c.expires = time + 100.0
			marching = c
			story.append({"t": time, "what": "colossus", "team": src.team})
			event.emit("bound", {"unit": c, "team": src.team, "by": src})
		return
	if t.team < 2 and Kits.UNITS.has(t.key):
		_share_xp(1 - t.team, t.pos, Kits.UNITS[t.key].xp)
	if t.kind == Unit.Kind.TOWER:
		story.append({"t": time, "what": "tower", "team": 1 - t.team})
		event.emit("tower_down", {"unit": t, "by": src})
		_rally(1 - t.team, 14.0)
		for c in champions:
			if c.team != t.team:
				_gain_xp(c, 75.0)
	elif t.kind == Unit.Kind.CORE:
		winner = 1 - t.team
		event.emit("victory", {"team": winner})


## How far Oath is ahead (or behind, below zero), in experience earned by the whole team.
func lead() -> float:
	var sum := 0.0
	for c in champions:
		sum += c.earned if c.team == 0 else -c.earned
	return sum


## A won fight is worth ground: the soldiers push hard while the foe is short.
func _rally(team: int, seconds: float) -> void:
	if practice:
		return
	if not rallied(team):
		event.emit("rally", {"team": team})
	rally[team] = maxf(rally[team], time + seconds)


func rallied(team: int) -> bool:
	return team < 2 and rally[team] > time


func _champion_down(src: Unit, t: Unit) -> void:
	t.deaths += 1
	# Bringing down someone who was running away with it pays more.
	var bounty := 45.0 * minf(t.streak, 6.0)
	t.streak = 0
	# A side that has lost towers walks further, so it waits less.
	var lost: int = towers[t.team].filter(func(w: Unit) -> bool: return not w.alive).size() if not practice else 0
	t.respawn = maxf(minf(4.0 + time / 60.0 * 0.85 + t.level * 0.3, 18.0) - 1.25 * lost, 4.0) if not practice else 2.0
	t.stun_t = 0.0
	t.burn_t = 0.0
	var killer := src if src and src.is_champion() else null
	var helpers: Array[Unit] = []
	for id: int in t.hurt_by:
		if time - t.hurt_by[id] < 9.0:
			var h := unit(id)
			if killer == null:
				killer = h
			elif h != killer:
				helpers.append(h)
	if killer:
		for id: int in killer.helped_by:
			var h := unit(id)
			if time - killer.helped_by[id] < 6.0 and h != killer and h not in helpers:
				helpers.append(h)
	t.hurt_by.clear()
	score[1 - t.team] += 1
	_rally(1 - t.team, minf(t.respawn, 7.0))
	if killer:
		killer.kills += 1
		killer.streak += 1
		killer.best_streak = maxi(killer.best_streak, killer.streak)
		_gain_xp(killer, 90.0 + 12.0 * t.level + bounty)
		for h in helpers:
			h.assists += 1
			_gain_xp(h, 50.0 + 6.0 * t.level)
			_surge(h)
		_surge(killer)
	event.emit("kill", {"unit": t, "by": killer, "src": src, "helpers": helpers, "first": not first_blood})
	first_blood = true


## A takedown carries into the next fight: breath, speed and abilities half back.
func _surge(u: Unit) -> void:
	if not u.alive:
		return
	for i in [1, 2, 3]:
		u.cooldowns[i] *= 0.5
	u.hp = minf(u.max_hp, u.hp + (u.max_hp - u.hp) * 0.2)
	u.haste = maxf(0.3, u.haste if u.haste_t > 0.0 else 0.0)
	u.haste_t = maxf(u.haste_t, 3.0)
	event.emit("surge", {"unit": u})


## Where the fallen rise: beside their outer tower while it stands and no foe is
## near it, else at home. Losing it costs the whole team its short road back.
func rise_at(u: Unit) -> Vector2:
	if not practice:
		var t: Unit = towers[u.team][0]
		if t.alive and not champions.any(func(c: Unit) -> bool: return c.alive and c.team != u.team and c.pos.distance_to(t.pos) < 19.0):
			return Field.push_out(t.pos + Vector2(-signf(t.pos.x) * (2.6 + u.id % 3 * 1.4), 3.2 * side_of(u.team)), u.radius + 0.1)
	return u.home


func _revive(u: Unit) -> void:
	u.alive = true
	u.pos = rise_at(u)
	u.last_pos = u.pos
	u.face(Vector2(0, -side_of(u.team)))
	u.hp = u.max_hp
	u.shield = 0.0
	u.hurt_t = 99.0
	u.calm_t = 99.0
	u.run = 0.8
	u.launch_t = 4.0
	u.slow_t = 0.0
	u.root_t = 0.0
	u.guard_t = 0.0
	u.inscribed_t = 0.0
	u.quarry = 0
	u.queued = -1
	event.emit("revive", {"unit": u})


## Drops dead units that never come back.
func _sweep() -> void:
	for i in range(units.size() - 1, -1, -1):
		var u := units[i]
		if not u.alive and not u.is_champion() and not u.is_structure():
			units.remove_at(i)
			by_id.erase(u.id)


# --- Questions --------------------------------------------------------------

func enemies_near(team: int, at: Vector2, reach: float) -> Array[Unit]:
	var found: Array[Unit] = []
	for u in units:
		if u.team == team or not u.alive:
			continue
		var dy := u.pos.y - at.y
		var r := reach + u.radius
		if dy > r or dy < -r:
			continue
		if u.pos.distance_squared_to(at) <= r * r:
			found.append(u)
	return found


func _soldiers_near(team: int, at: Vector2) -> bool:
	for u in units:
		if u.team == team and u.alive and (u.kind == Unit.Kind.MINION or u.kind == Unit.Kind.COLOSSUS) and u.pos.distance_squared_to(at) < 196.0:
			return true
	return false


## How far along the lane a team's soldiers have pushed, as a y position.
func front(team: int) -> float:
	var s := side_of(team)
	var best := 58.0
	for u in units:
		if u.team == team and u.alive and u.kind != Unit.Kind.CHAMPION and not u.is_structure() and absf(u.pos.x) < Field.LANE:
			best = minf(best, u.pos.y * s)
	return best * s
