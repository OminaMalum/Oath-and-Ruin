class_name Ability
extends RefCounted
## One ability as data. World runs every ability through the same few shapes,
## so a kit is numbers and never special code (the exceptions live in `tag`).

enum Shape { BOLT, ARC, DASH, BLINK, ZONE, NOVA }

var id := ""
var title := ""
var text := ""
var shape := Shape.BOLT
var basic := false

var damage := 0.0
## Seconds from press to effect. This is the tell an enemy reads.
var windup := 0.2
## Seconds after the effect before the next action.
var recover := 0.2
var cooldown := 1.0
## Move speed while acting (0 roots the caster).
var walk := 0.5

## How far the effect reaches, in metres.
var reach := 15.0
## Bolt radius, or half width of a dash.
var width := 0.3
var speed := 30.0
var pierce := false
## Bolts thrown at once, and the degrees between them.
var fan := 1
var fan_gap := 8.0
## Radius of a zone or nova.
var radius := 3.0
## Full width of an ARC in degrees.
var arc := 120.0
## Warning time a zone shows on the ground before it bursts.
var delay := 0.0
## After the burst a zone can stay (seconds) or strike again (count).
var linger := 0.0
var strikes := 1

var slow := 0.0
var slow_t := 0.0
var stun := 0.0
var root := 0.0
var push := 0.0

## Health given to allied champions inside a NOVA or each strike of a ZONE.
var heal := 0.0
## Given to allied champions inside a NOVA (the caster included).
var haste := 0.0
var haste_t := 0.0
var guard := 0.0
var guard_t := 0.0
var shield := 0.0
var shield_t := 0.0

## Names a rule in World (marks and the like).
var tag := ""
## Animation clip and the moment in it (seconds) that must land on the release.
var clip := ""
var clip_at := 0.3
## How a bot thinks about it: poke, zone, dive, escape, close, team.
var ai := "poke"


static func make(d: Dictionary) -> Ability:
	var a := Ability.new()
	for k: String in d:
		assert(k in a, "Ability has no field " + k)
		a.set(k, d[k])
	return a


## A copy with some fields changed.
func rewritten(patch: Dictionary) -> Ability:
	var a := Ability.new()
	for p in get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			a.set(p.name, get(p.name))
	for k: String in patch:
		assert(k in a, "Ability has no field " + k)
		a.set(k, patch[k])
	return a
