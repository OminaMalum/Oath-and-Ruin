class_name Unit
extends RefCounted
## Everything the simulation knows about one combatant. No nodes, no visuals.

enum Kind { CHAMPION, MINION, TOWER, CORE, COLOSSUS }

## One tick of intent. A person, a bot and (later) a network client all speak it.
class Command:
	extends RefCounted
	var move := Vector2.ZERO
	var aim := Vector2.ZERO
	## Bit n asks for ability n.
	var press := 0
	var recall := false
	## 0 none, else the offered vow (1 to 3).
	var vow := 0
	## What to ask of allies: 0 nothing, 1 come to the aimed spot, 2 fall back.
	var plea := 0

var id := 0
## 0 Oath, 1 Ruin, 2 the wild.
var team := 0
var kind := Kind.MINION
var key := ""
var label := ""
var is_bot := true

var pos := Vector2.ZERO
var last_pos := Vector2.ZERO
var home := Vector2.ZERO
var velocity := Vector2.ZERO
var yaw := 0.0
var radius := 0.5
var base_speed := 6.0

var hp := 1.0
var base_hp := 1.0
var max_hp := 1.0
var alive := true
var respawn := 0.0
var shield := 0.0
var shield_t := 0.0

var kit: Array[Ability] = []
var cooldowns := PackedFloat32Array([0, 0, 0, 0, 0])
var acting: Ability
var act_slot := 0
var act_t := 0.0
var act_released := false
var act_aim := Vector2.ZERO
var queued := -1
var queued_t := 0.0
var swing := 0
var swing_t := 0.0

var dash_dir := Vector2.ZERO
var dash_left := 0.0
var dash_speed := 0.0
var dash_hits: Array[int] = []

var stun_t := 0.0
var root_t := 0.0
var slow := 0.0
var slow_t := 0.0
var guard := 0.0
var guard_t := 0.0
var haste := 0.0
var haste_t := 0.0
## Marks a kit reads: inscribed by the Ruinscribe, quarry by the Thornwright.
var inscribed_t := 0.0
var quarry := 0
var quarry_t := 0.0
var keen_t := 0.0
var behind_id := 0
var behind_until := 0.0
var burn := 0.0
var burn_t := 0.0
var burn_by := 0
var recall_t := 0.0

var level := 1
var xp := 0.0
var earned := 0.0  ## Everything ever learned, past the last level too.
var vows: Array[String] = []
var offers: Array[String] = []
var owed := 0
var mods := {}
var defy_cd := 0.0
var echo_count := 0

var kills := 0
var deaths := 0
var assists := 0
var dealt := 0.0
## Damage to champions by ability id, and in all: the results screen tells the story from these.
var dealt_by := {}
var dealt_champions := 0.0
var endured := 0.0
var embers := 0
var best_streak := 0
var healed := 0.0
var streak := 0
var hurt_t := 99.0
## Seconds since this unit last began an attack or ability.
var calm_t := 99.0
## Out of a fight a champion breaks into a run: 0 at rest, up to 0.35, or 0.8 leaving home.
var run := 0.0
var launch_t := 0.0
## An ember burns for this champion's team: harder blows, quicker abilities.
var ember_t := 0.0
var hurt_by := {}
## Who healed or shielded this champion, and when. They share in its kills.
var helped_by := {}
## Champion id this unit struck recently, so towers can punish a dive.
var struck_champion_t := 0.0

var target := 0
var think_t := 0.0
var lane_x := 0.0
var expires := 0.0
var brain: Bot


func is_champion() -> bool:
	return kind == Kind.CHAMPION


func is_structure() -> bool:
	return kind == Kind.TOWER or kind == Kind.CORE


func facing() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func face(d: Vector2) -> void:
	if d.length_squared() > 1e-6:
		yaw = atan2(-d.x, -d.y)


func mod(stat: String) -> float:
	return mods.get(stat, 1.0)


func speed() -> float:
	var s := base_speed * mod("speed")
	if slow_t > 0.0:
		s *= 1.0 - slow
	if haste_t > 0.0:
		s *= 1.0 + haste
	s *= 1.0 + run
	if acting:
		s *= acting.walk
	return s


func can_act() -> bool:
	return alive and stun_t <= 0.0 and dash_left <= 0.0


func unlocked(slot: int) -> bool:
	return slot < kit.size() and (slot != 4 or level >= Kits.ULT_LEVEL)


## The cooldown this unit really has on an ability, with vows counted.
func cooldown_of(slot: int) -> float:
	var a := kit[slot]
	return a.cooldown / mod("attack_speed") if a.basic else a.cooldown * mod("haste")


## The kit as this champion plays it: some vows rewrite an ability.
func rewrite_kit() -> void:
	var patches := vows.filter(func(v: String) -> bool: return Kits.VOWS[v].has("patch"))
	if patches.is_empty():
		return
	kit = Kits.abilities(key).duplicate()
	for v: String in patches:
		var d: Dictionary = Kits.VOWS[v]
		kit[d.slot] = kit[d.slot].rewritten(d.patch)


func recompute() -> void:
	mods.clear()
	for v in vows:
		var d: Dictionary = Kits.VOWS[v]
		for k: String in d:
			if d[k] is float:
				mods[k] = mods.get(k, 1.0) * d[k] if k not in ["burn", "leech", "echo", "thorns", "defy"] else d[k]
	var full := base_hp * (1.0 + 0.085 * (level - 1)) * mod("hp")
	hp += maxf(0.0, full - max_hp) if alive else 0.0
	max_hp = full
	hp = minf(hp, max_hp)
