class_name Cues
## Which sound belongs to which move: [name, loudness in dB, pitch]. A name that ends
## in "_" has several takes and never plays the same one twice running.

## As the windup starts.
const BEGIN := {
	"heartseeker": ["heartseeker_begin", -5.0], "thornstorm": ["thornstorm_begin", -5.0],
	"unmaking_lance": ["unmaking_lance_begin", -5.0], "unmaking_word": ["unmaking_word_begin", -2.0],
	"last_door": ["last_door_begin", -2.0], "searing_light": ["searing_light_begin", -5.0],
	"returning_flame": ["returning_flame_begin", -2.0], "last_debt": ["last_debt_begin", -3.0],
	"covenant_severed": ["covenant_severed_begin", -3.0], "colossus_slam": ["colossus_lift", 0.0],
}
## Swings: the third number is how long before the strike the air starts to move.
const SWING := {
	"doorsteel": ["oathwarden_swing_", -7.0, 0.17], "doorsteel_big": ["oathwarden_knock", -1.0, 0.09],
	"clear_the_hall": ["clear_the_hall", 0.0, 0.2], "twin_knives": ["ashrunner_cut_", -10.0, 0.05],
	"pactlash": ["chainbound_lash_", -8.0, 0.12], "pactlash_big": ["chainbound_lash_big", -2.0, 0.12],
	"soldier_hit": ["swing", -17.0, 0.04, 1.2],
}
## As the move is let go.
const RELEASE := {
	"breach": ["breach", -2.0], "arcane_bolt": ["ruinscribe_cast_", -9.0], "binding_glyph": ["binding_glyph", -7.0],
	"unmaking_lance": ["unmaking_lance", -2.0], "fold_step": ["fold_step", -4.0], "longbow": ["thornwright_loose_", -7.0],
	"heartseeker": ["heartseeker", 0.0], "bramble": ["bramble", -6.0], "hunters_roll": ["hunters_roll", -8.0],
	"thornstorm": ["thornstorm", -1.0], "wick_spark": ["lanternkeeper_cast_", -9.0], "searing_light": ["searing_light", -2.0],
	"lantern_light": ["lantern_light", -8.0], "ember_knife": ["ember_knife", -5.0], "cinder_dash": ["cinder_dash", -4.0],
	"last_debt": ["last_debt", -1.0], "debt_collector": ["chain_throw", -3.0], "chain_traverse": ["chain_throw", -4.0, 1.2],
	"tower_shot": ["tower_shot", 0.0], "acolyte_bolt": ["cast_bolt", -16.0, 0.8],
	"threshold": ["threshold", -3.0], "last_door": ["last_door", 3.0], "lead_home": ["lead_home", -5.0],
	"returning_flame": ["returning_flame", 2.0], "ash_veil": ["ash_veil", -5.0], "break_the_seal": ["break_the_seal", -2.0],
}
## Where a circle goes off.
const LAND := {
	"binding_glyph": ["binding_glyph_land", -3.0], "unmaking_word": ["unmaking_word_land", 4.0], "bramble": ["bramble_land", -5.0],
	"thornstorm": ["thornstorm_land_", -2.0], "covenant_severed": ["covenant_severed_land", 4.0], "colossus_slam": ["colossus_slam", 4.0],
	"lantern_light": ["lantern_light_land", -7.0],
}
## A few moves have a blow all their own; the rest sound like whoever strikes.
const HIT := {
	"last_debt": ["last_debt_hit", 2.0], "heartseeker": ["heartseeker_hit", 1.0], "debt_collector": ["debt_collector_hit", 0.0],
}


static func swing(id: String, big: bool) -> Array:
	return SWING.get(id + "_big", SWING.get(id, [])) if big else SWING.get(id, [])


static func hit(by: Unit, a: Ability, on: Unit) -> Array:
	if on.is_structure():
		return ["stone_hit_", -5.0 if by.is_champion() else -14.0]
	if HIT.has(a.id):
		return HIT[a.id]
	if by.is_champion():
		return ["%s_hit_" % by.key, -5.0 if a.basic else -1.0]
	return ["hit_bolt" if a.shape == Ability.Shape.BOLT else "hit_melee", -13.0]
