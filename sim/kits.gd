class_name Kits
## Every champion, unit and vow in the game. Tune here.

const S := Ability.Shape

const ORDER: Array[String] = ["oathwarden", "ruinscribe", "thornwright", "lanternkeeper", "ashrunner", "chainbound"]
## Ability slots: 0 basic, 1 Q, 2 E, 3 F, 4 R.
const ULT_LEVEL := 4
const MAX_LEVEL := 10
const VOW_LEVELS: Array[int] = [2, 5, 9]

const CHAMPIONS := {
	"oathwarden": {
		"title": "Oathwarden", "name": "Garran Holt", "role": "Frontline",
		"line": "He swore to hold one door. He still carries what is left of it.",
		"hp": 1370.0, "speed": 6.0, "radius": 0.55, "melee": true, "difficulty": 1,
		"passive": "Third Knock",
		"passive_text": "Every third swing comes down overhead. It hits half again as hard and slows.",
		"beat": "His swings are slow. Step in after one lands, and step aside when he charges.",
	},
	"ruinscribe": {
		"title": "Ruinscribe", "name": "Ilyra Voss", "role": "Spellcaster",
		"line": "She found the missing clause. She means to rewrite it.",
		"hp": 780.0, "speed": 6.2, "radius": 0.45, "melee": false, "difficulty": 2,
		"passive": "Marginalia",
		"passive_text": "Glyphs inscribe champions. Lance an inscribed champion for bonus damage and a shield.",
		"beat": "Leave the glyph before it fills. Then her lance hits far softer.",
	},
	"thornwright": {
		"title": "Thornwright", "name": "Saela Briar", "role": "Marksman",
		"line": "She marked the safe roads once. Now she hunts on them.",
		"hp": 810.0, "speed": 6.3, "radius": 0.45, "melee": false, "difficulty": 3,
		"passive": "Patient Quarry",
		"passive_text": "Arrows mark a champion up to three times. Heartseeker spends the marks for more damage.",
		"beat": "Get close or break her line of sight. Her long draw is slow.",
	},
	"lanternkeeper": {
		"title": "Lanternkeeper", "name": "Oren Wick", "role": "Support",
		"line": "He guides the dying home. Lately the living answer too.",
		"hp": 1010.0, "speed": 6.2, "radius": 0.45, "melee": false, "difficulty": 2,
		"passive": "Last Light",
		"passive_text": "His healing is half again as strong on allies below 40% health.",
		"beat": "Fight outside his circle of light, and strike him before the wounded.",
	},
	"ashrunner": {
		"title": "Ashrunner", "name": "Neris Vale", "role": "Duelist",
		"line": "She burned the archive. The debts did not burn with it.",
		"hp": 1205.0, "speed": 6.6, "radius": 0.45, "melee": true, "difficulty": 3,
		"passive": "Exposed Seam",
		"passive_text": "Her blows from behind deal 35% more to champions.",
		"beat": "Turn to face her and stay near your friends. She breaks if she is held.",
	},
	"chainbound": {
		"title": "Chainbound", "name": "Veyra Sable", "role": "Catcher",
		"line": "She stole the chain that enforced the contracts. It still tightens.",
		"hp": 1425.0, "speed": 6.2, "radius": 0.45, "melee": true, "difficulty": 2,
		"passive": "Borrowed Momentum",
		"passive_text": "After her chain moves her or drags a foe, her next lash hits 60% harder.",
		"beat": "Keep soldiers between you and her. The hook stops at the first body.",
	},
}

## What to do next time, for the things on the field that are not champions.
const BEAT := {
	"tower": "Let your soldiers walk in first. The tower shoots them, not you.",
	"colossus": "Step out of the circle when it lifts its arms.",
	"soldier": "Soldiers hurt in numbers. Clear them before you fight.",
}

const ABILITIES := {
	"oathwarden": [
		{"id": "doorsteel", "title": "Doorsteel", "shape": S.ARC, "basic": true, "damage": 69.0, "windup": 0.30, "recover": 0.26,
			"cooldown": 0.95, "walk": 0.7, "reach": 3.8, "arc": 135.0, "tag": "third_swing", "ai": "close",
			"clip": "Sword_Regular_A", "clip_at": 0.2, "text": "Slow, heavy and long. Every third swing comes down overhead, hits harder and slows."},
		{"id": "breach", "title": "Breach", "shape": S.DASH, "damage": 108.0, "windup": 0.16, "recover": 0.18,
			"cooldown": 11.0, "walk": 0.0, "reach": 8.5, "speed": 25.0, "width": 0.9, "stun": 0.7, "push": 1.5, "tag": "stop_on_champion", "ai": "dive",
			"clip": "Shield_Dash", "clip_at": 0.3, "text": "Charge behind the flat of the blade. The first champion you hit is stunned."},
		{"id": "threshold", "title": "Threshold", "shape": S.NOVA, "windup": 0.22, "recover": 0.18,
			"cooldown": 14.0, "walk": 0.3, "radius": 5.5, "reach": 0.0, "guard": 0.35, "guard_t": 4.0, "ai": "team",
			"clip": "Shield_OneShot", "clip_at": 0.3, "text": "Plant the blade like a door. You and allies near you take 35% less damage for 4 seconds."},
		{"id": "clear_the_hall", "title": "Clear the Hall", "shape": S.ARC, "damage": 148.0, "windup": 0.44, "recover": 0.34,
			"cooldown": 9.0, "walk": 0.2, "reach": 5.0, "arc": 120.0, "push": 4.0, "slow": 0.35, "slow_t": 1.5, "ai": "close",
			"clip": "Sword_Regular_C", "clip_at": 0.62, "text": "One huge sweep that throws everyone in front of you back and slows them."},
		{"id": "last_door", "title": "The Last Door", "shape": S.NOVA, "damage": 202.0, "windup": 0.55, "recover": 0.3,
			"cooldown": 55.0, "walk": 0.0, "radius": 7.5, "reach": 0.0, "stun": 1.0, "shield": 230.0, "shield_t": 6.0, "ai": "team",
			"clip": "Sword_Attack", "clip_at": 0.62, "text": "Drive the blade into the ground. Iron rises around you: enemies are stunned and allies gain a great shield."},
	],
	"ruinscribe": [
		{"id": "arcane_bolt", "title": "Arcane Bolt", "shape": S.BOLT, "basic": true, "damage": 40.0, "windup": 0.16, "recover": 0.2,
			"cooldown": 0.8, "walk": 0.75, "reach": 19.0, "speed": 34.0, "width": 0.35,
			"clip": "Spell_Simple_Shoot", "clip_at": 0.13, "text": "A quick bolt along your aim."},
		{"id": "binding_glyph", "title": "Binding Glyph", "shape": S.ZONE, "damage": 106.0, "windup": 0.24, "recover": 0.18,
			"cooldown": 7.5, "walk": 0.5, "reach": 16.0, "radius": 2.9, "delay": 0.7, "root": 0.8, "slow": 0.4, "slow_t": 1.8, "tag": "inscribe", "ai": "zone",
			"clip": "OverhandThrow", "clip_at": 0.52, "text": "Draw a glyph on the ground. It fills, then bursts and holds enemies in place."},
		{"id": "unmaking_lance", "title": "Unmaking Lance", "shape": S.BOLT, "damage": 114.0, "windup": 0.4, "recover": 0.25,
			"cooldown": 8.0, "walk": 0.3, "reach": 21.0, "speed": 52.0, "width": 0.5, "pierce": true, "tag": "read_clause",
			"clip": "Spell_Simple_Shoot", "clip_at": 0.13, "text": "A lance that passes through everything in line. Hits inscribed champions much harder."},
		{"id": "fold_step", "title": "Fold Step", "shape": S.BLINK, "windup": 0.06, "recover": 0.08,
			"cooldown": 13.0, "walk": 0.0, "reach": 7.5, "ai": "escape",
			"clip": "Spell_Simple_Enter", "clip_at": 0.2, "text": "Step through a fold in the air, the way you are moving."},
		{"id": "unmaking_word", "title": "Unmaking Word", "shape": S.ZONE, "damage": 364.0, "windup": 0.45, "recover": 0.3,
			"cooldown": 51.0, "walk": 0.2, "reach": 18.0, "radius": 5.2, "delay": 1.1, "slow": 0.5, "slow_t": 2.0, "tag": "inscribe", "ai": "zone",
			"clip": "OverhandThrow", "clip_at": 0.52, "text": "Speak the word that ends things. A wide circle collapses after a moment."},
	],
	"thornwright": [
		{"id": "longbow", "title": "Longbow", "shape": S.BOLT, "basic": true, "damage": 40.0, "windup": 0.24, "recover": 0.16,
			"cooldown": 0.92, "walk": 0.85, "reach": 23.0, "speed": 48.0, "width": 0.3, "tag": "quarry",
			"clip": "bow", "clip_at": 0.24, "text": "A long, fast arrow that marks the champion it hits. Every second one on the move carries you on in a hop."},
		{"id": "heartseeker", "title": "Heartseeker", "shape": S.BOLT, "damage": 122.0, "windup": 0.7, "recover": 0.22,
			"cooldown": 9.0, "walk": 0.3, "reach": 30.0, "speed": 68.0, "width": 0.45, "pierce": true, "tag": "spend_quarry",
			"clip": "bow", "clip_at": 0.7, "text": "A full draw that pierces everything. Each mark on a champion adds 25% damage."},
		{"id": "bramble", "title": "Bramble", "shape": S.ZONE, "damage": 62.0, "windup": 0.24, "recover": 0.16,
			"cooldown": 11.0, "walk": 0.5, "reach": 17.0, "radius": 3.3, "delay": 0.45, "linger": 4.0, "root": 0.6, "slow": 0.4, "slow_t": 0.6, "ai": "zone",
			"clip": "OverhandThrow", "clip_at": 0.52, "text": "Thorns burst from the ground, catch enemies, then slow anyone who walks in."},
		{"id": "hunters_roll", "title": "Hunter's Roll", "shape": S.DASH, "windup": 0.03, "recover": 0.06,
			"cooldown": 9.0, "walk": 0.0, "reach": 6.0, "speed": 15.0, "width": 0.0, "tag": "free_dash", "ai": "escape",
			"clip": "Roll", "clip_at": 0.1, "text": "Roll the way you are moving. Your next arrow hits 40% harder."},
		{"id": "thornstorm", "title": "Thornstorm", "shape": S.ZONE, "damage": 101.0, "windup": 0.5, "recover": 0.25,
			"cooldown": 51.0, "walk": 0.2, "reach": 27.0, "radius": 4.8, "delay": 0.7, "strikes": 5, "slow": 0.3, "slow_t": 0.7, "ai": "zone",
			"clip": "bow", "clip_at": 0.5, "text": "Arrows rain on a wide circle in five waves."},
	],
	"lanternkeeper": [
		{"id": "wick_spark", "title": "Wick Spark", "shape": S.BOLT, "basic": true, "damage": 32.0, "windup": 0.18, "recover": 0.2,
			"cooldown": 0.85, "walk": 0.75, "reach": 17.0, "speed": 30.0, "width": 0.4, "tag": "share_light",
			"clip": "Spell_Simple_Shoot", "clip_at": 0.13, "text": "Throw a spark from the lantern. When it lands, its light flies on and heals your most wounded friend."},
		{"id": "searing_light", "title": "Searing Light", "shape": S.BOLT, "damage": 122.0, "windup": 0.36, "recover": 0.22,
			"cooldown": 10.0, "walk": 0.3, "reach": 18.0, "speed": 27.0, "width": 0.6, "stun": 0.8,
			"clip": "OverhandThrow", "clip_at": 0.52, "text": "A slow, bright orb. The first enemy it touches is stunned."},
		{"id": "lantern_light", "title": "Lantern Light", "shape": S.ZONE, "damage": 33.0, "heal": 44.0, "windup": 0.24, "recover": 0.18,
			"cooldown": 11.0, "walk": 0.5, "reach": 15.0, "radius": 4.0, "delay": 0.4, "strikes": 6, "ai": "mend",
			"clip": "OverhandThrow", "clip_at": 0.52, "text": "Light a circle. It heals allies who stand in it and burns enemies, six times."},
		{"id": "lead_home", "title": "Lead Them Home", "shape": S.NOVA, "windup": 0.12, "recover": 0.1,
			"cooldown": 14.0, "walk": 0.8, "radius": 7.5, "reach": 0.0, "haste": 0.35, "haste_t": 3.0, "shield": 90.0, "shield_t": 3.0, "ai": "team",
			"clip": "Spell_Simple_Enter", "clip_at": 0.2, "text": "You and allies near you run 35% faster and gain a shield for 3 seconds."},
		{"id": "returning_flame", "title": "Returning Flame", "shape": S.NOVA, "damage": 148.0, "heal": 300.0, "windup": 0.5, "recover": 0.3,
			"cooldown": 55.0, "walk": 0.2, "radius": 9.0, "reach": 0.0, "slow": 0.45, "slow_t": 1.5, "tag": "cleanse", "ai": "rescue",
			"clip": "Spell_Simple_Enter", "clip_at": 0.4, "text": "Call the fire back. Allies are healed and freed from stuns and slows. Enemies burn."},
	],
	"ashrunner": [
		{"id": "twin_knives", "title": "Twin Knives", "shape": S.ARC, "basic": true, "damage": 48.0, "windup": 0.13, "recover": 0.13,
			"cooldown": 0.52, "walk": 1.0, "reach": 3.0, "arc": 110.0, "tag": "seam", "ai": "close",
			"clip": "Sword_Regular_A", "clip_at": 0.2, "text": "Quick cuts that step in with you. Every fourth spins you through your enemy and out behind them. From behind they deal 35% more."},
		{"id": "ember_knife", "title": "Ember Knife", "shape": S.BOLT, "damage": 101.0, "windup": 0.2, "recover": 0.14,
			"cooldown": 7.0, "walk": 0.7, "reach": 17.0, "speed": 42.0, "width": 0.35, "slow": 0.35, "slow_t": 1.8, "tag": "seam",
			"clip": "Spell_Simple_Shoot", "clip_at": 0.13, "text": "Throw a burning knife that slows the first enemy it hits."},
		{"id": "cinder_dash", "title": "Cinder Dash", "shape": S.DASH, "damage": 95.0, "windup": 0.08, "recover": 0.08,
			"cooldown": 9.0, "walk": 0.0, "reach": 7.5, "speed": 27.0, "width": 0.9, "tag": "pass_through", "ai": "dive",
			"clip": "Sword_Dash", "clip_at": 0.3, "text": "Cut straight through enemies and come out behind them."},
		{"id": "ash_veil", "title": "Ash Veil", "shape": S.NOVA, "damage": 45.0, "windup": 0.06, "recover": 0.06,
			"cooldown": 15.0, "walk": 1.0, "radius": 4.0, "reach": 0.0, "slow": 0.4, "slow_t": 1.5, "guard": 0.35, "guard_t": 2.5, "haste": 0.3, "haste_t": 2.5, "tag": "self_only", "ai": "team",
			"clip": "Spell_Simple_Enter", "clip_at": 0.2, "text": "Burst into ash. You run faster and take 35% less damage. Enemies close by are slowed."},
		{"id": "last_debt", "title": "Last Debt", "shape": S.DASH, "damage": 230.0, "windup": 0.3, "recover": 0.2,
			"cooldown": 47.0, "walk": 0.3, "reach": 12.0, "speed": 40.0, "width": 1.1, "tag": "last_debt", "ai": "finish",
			"clip": "Sword_Dash", "clip_at": 0.3, "text": "A long, deadly rush. It hits harder the more health the champion has lost, up to double."},
	],
	"chainbound": [
		{"id": "pactlash", "title": "Pactlash", "shape": S.ARC, "basic": true, "damage": 68.0, "windup": 0.24, "recover": 0.18,
			"cooldown": 0.85, "walk": 0.8, "reach": 5.0, "arc": 70.0, "ai": "close",
			"clip": "Sword_Regular_A", "clip_at": 0.2, "text": "Crack the chain in front of you. It reaches farther than a sword."},
		{"id": "debt_collector", "title": "Debt Collector", "shape": S.BOLT, "damage": 90.0, "windup": 0.3, "recover": 0.3,
			"cooldown": 12.0, "walk": 0.3, "reach": 15.0, "speed": 32.0, "width": 0.45, "stun": 0.35, "tag": "hook", "ai": "hook",
			"clip": "Spell_Simple_Shoot", "clip_at": 0.13, "text": "Throw the hook. The first enemy it bites is dragged to your feet."},
		{"id": "chain_traverse", "title": "Chain Traverse", "shape": S.DASH, "windup": 0.16, "recover": 0.08,
			"cooldown": 13.0, "walk": 0.3, "reach": 11.0, "speed": 26.0, "width": 0.6, "tag": "over", "ai": "dive",
			"clip": "Sword_Dash", "clip_at": 0.3, "text": "Swing to the spot you aim at, over walls and over enemies."},
		{"id": "break_the_seal", "title": "Break the Seal", "shape": S.NOVA, "damage": 106.0, "windup": 0.28, "recover": 0.2,
			"cooldown": 10.0, "walk": 0.3, "radius": 5.0, "reach": 5.0, "slow": 0.45, "slow_t": 1.6, "push": -1.8, "ai": "close",
			"clip": "Spell_Simple_Enter", "clip_at": 0.2, "text": "Whip the chain round you. Enemies are pulled in and slowed."},
		{"id": "covenant_severed", "title": "Covenant Severed", "shape": S.ZONE, "damage": 284.0, "windup": 0.35, "recover": 0.25,
			"cooldown": 48.0, "walk": 0.0, "reach": 12.0, "radius": 5.5, "delay": 0.85, "stun": 1.1, "tag": "gather", "ai": "zone",
			"clip": "Spell_Simple_Enter", "clip_at": 0.2, "text": "Chains rise in a circle. Enemies inside are dragged to its heart and held."},
	],
}

const UNITS := {
	"soldier": {"hp": 330.0, "speed": 4.4, "radius": 0.45, "xp": 34.0,
		"attack": {"id": "soldier_hit", "shape": S.ARC, "basic": true, "damage": 17.0, "windup": 0.4, "recover": 0.4, "cooldown": 1.25, "walk": 0.0, "reach": 1.9, "arc": 60.0, "clip": "Sword_Regular_A", "clip_at": 0.2}},
	"acolyte": {"hp": 230.0, "speed": 4.4, "radius": 0.4, "xp": 30.0,
		"attack": {"id": "acolyte_bolt", "shape": S.BOLT, "basic": true, "damage": 23.0, "windup": 0.45, "recover": 0.45, "cooldown": 1.5, "walk": 0.0, "reach": 9.5, "speed": 17.0, "width": 0.3, "clip": "Spell_Simple_Shoot", "clip_at": 0.13}},
	"tower": {"hp": 3050.0, "speed": 0.0, "radius": 2.0, "xp": 160.0,
		"attack": {"id": "tower_shot", "shape": S.BOLT, "basic": true, "damage": 105.0, "windup": 0.45, "recover": 0.2, "cooldown": 1.15, "walk": 0.0, "reach": 15.0, "speed": 24.0, "width": 0.4}},
	"core": {"hp": 5200.0, "speed": 0.0, "radius": 2.6, "xp": 0.0},
	"colossus": {"hp": 3000.0, "speed": 3.4, "radius": 1.5, "xp": 220.0,
		"attack": {"id": "colossus_slam", "shape": S.ZONE, "basic": true, "damage": 115.0, "windup": 0.55, "recover": 0.7, "cooldown": 2.6, "walk": 0.0, "reach": 4.5, "radius": 3.4, "delay": 0.55, "clip": "Sword_Regular_C", "clip_at": 0.62}},
}

## A vow is a pact: a power, and its price. Stats multiply; flags are read by World.
const VOWS := {
	"ruin": {"title": "Vow of Ruin", "gain": "Deal 20% more damage.", "price": "Take 10% more damage.", "damage": 1.2, "taken": 1.1},
	"iron": {"title": "Vow of Iron", "gain": "Gain 30% more health.", "price": "Move 6% slower.", "hp": 1.3, "speed": 0.94},
	"wind": {"title": "Vow of Wind", "gain": "Move 14% faster.", "price": "Lose 8% health.", "speed": 1.14, "hp": 0.92},
	"hours": {"title": "Vow of Hours", "gain": "Abilities return 25% sooner.", "price": "Basic attacks hit 8% softer.", "haste": 0.75, "basic": 0.92},
	"embers": {"title": "Vow of Embers", "gain": "Basic attacks burn for 45% more over 3 seconds.", "price": "Abilities hit 8% softer.", "burn": 0.45, "skill": 0.92},
	"blood": {"title": "Vow of Blood", "gain": "Heal for 16% of the damage you deal to champions, 6% to others.", "price": "Health no longer returns on its own.", "leech": 0.16, "regen": 0.0},
	"hunt": {"title": "Vow of the Hunt", "gain": "Deal 40% more to champions below half health.", "price": "Deal 5% less to those above it.", "execute": 1.4, "opener": 0.95},
	"siege": {"title": "Vow of Siege", "gain": "Deal 60% more to towers and the Oathstone.", "price": "Deal 6% less to champions.", "siege": 1.6, "duel": 0.94},
	"echo": {"title": "Vow of Echo", "gain": "Every fourth basic attack bursts around its target.", "price": "Attack 8% slower.", "echo": 1.0, "attack_speed": 0.92},
	"thorns": {"title": "Vow of Thorns", "gain": "Return 16% of the damage champions deal to you.", "price": "Deal 6% less damage.", "thorns": 0.16, "damage": 0.94},
	"defiance": {"title": "Vow of Defiance", "gain": "Falling below 35% health grants a shield. Once every 40 seconds.", "price": "Lose 6% health.", "defy": 0.35, "hp": 0.94},
	# Vows of one champion. Each rewrites an ability (`slot` and `patch`), so a kit grows its own way.
	"avalanche": {"title": "Vow of the Avalanche", "champion": "oathwarden", "slot": 1, "gain": "Breach goes farther and briefly stuns everyone in its way.", "price": "It returns 3 seconds later.",
		"patch": {"tag": "plough", "reach": 11.0, "width": 1.1, "stun": 0.55, "cooldown": 14.0}},
	"verdict": {"title": "Vow of the Verdict", "champion": "oathwarden", "slot": 3, "gain": "Clear the Hall strikes all around you and stuns.", "price": "It hits 35% softer.",
		"patch": {"arc": 360.0, "stun": 0.4, "push": 2.5, "damage": 102.0}},
	"three_clauses": {"title": "Vow of Three Clauses", "champion": "ruinscribe", "slot": 2, "gain": "Unmaking Lance splits into three.", "price": "Each lance hits a third softer.",
		"patch": {"fan": 3, "fan_gap": 9.0, "damage": 75.0}},
	"refrain": {"title": "Vow of the Refrain", "champion": "ruinscribe", "slot": 1, "gain": "Binding Glyph bursts three times.", "price": "Each burst hits half as hard and holds for less.",
		"patch": {"strikes": 3, "damage": 54.0, "root": 0.4}},
	"split_shaft": {"title": "Vow of the Split Shaft", "champion": "thornwright", "slot": 0, "gain": "Longbow looses three arrows at once.", "price": "Each hits 32% softer and flies less far.",
		"patch": {"fan": 3, "fan_gap": 7.0, "damage": 27.0, "reach": 19.0}},
	"open_road": {"title": "Vow of the Open Road", "champion": "thornwright", "slot": 3, "gain": "Hunter's Roll returns in half the time.", "price": "Take 5% more damage.", "taken": 1.05,
		"patch": {"cooldown": 4.5}},
	"carried_flame": {"title": "Vow of the Carried Flame", "champion": "lanternkeeper", "slot": 2, "gain": "Lantern Light follows you and burns longer.", "price": "You can no longer place it far away.",
		"patch": {"tag": "follow", "reach": 0.0, "radius": 4.6, "strikes": 9}},
	"white_fire": {"title": "Vow of White Fire", "champion": "lanternkeeper", "slot": 1, "gain": "Searing Light passes through everyone and stuns them all.", "price": "It returns 3 seconds later.",
		"patch": {"pierce": true, "width": 0.8, "cooldown": 13.0}},
	"scattered_embers": {"title": "Vow of Scattered Embers", "champion": "ashrunner", "slot": 1, "gain": "Ember Knife throws five knives. Up close they all hit.", "price": "Each knife hits half as hard.",
		"patch": {"fan": 5, "fan_gap": 8.0, "damage": 50.0}},
	"unpaid_debt": {"title": "Vow of the Unpaid Debt", "champion": "ashrunner", "slot": 2, "gain": "Cinder Dash returns in half the time.", "price": "Lose 5% health.", "hp": 0.95,
		"patch": {"cooldown": 4.8}},
	"long_reckoning": {"title": "Vow of the Long Reckoning", "champion": "chainbound", "slot": 1, "gain": "Debt Collector passes through and drags everyone it touches.", "price": "It returns 2 seconds later.",
		"patch": {"pierce": true, "cooldown": 14.0}},
	"shackles": {"title": "Vow of Shackles", "champion": "chainbound", "slot": 3, "gain": "Break the Seal reaches farther and roots enemies.", "price": "It returns 2 seconds later.",
		"patch": {"radius": 6.5, "reach": 6.5, "root": 0.9, "cooldown": 12.0}},
	# Great vows, offered once, last. A champion's own changes its strongest ability.
	"giant": {"title": "Vow of the Giant", "great": true, "icon": "iron", "gain": "Gain 40% more health and stand taller.", "price": "Move 6% slower.", "hp": 1.4, "speed": 0.94},
	"wildfire": {"title": "Vow of Wildfire", "great": true, "icon": "embers", "gain": "Deal 24% more damage.", "price": "Take 12% more damage.", "damage": 1.24, "taken": 1.12},
	"quicksilver": {"title": "Vow of Quicksilver", "great": true, "icon": "wind", "gain": "Attack 30% faster and move 8% faster.", "price": "Lose 10% health.", "attack_speed": 1.3, "speed": 1.08, "hp": 0.9},
	"long_watch": {"title": "Vow of the Long Watch", "great": true, "icon": "last_door", "champion": "oathwarden", "slot": 4, "gain": "The Last Door is far wider, stuns longer and shields more.", "price": "It returns 10 seconds later.",
		"patch": {"radius": 9.5, "stun": 1.4, "shield": 360.0, "cooldown": 65.0}},
	"final_draft": {"title": "Vow of the Final Draft", "great": true, "icon": "unmaking_word", "champion": "ruinscribe", "slot": 4, "gain": "Unmaking Word is spoken twice.", "price": "Each time hits 30% softer.",
		"patch": {"strikes": 2, "damage": 255.0}},
	"endless_rain": {"title": "Vow of Endless Rain", "great": true, "icon": "thornstorm", "champion": "thornwright", "slot": 4, "gain": "Thornstorm falls in eight waves over a wider circle.", "price": "Each wave hits 15% softer.",
		"patch": {"strikes": 8, "radius": 5.8, "damage": 86.0}},
	"second_dawn": {"title": "Vow of the Second Dawn", "great": true, "icon": "returning_flame", "champion": "lanternkeeper", "slot": 4, "gain": "Returning Flame reaches farther and heals half again as much.", "price": "It returns 8 seconds later.",
		"patch": {"radius": 12.0, "heal": 450.0, "cooldown": 63.0}},
	"paid_in_full": {"title": "Vow of Paid in Full", "great": true, "icon": "last_debt", "champion": "ashrunner", "slot": 4, "gain": "Last Debt returns 21 seconds sooner.", "price": "Lose 6% health.", "hp": 0.94,
		"patch": {"cooldown": 26.0}},
	"whole_chain": {"title": "Vow of the Whole Chain", "great": true, "icon": "covenant_severed", "champion": "chainbound", "slot": 4, "gain": "Covenant Severed is far wider and holds longer.", "price": "It takes a moment longer to close.",
		"patch": {"radius": 7.5, "stun": 1.35, "delay": 1.05}},
}
## Order a bot prefers its vows in.
const BOT_VOWS := {
	"oathwarden": ["avalanche", "iron", "thorns", "verdict", "defiance", "blood", "hours", "long_watch", "giant"],
	"ruinscribe": ["three_clauses", "hours", "ruin", "refrain", "hunt", "defiance", "wind", "wildfire", "final_draft"],
	"thornwright": ["split_shaft", "ruin", "embers", "open_road", "echo", "siege", "hunt", "endless_rain", "quicksilver"],
	"lanternkeeper": ["carried_flame", "hours", "defiance", "white_fire", "iron", "wind", "thorns", "second_dawn", "giant"],
	"ashrunner": ["unpaid_debt", "hunt", "blood", "scattered_embers", "ruin", "defiance", "wind", "paid_in_full", "wildfire"],
	"chainbound": ["long_reckoning", "iron", "blood", "shackles", "defiance", "hunt", "ruin", "whole_chain", "giant"],
}

static var _cache := {}


## Both sides of a match: `first` and two friends against the other three.
static func sides(first: String, random_seed: int) -> Array:
	var ours := party(first, random_seed)
	var theirs := ORDER.filter(func(k: String) -> bool: return k not in ours)
	return [ours, theirs]


## Three champions for a side. `first` leads and the seed picks who joins.
static func party(first: String, random_seed: int) -> Array[String]:
	var others := ORDER.filter(func(k: String) -> bool: return k != first)
	var a := posmod(random_seed, others.size())
	@warning_ignore("integer_division")
	var b := (a + 1 + posmod(random_seed / others.size(), others.size() - 1)) % others.size()
	return [first, others[a], others[b]]


static func abilities(champion: String) -> Array[Ability]:
	if not _cache.has(champion):
		var list: Array[Ability] = []
		for d: Dictionary in ABILITIES[champion]:
			list.append(Ability.make(d))
		_cache[champion] = list
	return _cache[champion]


static func attack(unit: String) -> Ability:
	var key := "unit:" + unit
	if not _cache.has(key):
		_cache[key] = Ability.make(UNITS[unit].attack) if UNITS[unit].has("attack") else null
	return _cache[key]


static func xp_to_next(level: int) -> float:
	# Quick at first, then slower, so the last level lands late in a match.
	return 130.0 + 70.0 * (level - 1) + 20.0 * (level - 1) * (level - 1)
