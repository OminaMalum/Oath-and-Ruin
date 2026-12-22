extends SceneTree
## Plays whole bot matches as fast as the machine allows and prints one line
## each. godot --headless --path . -s tools/soak.gd -- 8

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 4
	var first := int(args[1]) if args.size() > 1 else 1
	var wins := [0, 0]
	for m in range(first, first + n):
		var w := World.new()
		@warning_ignore("integer_division")
		var side := Kits.party(Kits.ORDER[m % 5], m / 5)
		w.start([side, side], m, -1)
		var seen := {}
		w.event.connect(func(what: String, d: Dictionary) -> void:
			seen[what] = seen.get(what, 0) + 1
			if what in ["tower_down", "bound"]:
				seen["log"] = seen.get("log", "") + " %s%d@%d" % [what[0], d.unit.team, int(w.time)])
		var clock := Time.get_ticks_msec()
		var stuck := {}
		var most := 0
		while w.winner < 0 and w.time < 1500.0:
			w.step()
			most = maxi(most, w.units.size())
			if int(w.time / World.DT) % 60 == 0:
				for c in w.champions:
					if c.alive and Field.clearance(c.pos) < c.radius - 0.1:
						stuck[c.label] = stuck.get(c.label, 0) + 1
		var took := (Time.get_ticks_msec() - clock) / 1000.0
		if w.winner >= 0:
			wins[w.winner] += 1
		var line := "seed %d  winner %d  %.1f min  kills %d-%d  in %.1fs (%.0fx)  units<=%d%s" % [m, w.winner, w.time / 60.0, w.score[0], w.score[1], took, w.time / took, most, seen.get("log", "")]
		for c in w.champions:
			line += "\n    %d %-12s L%d %d/%d/%d dealt %d healed %d  %s" % [c.team, c.label, c.level, c.kills, c.deaths, c.assists, c.dealt, c.healed, " ".join(c.vows)]
		if stuck.size():
			line += "\n    INSIDE WALLS " + str(stuck)
		print(line)
	print("wins ", wins)
	quit()
