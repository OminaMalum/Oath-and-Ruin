class_name Watcher
extends Node
## For watching bots play: moves the camera to the champion worth seeing, or to
## the one the viewer picks.

const HOLD := 4.0

var battle: Battle
## True while the camera chooses for itself.
var directing := true
var _held := 0.0


func _process(delta: float) -> void:
	_held += delta
	if not directing or battle.opening or battle.world.winner >= 0:
		return
	var best := battle.me
	var top := worth(battle.me) + (1.5 if _held < 12.0 else 0.0)
	# Leaving a fallen champion is quick; leaving a living one takes a reason.
	if _held < (1.6 if not battle.me.alive else HOLD):
		return
	for c in battle.world.champions:
		if worth(c) > top:
			top = worth(c)
			best = c
	if best != battle.me:
		show(best)


## How much is happening to a champion right now.
func worth(u: Unit) -> float:
	if not u.alive:
		return -10.0
	var s := 0.0
	for c in battle.world.champions:
		if c.team != u.team and c.alive and c.pos.distance_to(u.pos) < 13.0:
			s += 2.0
	if u.struck_champion_t > 0.0:
		s += 2.0
	if u.hurt_t < 2.0:
		s += 1.0
	if battle.world.colossus and battle.world.colossus.pos.distance_to(u.pos) < 10.0:
		s += 1.0
	return s


func show(u: Unit) -> void:
	_held = 0.0
	battle.follow(u)


func pick(i: int) -> void:
	directing = false
	show(battle.world.champions[posmod(i, battle.world.champions.size())])


func _unhandled_input(e: InputEvent) -> void:
	if battle.opening or battle.world.winner >= 0 or not e.is_pressed() or e.is_echo():
		return
	var at := battle.world.champions.find(battle.me)
	if e is InputEventKey:
		var k: Key = e.physical_keycode
		if k >= KEY_1 and k <= KEY_6:
			pick(k - KEY_1)
		elif k in [KEY_LEFT, KEY_A]:
			pick(at - 1)
		elif k in [KEY_RIGHT, KEY_D]:
			pick(at + 1)
		elif k == KEY_SPACE:
			directing = not directing
	elif e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		pick(at + (1 if e.button_index == MOUSE_BUTTON_LEFT else -1))
	elif e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT:
				pick(at - 1)
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT:
				pick(at + 1)
			JOY_BUTTON_A:
				directing = not directing


## The line that tells the viewer what they see and what they can press.
func line() -> String:
	var who := "%s, %s" % [battle.me.label, "Oath" if battle.me.team == 0 else "Ruin"]
	if Keys.pad:
		return "Watching %s.  LB RB change champion,  A %s" % [who, "stops the auto camera" if directing else "starts the auto camera"]
	return "Watching %s.  1 to 6 pick a champion,  Space %s" % [who, "stops the auto camera" if directing else "starts the auto camera"]
