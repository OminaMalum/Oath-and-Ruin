class_name Bot
extends RefCounted
## Plays a champion through the same Command a person uses. It may only know
## what a person could see: units near its team, and the clock.

enum Plan { LANE, FIGHT, RETREAT, COLOSSUS, FONT, PLEA, EMBER }

const SIGHT := 26.0

var w: World
var u: Unit
var slot := 0
var plan := Plan.LANE

var _cmd := Unit.Command.new()
var _think := 0.0
var _foe: Unit
var _prey: Unit
var _goal := Vector2.ZERO
var _path := PackedVector2Array()
var _path_t := 0.0
var _strafe := 1.0
var _strafe_t := 0.0
var _error := Vector2.ZERO
var _aim := Vector2.ZERO
var _home := false
var _spoke := -99.0


func _init(world: World, unit: Unit, index: int) -> void:
	w = world
	u = unit
	slot = index


func think() -> Unit.Command:
	_cmd.press = 0
	_cmd.vow = 0
	_cmd.recall = false
	_think -= World.DT
	if _think <= 0.0:
		_think = 0.18 / w.skill + w.rng.randf() * 0.08
		_decide()
	_strafe_t -= World.DT
	if _strafe_t <= 0.0:
		_strafe_t = w.rng.randf_range(0.5, 1.4)
		_strafe = 1.0 if w.rng.randf() < 0.5 else -1.0
	_cmd.move = _steer()
	_fight()
	return _cmd


func _decide() -> void:
	if not u.offers.is_empty():
		var pick := 0
		var best := 99
		for i in u.offers.size():
			var at: int = Kits.BOT_VOWS[u.key].find(u.offers[i])
			if at >= 0 and at < best:
				best = at
				pick = i
		# Often enough it swears something else, so no two matches face the same foes.
		if w.rng.randf() < 0.45:
			pick = w.rng.randi() % u.offers.size()
		_cmd.vow = pick + 1
	_error = Vector2.from_angle(w.rng.randf() * TAU) * w.rng.randf() * 1.1 / w.skill
	var health := u.hp / u.max_hp
	_foe = _pick_foe()
	_prey = _pick_prey()
	var foes := _count(1 - u.team, u.pos, 15.0)
	var friends := _count(u.team, u.pos, 15.0)
	if _home and (health > 0.92 or not u.alive):
		_home = false
	if health < 0.24 or (health < 0.42 and foes > friends):
		_home = true
	if _home:
		if foes > friends and u.hurt_t < 1.0:
			_say("help", u.pos)
		plan = Plan.RETREAT
		if w.time > w.font_at - 3.0 and u.pos.distance_to(Field.FONT) < 34.0 and health > 0.15 and u.pos.y * World.side_of(u.team) > -6.0:
			plan = Plan.FONT
		return
	var plea := w.plea_for(u)
	if plea and _heed(plea, foes, friends):
		return
	if w.colossus and _want_colossus():
		# Someone contesting it is a bigger worry than the stone itself.
		var rival := _foe and _foe.pos.distance_to(u.pos) < 9.0 and foes <= friends + 1
		if plan != Plan.COLOSSUS and not rival:
			_say("colossus", w.colossus.pos)
		plan = Plan.FIGHT if rival else Plan.COLOSSUS
		return
	if w.ember > 0 and _want_ember():
		var rival := _foe and _foe.pos.distance_to(w.ember_spot) < 9.0 and foes <= friends + 1
		plan = Plan.FIGHT if rival else Plan.EMBER
		return
	if _foe and foes <= friends + 1 and not _under_tower(_foe.pos, _foe.hp > u.max_hp * 0.2):
		plan = Plan.FIGHT
		return
	plan = Plan.LANE


## A few words to the team, never often.
func _say(what: String, at: Vector2) -> void:
	if w.time > _spoke + 25.0 and w.time > w.hushed[u.team]:
		_spoke = w.time
		w.hushed[u.team] = w.time + 9.0
		w.event.emit("say", {"unit": u, "what": what, "at": at})


## Does what an ally asked, unless a fight is already in the way.
func _heed(plea: World.Plea, foes: int, friends: int) -> bool:
	plan = Plan.PLEA
	if plea.fall_back:
		return true
	var target := w.unit(plea.target)
	if target and target.alive and _seen(target):
		if target.pos.distance_to(u.pos) < 21.0 and not _under_tower(target.pos, target.hp > u.max_hp * 0.2):
			_foe = target
			plan = Plan.FIGHT
	elif _foe and _foe.pos.distance_to(u.pos) < 10.0 and foes <= friends + 1:
		plan = Plan.FIGHT
	return true


func _want_colossus() -> bool:
	if u.hp < u.max_hp * 0.5:
		return false
	# Two of three go; someone stays with the soldiers.
	var ours := 0
	var theirs := 0
	for c in w.champions:
		if c.alive:
			if c.team == u.team:
				ours += 1
			else:
				theirs += 1
	return ours >= 2 and ours >= theirs - 1 and (slot != 2 or theirs == 0 or w.colossus.hp < w.colossus.max_hp * 0.5)


## The two nearest go for an ember, if it is not already lost to numbers.
func _want_ember() -> bool:
	var far := u.pos.distance_to(w.ember_spot)
	if u.hp < u.max_hp * 0.45 or far > 62.0 or w.ember_at - w.time > far / 7.0 + 2.0:
		return false
	var nearer := 0
	for c in w.champions:
		if c.team == u.team and c != u and c.alive and c.pos.distance_to(w.ember_spot) < far:
			nearer += 1
	return nearer < 2 and _count(1 - u.team, w.ember_spot, 12.0) <= _count(u.team, w.ember_spot, 16.0) + 1


func _count(team: int, at: Vector2, reach: float) -> int:
	var n := 0
	for c in w.champions:
		if c.team == team and c.alive and c.pos.distance_to(at) < reach:
			n += 1
	return n


func _seen(e: Unit) -> bool:
	return e.pos.distance_to(u.pos) < SIGHT and Field.clear_line(u.pos, e.pos, 0.1)


func _pick_foe() -> Unit:
	var best: Unit
	var best_s := 1e9
	for c in w.champions:
		if c.team == u.team or not c.alive or not _seen(c):
			continue
		var s := c.pos.distance_to(u.pos) + c.hp / c.max_hp * 9.0 - (3.0 if c == _foe else 0.0)
		if c.stun_t > 0.0 or c.root_t > 0.0:
			s -= 4.0
		if s < best_s:
			best_s = s
			best = c
	return best if best and best.pos.distance_to(u.pos) < 21.0 else null


func _pick_prey() -> Unit:
	var best: Unit
	var best_s := 1e9
	for e in w.enemies_near(u.team, u.pos, maxf(u.kit[0].reach, 7.0)):
		if e.is_champion() or (e.team == 2 and plan != Plan.COLOSSUS) or not Field.clear_line(u.pos, e.pos, 0.1):
			continue
		if (e.kind == Unit.Kind.TOWER and not w.tower_open(e)) or (e.kind == Unit.Kind.CORE and not w.core_open(e.team)):
			continue
		var s := e.pos.distance_to(u.pos) + e.hp / 60.0
		if e.is_structure():
			s = 6.0
		if e.team == 2:
			s = -5.0
		if s < best_s:
			best_s = s
			best = e
	return best


## Would standing here get us shot by a tower with no soldiers to hide behind?
func _under_tower(at: Vector2, careful := true) -> bool:
	for t: Unit in w.towers[1 - u.team]:
		if t.alive and at.distance_to(t.pos) < 16.5:
			if not careful:
				return false
			var cover := 0
			for m in w.units:
				if m.team == u.team and m.alive and not m.is_champion() and m.pos.distance_to(t.pos) < 14.0:
					cover += 1
			return cover < 2
	return false


# --- Moving -----------------------------------------------------------------

func _steer() -> Vector2:
	var s := World.side_of(u.team)
	var dodge := _dodge()
	if dodge != Vector2.ZERO:
		return dodge
	match plan:
		Plan.RETREAT:
			_goal = u.home
			var quiet := u.hurt_t > 3.0 and _count(1 - u.team, u.pos, 20.0) == 0
			if quiet and u.pos.distance_to(u.home) > 30.0 and not _under_tower(u.pos):
				_cmd.recall = u.recall_t <= 0.0
				return Vector2.ZERO
			if u.recall_t > 0.0:
				return Vector2.ZERO
		Plan.FONT:
			_goal = Field.FONT + Vector2(2.4, 0)
		Plan.PLEA:
			var plea := w.plea_for(u)
			if plea:
				_goal = plea.at + Vector2((slot - 1) * 1.8, s * 1.5)
				# Wait beside a tower's reach, not under it.
				if not plea.fall_back and _under_tower(_goal):
					_goal = u.pos if _under_tower(u.pos + (_goal - u.pos).normalized() * 2.0) else _goal
		Plan.EMBER:
			_goal = w.ember_spot + Vector2(0, s * (1.2 + slot * 0.4))
		Plan.COLOSSUS:
			if w.colossus:
				var near := 2.6 if Kits.CHAMPIONS[u.key].melee else 8.5
				_goal = w.colossus.pos + (Vector2(-0.7, s) * near).rotated((slot - 1) * 0.5)
		Plan.FIGHT:
			if _foe and _foe.alive:
				return _duel(_foe)
			_goal = Vector2(_lane_x(), u.pos.y)
		Plan.LANE:
			var line := w.front(u.team)
			var behind := 1.5 if Kits.CHAMPIONS[u.key].melee else 6.5
			var ahead := line * s + behind
			# Never lead the soldiers into a tower that still stands.
			for t: Unit in w.towers[1 - u.team]:
				if t.alive and _under_tower(Vector2(0, line)):
					ahead = maxf(ahead, t.pos.y * s + 17.5)
			if _prey and _prey.is_structure():
				var stand := maxf(2.8, minf(u.kit[0].reach - 2.0, 12.0)) + (_prey.radius - 0.5)
				_goal = _prey.pos + Vector2((slot - 1) * 2.4, s * stand)
			else:
				_goal = Vector2(_lane_x() + _strafe * 1.4, clampf(ahead, -70.0, 70.0) * s)
	return _go(_goal)


func _lane_x() -> float:
	return (slot - 1) * 4.2


func _duel(foe: Unit) -> Vector2:
	var to := foe.pos - u.pos
	var d := to.length()
	var dir := to / maxf(d, 0.01)
	var side := Vector2(-dir.y, dir.x) * _strafe
	if not Field.clear_line(u.pos, foe.pos, 0.3):
		return _go(foe.pos)
	var melee: bool = Kits.CHAMPIONS[u.key].melee
	var want := 2.2 if melee else u.kit[0].reach * 0.68
	var push := clampf((d - want) / 2.0, -1.0, 1.0)
	# Do not chase past the soldiers into a tower.
	if push > 0.0 and _under_tower(u.pos + dir * 3.0, foe.hp > u.max_hp * 0.18):
		push = -0.6
	var move := dir * push + side * (0.35 if melee and d > 4.0 else 0.75)
	if Field.clearance(u.pos + move * 1.2) < u.radius:
		move = dir * push - side * 0.75
	return move.limit_length(1.0)


func _go(goal: Vector2) -> Vector2:
	var d := goal - u.pos
	if d.length() < 0.6:
		return Vector2.ZERO
	if Field.clear_line(u.pos, goal, u.radius * 0.9):
		_path.clear()
		return _around(d.normalized())
	_path_t -= World.DT
	if _path.is_empty() or _path_t <= 0.0:
		_path_t = 0.7
		_path = Field.path(u.pos, goal)
	var step := goal
	for i in range(mini(_path.size() - 1, 9), 0, -1):
		if Field.clear_line(u.pos, _path[i], u.radius * 0.8):
			step = _path[i]
			break
		step = _path[1]
	return _around((step - u.pos).normalized())


## Slides round towers and allies instead of leaning on them.
func _around(dir: Vector2) -> Vector2:
	for o in w.units:
		if o == u or not o.alive or not (o.is_structure() or o.is_champion()):
			continue
		var d := u.pos - o.pos
		var room := o.radius + u.radius + 0.7
		if d.length() < room and d.dot(dir) < 0.0:
			var side := Vector2(-d.y, d.x).normalized()
			dir = (dir + side * (1.4 if side.dot(dir) >= 0.0 else -1.4)).normalized()
	return dir


## Walks out of marked ground, as fast as a decent player would.
func _dodge() -> Vector2:
	for z in w.zones:
		if z.team == u.team or z.linger > 0.0:
			continue
		var d := u.pos - z.pos
		if d.length() > z.ability.radius + u.radius + 0.2:
			continue
		var seen := z.ability.delay - z.t
		if z.ability.strikes == z.strikes and seen < 0.3 / w.skill:
			continue
		var out := d.normalized() if d.length() > 0.2 else Vector2(_strafe, 0)
		if Field.clearance(u.pos + out * 2.0) < 0.5:
			out = Vector2(-out.y, out.x) * _strafe
		var need := z.ability.radius - d.length()
		if need > u.speed() * z.t * 1.05 and u.unlocked(3) and u.kit[3].ai == "escape" and u.cooldowns[3] <= 0.0:
			_cmd.press |= 8
		return out
	return Vector2.ZERO


# --- Fighting ---------------------------------------------------------------

func _lead(t: Unit, a: Ability) -> Vector2:
	var wait := a.windup + (a.delay * 0.7 if a.shape == Ability.Shape.ZONE else t.pos.distance_to(u.pos) / maxf(a.speed, 1.0))
	var v := t.velocity if t.stun_t <= 0.0 and t.root_t <= 0.0 else Vector2.ZERO
	return t.pos + v * wait * 0.75 + _error


func _ready_for(slot_n: int) -> bool:
	return u.unlocked(slot_n) and u.cooldowns[slot_n] <= 0.0


func _fight() -> void:
	var s := World.side_of(u.team)
	var goal := u.pos + (_cmd.move if _cmd.move != Vector2.ZERO else Vector2(0, -s)) * 8.0
	if plan == Plan.RETREAT or plan == Plan.FONT:
		_aim = _aim.lerp(goal, 0.2)
		_cmd.aim = _aim
		if _foe and _foe.pos.distance_to(u.pos) < 9.0 and u.hurt_t < 1.5:
			for i in [1, 2, 3]:
				if _ready_for(i) and u.kit[i].ai in ["escape", "team", "zone"]:
					_cmd.press |= 1 << i
					if u.kit[i].ai == "zone":
						_cmd.aim = _foe.pos
						_aim = _foe.pos
					break
		return
	var t := _foe if _foe and _foe.alive else null
	var held := u.acting != null and not u.act_released
	if not held and _tend():
		return
	if held and u.acting.ai == "mend":
		_cmd.aim = _aim
		return
	if t:
		var d := t.pos.distance_to(u.pos)
		if _under_tower(t.pos, t.hp > u.max_hp * 0.2) and d > u.kit[0].reach:
			t = null
		else:
			var use := _choose(t, d)
			if held:
				use = u.act_slot
			if use >= 0:
				_aim = _lead(t, u.kit[use]) if not held else _aim.lerp(_lead(t, u.kit[use]), 0.12)
				_cmd.press |= 1 << use
			elif _prey and _prey.alive and _prey.pos.distance_to(u.pos) - _prey.radius < u.kit[0].reach:
				t = null  # out of reach, so hit what is here
			else:
				_aim = _aim.lerp(t.pos, 0.2)
	if t == null and _prey and _prey.alive:
		_aim = _prey.pos if _prey.pos.distance_to(_aim) < 2.0 else _aim.lerp(_prey.pos, 0.25)
		var gap := _prey.pos.distance_to(u.pos) - _prey.radius
		if gap < u.kit[0].reach * 0.96 and _aim.distance_to(_prey.pos) < 1.2:
			_cmd.press |= 1
		var worth := _prey.kind == Unit.Kind.COLOSSUS or w.enemies_near(u.team, _prey.pos, 3.0).size() >= 3
		if worth and not _prey.is_structure():
			for i in [1, 2, 3]:
				if _ready_for(i) and u.kit[i].damage > 0.0 and u.kit[i].ai != "dive" and gap < u.kit[i].reach:
					_cmd.press |= 1 << i
	elif t == null:
		_aim = _aim.lerp(goal, 0.15)
	_cmd.aim = _aim


## Heals, for a champion who has them. True when this tick is spent on it.
func _tend() -> bool:
	if _ready_for(4) and u.kit[4].ai == "rescue":
		for c in w.champions:
			if c.team == u.team and c.alive and c.hp < c.max_hp * 0.38 and c.hurt_t < 2.0 and c.pos.distance_to(u.pos) < u.kit[4].radius - 1.0:
				_cmd.press |= 16
				_cmd.aim = _aim
				return true
	for i in [1, 2, 3]:
		if u.kit[i].ai != "mend" or not _ready_for(i):
			continue
		var worst: Unit
		for c in w.champions:
			if c.team == u.team and c.alive and c.hp < c.max_hp * 0.72 and c.pos.distance_to(u.pos) < maxf(u.kit[i].reach + 1.0, u.kit[i].radius):
				if worst == null or c.hp / c.max_hp < worst.hp / worst.max_hp:
					worst = c
		if worst:
			_aim = worst.pos + worst.velocity * 0.5 if u.kit[i].reach > 0.0 else _aim
			_cmd.aim = _aim
			_cmd.press |= 1 << i
			return true
	return false


## Nobody stands in the way of a shot that stops at the first body.
func _open_shot(t: Unit, wide: float) -> bool:
	for e in w.enemies_near(u.team, (u.pos + t.pos) * 0.5, u.pos.distance_to(t.pos) * 0.5 + 1.0):
		if e != t:
			var near := Geometry2D.get_closest_point_to_segment(e.pos, u.pos, t.pos)
			if near.distance_to(e.pos) < e.radius + wide + 0.15:
				return false
	return true


func _choose(t: Unit, d: float) -> int:
	var held := t.stun_t > 0.2 or t.root_t > 0.2 or t.slow_t > 0.3
	var foes := _count(1 - u.team, u.pos, 7.0)
	if _ready_for(4):
		var r := u.kit[4]
		if r.ai == "team" and (foes >= 2 or (foes == 1 and (t.hp < t.max_hp * 0.5 or u.hp < u.max_hp * 0.5))):
			return 4
		if r.ai == "finish" and d < r.reach - 1.0 and t.hp < t.max_hp * 0.5 and not _under_tower(t.pos, t.hp > u.max_hp * 0.2):
			return 4
		if r.ai == "zone" and d < r.reach and (held or _count(1 - u.team, t.pos, r.radius) >= 2) and t.hp > 120.0:
			return 4
	for i in [1, 2, 3]:
		if not _ready_for(i):
			continue
		var a := u.kit[i]
		match a.ai:
			"dive":
				if d > 3.0 and d < a.reach and not _under_tower(t.pos):
					return i
			"hook":
				if d > 4.0 and d < a.reach * 0.8 and (a.pierce or _open_shot(t, a.width)) and not _under_tower(u.pos):
					return i
			"close":
				if d < a.reach * 0.9:
					return i
			"zone":
				if d < a.reach + 1.0:
					return i
			"poke":
				if d < a.reach * 0.85 and (held or t.inscribed_t > 0.0 or t.quarry >= 2 or d > 9.0):
					return i
			"team":
				if foes >= 1 and u.hurt_t < 1.0:
					return i
			"escape":
				if d < 4.5 and Kits.CHAMPIONS[t.key].melee:
					return i
	return 0 if d < u.kit[0].reach + t.radius else -1
