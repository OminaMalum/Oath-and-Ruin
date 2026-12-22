extends SceneTree
## Fast checks on the rules: godot --headless --path . -s tools/tests.gd

var _bad := 0
var _n := 0


func _init() -> void:
	for t: Callable in [_mirror, _bolt_hits_wall, _swing, _tower_order, _vow, _blink, _rush, _clause, _roll, _return, _crack, _colossus, _allies, _surge, _signature, _ember, _healer, _ashrunner, _chainbound, _plea, _practice, _parties, _replay, _data]:
		t.call()
	print("%d checks, %d failed" % [_n, _bad])
	quit(1 if _bad else 0)


func _ok(what: String, yes: bool) -> void:
	_n += 1
	if not yes:
		_bad += 1
		print("FAILED  ", what)


## A quiet world: one champion a side, no waves, nobody thinks.
func _duel(a: String, b: String, at_a: Vector2, at_b: Vector2) -> World:
	var w := World.new()
	w.start([[a], [b]], 1)
	w._wave_at = 1e9
	w.champions[0].pos = at_a
	w.champions[1].pos = at_b
	return w


func _run(w: World, seconds: float, press := 0, aim := Vector2.INF, move := Vector2.ZERO) -> void:
	var c := Unit.Command.new()
	c.aim = aim if aim != Vector2.INF else w.champions[1].pos
	c.move = move
	c.press = press
	var still := Unit.Command.new()
	still.aim = w.champions[1].pos + Vector2(0, 1)
	for i in roundi(seconds / World.DT):
		w.step({w.champions[0].id: c, w.champions[1].id: still})
		c.press = 0


func _mirror() -> void:
	Field.setup()
	var same := true
	for i in 400:
		var p := Vector2(randf_range(-44, 44), randf_range(0, 82))
		same = same and absf(Field.clearance(p) - Field.clearance(Vector2(p.x, -p.y))) < 0.01
	_ok("both halves of the arena match", same)
	_ok("a path joins the two bases", Field.path(Field.SPAWN, -Field.SPAWN).size() > 20)
	for t in Field.TOWERS:
		_ok("a tower stands on open floor", Field.clearance(t) > 2.5)


func _bolt_hits_wall() -> void:
	var w := _duel("ruinscribe", "oathwarden", Vector2(6, 0), Vector2(16, 0))
	_run(w, 2.0, 1)
	_ok("walls stop a bolt", w.champions[1].hp == w.champions[1].max_hp)
	w = _duel("ruinscribe", "oathwarden", Vector2(0, 6), Vector2(0, -4))
	_run(w, 2.0, 1)
	_ok("a clear bolt lands", w.champions[1].hp < w.champions[1].max_hp)


func _swing() -> void:
	var w := _duel("oathwarden", "ruinscribe", Vector2(0, 2), Vector2(0, 0))
	var took: Array[float] = []
	for i in 3:
		var hp := w.champions[1].hp
		_run(w, 0.9, 1)
		took.append(hp - w.champions[1].hp)
	_ok("the third swing hits harder", took[2] > took[0] * 1.4 and took[0] > 0.0)


func _tower_order() -> void:
	var w := _duel("thornwright", "oathwarden", Vector2(0, 60), Vector2(0, -70))
	var inner: Unit = w.towers[1][1]
	w._hurt(w.champions[0], inner, 500.0, w.champions[0].kit[0])
	_ok("the inner tower is warded first", inner.hp == inner.max_hp)
	w._kill(null, w.towers[1][0])
	w._hurt(w.champions[0], inner, 500.0, w.champions[0].kit[0])
	_ok("and open once the outer falls", inner.hp < inner.max_hp)
	w._kill(null, inner)
	w._hurt(w.champions[0], w.cores[1], 1e6, w.champions[0].kit[0])
	_ok("breaking the Oathstone wins", w.winner == 0)


func _vow() -> void:
	var w := _duel("oathwarden", "oathwarden", Vector2(0, 60), Vector2(0, -60))
	var u := w.champions[0]
	w._gain_xp(u, Kits.xp_to_next(1) + 1.0)
	_ok("level two offers three vows", u.level == 2 and u.offers.size() == 3)
	u.offers = ["iron", "wind", "ruin"]
	var hp := u.max_hp
	w.take_vow(u, 0)
	_ok("a vow gives", u.max_hp > hp * 1.25)
	_ok("and a vow takes", u.speed() < u.base_speed)
	_ok("the offer is spent", u.offers.is_empty())


func _blink() -> void:
	var w := _duel("ruinscribe", "oathwarden", Vector2(6, 0), Vector2(0, -30))
	_run(w, 0.4, 8, Vector2(6, -10), Vector2(1, 0))
	_ok("a blink never ends inside a wall", Field.clearance(w.champions[0].pos) >= 0.4)


func _rush() -> void:
	var w := _duel("oathwarden", "ruinscribe", Vector2(0, 7), Vector2(0, 0))
	var stunned := [false]
	w.event.connect(func(what: String, _d: Dictionary) -> void: stunned[0] = stunned[0] or what == "stun")
	_run(w, 0.8, 2)
	_ok("the rush stuns and stops at its target", stunned[0] and w.champions[0].pos.y > 0.0)


func _clause() -> void:
	var w := _duel("ruinscribe", "oathwarden", Vector2(0, 10), Vector2(0, 0))
	_run(w, 0.8, 4)
	var plain := w.champions[1].max_hp - w.champions[1].hp
	w.champions[1].hp = w.champions[1].max_hp
	w.champions[1].inscribed_t = 5.0
	w.champions[0].cooldowns[2] = 0.0
	_run(w, 0.8, 4)
	_ok("an inscribed target takes more", w.champions[1].max_hp - w.champions[1].hp > plain * 1.5)
	_ok("and shields the scribe", w.champions[0].shield > 0.0)


func _roll() -> void:
	var w := _duel("thornwright", "oathwarden", Vector2(0, 14), Vector2(0, 0))
	_run(w, 0.7, 8, Vector2.INF, Vector2(1, 0))
	_ok("a roll moves her sideways and readies an arrow", w.champions[0].pos.x > 4.0 and w.champions[0].keen_t > 0.0)


func _allies() -> void:
	var w := World.new()
	w.start([["oathwarden", "ruinscribe"], ["thornwright"]], 1)
	w._wave_at = 1e9
	var me := w.champions[0]
	me.pos = Vector2(0, 40)
	w.champions[1].pos = Vector2(0.7, 40)
	var c := Unit.Command.new()
	c.move = Vector2(1, 0)
	c.aim = Vector2(9, 40)
	var against := Unit.Command.new()
	against.move = Vector2(-1, 0)
	against.aim = Vector2(-9, 40)
	for i in 30:
		w.step({me.id: c, w.champions[1].id: against, w.champions[2].id: Unit.Command.new()})
	_ok("an ally in the way does not stop you", me.pos.x > 2.4)
	w.close()


func _surge() -> void:
	var w := _duel("oathwarden", "ruinscribe", Vector2(0, 40), Vector2(0, -40))
	var u := w.champions[0]
	u.cooldowns[1] = 8.0
	u.hp = u.max_hp * 0.5
	w._kill(u, w.champions[1])
	_ok("a takedown halves the wait for abilities", absf(u.cooldowns[1] - 4.0) < 0.01)
	_ok("and gives breath and speed", u.hp > u.max_hp * 0.55 and u.haste_t > 2.0)
	_run(w, 4.0, 0, Vector2.INF, Vector2(0, -1))
	_ok("a champion out of a fight runs", u.run > 0.3)
	u.hurt_t = 0.0
	_run(w, 0.1, 0, Vector2.INF, Vector2(0, -1))
	_ok("and a blow ends the run", u.run == 0.0)


func _signature() -> void:
	for key: String in Kits.ORDER:
		var w := _duel(key, "oathwarden" if key != "oathwarden" else "ruinscribe", Vector2(0, 10), Vector2(0, -30))
		var u := w.champions[0]
		var plain := Kits.abilities(key).duplicate()
		var own := Kits.VOWS.keys().filter(func(v: String) -> bool: return Kits.VOWS[v].get("champion", "") == key)
		_ok(key + " has two vows of its own and a great one", own.size() == 3)
		w._offer(u)
		_ok(key + " is first offered what anyone can swear", u.offers.size() == 3 and not u.offers.any(func(v: String) -> bool: return v in own))
		w.take_vow(u, 0)
		w._offer(u)
		_ok(key + " then has to choose between its own two", u.offers.size() == 3 and own[0] in u.offers and own[1] in u.offers)
		w.take_vow(u, 0)
		w._offer(u)
		_ok(key + " is offered great vows last", u.offers.size() == 3 and u.offers.all(func(v: String) -> bool: return Kits.VOWS[v].has("great")))
		u.vows.clear()
		for v: String in own:
			u.offers.assign([v])
			w.take_vow(u, 0)
			var slot: int = Kits.VOWS[v].slot
			_ok(v + " rewrites its ability", u.kit[slot] != plain[slot] and u.kit[slot].id == plain[slot].id and u.kit[slot].clip == plain[slot].clip)
		_ok(key + " leaves everyone else's kit alone", Kits.abilities(key) == plain)
	var w := _duel("thornwright", "oathwarden", Vector2(0, 14), Vector2(0, 0))
	w.champions[0].offers.assign(["split_shaft"])
	w.take_vow(w.champions[0], 0)
	var shot := [0]
	w.event.connect(func(what: String, _d: Dictionary) -> void: shot[0] += 1 if what == "bolt" else 0)
	_run(w, 0.5, 1)
	_ok("the split shaft looses three arrows", shot[0] == 3)
	w = _duel("lanternkeeper", "oathwarden", Vector2(0, 14), Vector2(0, -40))
	w.champions[0].offers.assign(["carried_flame"])
	w.take_vow(w.champions[0], 0)
	_run(w, 2.0, 4, Vector2.INF, Vector2(0, 1))
	_ok("the carried flame follows its keeper", w.zones.size() == 1 and w.zones[0].pos.distance_to(w.champions[0].pos) < 0.2 and w.champions[0].pos.y > 18.0)


func _ember() -> void:
	var w := _duel("oathwarden", "ruinscribe", Field.EMBERS[0], Vector2(0, -60))
	var spot := w.ember_spot
	w.time = w.ember_at - 1.0
	_run(w, 1.2)
	_ok("an ember lands on a flank", w.ember == 2 and Field.clearance(spot) > 2.0)
	w.champions[1].pos = spot + Vector2(0, -3)
	_run(w, 3.0)
	_ok("nobody takes it while both stand there", w.ember == 2)
	w.champions[1].pos = Vector2(0, -60)
	_run(w, 3.0)
	_ok("alone he takes it for his team", w.ember == 0 and w.champions[0].ember_t > 20.0 and w.champions[1].ember_t <= 0.0)
	_ok("and the next falls on the other flank", w.ember_spot.x * spot.x < 0.0)


## A keeper with a wounded friend beside him, and one enemy out of reach.
func _healer() -> void:
	var w := World.new()
	w.start([["lanternkeeper", "thornwright"], ["oathwarden"]], 1)
	w._wave_at = 1e9
	var keeper := w.champions[0]
	var friend := w.champions[1]
	var foe := w.champions[2]
	keeper.level = 4
	var c := Unit.Command.new()
	var still := Unit.Command.new()
	var orders := {keeper.id: c, friend.id: still, foe.id: still}
	var play := func(press: int, seconds: float) -> void:
		c.press = press
		c.aim = friend.pos
		for i in roundi(seconds / World.DT):
			w.step(orders)
			c.press = 0
	keeper.pos = Vector2(0, 10)
	friend.pos = Vector2(0, 6)
	foe.pos = Vector2(1.5, 6)
	friend.hp = friend.max_hp * 0.5
	var was := friend.hp
	var foe_was := foe.hp
	play.call(4, 3.5)
	_ok("lantern light heals a friend in it", friend.hp > was + 100.0)
	_ok("and burns an enemy in it", foe.hp < foe_was)
	_ok("healing is counted", keeper.healed > 100.0)
	friend.slow = 0.5
	friend.slow_t = 9.0
	friend.root_t = 9.0
	friend.hp = 100.0
	play.call(16, 0.8)
	_ok("returning flame frees a friend", friend.slow_t <= 0.0 and friend.root_t <= 0.0)
	_ok("and heals more near death", friend.hp > 100.0 + 300.0 * 1.4)
	play.call(8, 0.4)
	_ok("lead them home gives speed and a shield", friend.haste_t > 0.0 and friend.shield > 0.0)
	w._hurt(friend, foe, 99999.0, null)
	_ok("a healer shares in the kill", keeper.assists == 1)


func _ashrunner() -> void:
	var front := _duel("ashrunner", "oathwarden", Vector2(0, 8), Vector2(0, 6))
	front.champions[1].face(Vector2(0, 1))
	front._strike(front.champions[0], front.champions[1], front.champions[0].kit[0], 1.0, Vector2(0, -1))
	var back := _duel("ashrunner", "oathwarden", Vector2(0, 8), Vector2(0, 6))
	back.champions[1].face(Vector2(0, -1))
	back._strike(back.champions[0], back.champions[1], back.champions[0].kit[0], 1.0, Vector2(0, -1))
	_ok("a blow from behind deals 35% more", absf(back.champions[0].dealt / front.champions[0].dealt - 1.35) < 0.01)
	var w := _duel("ashrunner", "oathwarden", Vector2(0, 8), Vector2(0, 5))
	_run(w, 0.8, 4, Vector2(0, 0))
	_ok("cinder dash passes through a champion", w.champions[0].pos.y < 3.0 and w.champions[0].dealt > 50.0)
	w = _duel("ashrunner", "oathwarden", Vector2(0, 8), Vector2(0, 5.4))
	for i in 4:
		_run(w, 0.6, 1)
	_ok("the fourth cut of the knives crosses the target", w.champions[0].pos.y < w.champions[1].pos.y - 0.5)
	w = _duel("thornwright", "oathwarden", Vector2(0, 8), Vector2(0, 0))
	var hops := [0]
	w.event.connect(func(what: String, _d: Dictionary) -> void: hops[0] += 1 if what == "slip" else 0)
	for i in 4:
		_run(w, 1.0, 1, Vector2.INF, Vector2(0, 1))
	_ok("every second arrow on the move carries her on", hops[0] == 2)


func _chainbound() -> void:
	var w := _duel("chainbound", "ruinscribe", Vector2(0, 10), Vector2(0, 0))
	_run(w, 1.4, 2, Vector2(0, 0))
	var d := w.champions[0].pos.distance_to(w.champions[1].pos)
	_ok("the hook drags a champion to her feet", d < 2.6 and w.champions[0].pos.y > 9.0)
	_ok("and readies a heavy lash", w.champions[0].keen_t > 0.0)
	w = _duel("chainbound", "ruinscribe", Vector2(8.0, 25), Vector2(0, -40))
	_run(w, 1.2, 4, Vector2(19, 25))
	_ok("a swing crosses the wall between lane and flank", w.champions[0].pos.x > 14.0 and Field.clearance(w.champions[0].pos) > 0.0)
	w = _duel("chainbound", "ruinscribe", Vector2(0, 10), Vector2(4, 0))
	w.champions[0].level = 5
	_run(w, 1.7, 16, Vector2(0, 0))
	_ok("her circle drags foes to its heart", w.champions[1].pos.distance_to(Vector2(0, 0)) < 2.0)


func _plea() -> void:
	var w := World.new()
	w.start([["oathwarden", "ruinscribe", "thornwright"], ["ashrunner", "lanternkeeper", "chainbound"]], 4)
	w._wave_at = 1e9
	var me := w.champions[0]
	for i in 3:
		w.champions[i].pos = Vector2(i * 2.0 - 2.0, 34)
		w.champions[3 + i].pos = Vector2(0, -70)
	var said := [0]
	w.event.connect(func(what: String, _d: Dictionary) -> void: said[0] += 1 if what == "answer" else 0)
	var spot := Vector2(-14, 34)
	var c := Unit.Command.new()
	c.aim = spot
	c.plea = 1
	for i in 300:
		w.step({me.id: c})
		c.plea = 0
	_ok("both allies answer a call", said[0] == 2)
	_ok("and come to the spot", w.champions[1].pos.distance_to(spot) < 5.0 and w.champions[2].pos.distance_to(spot) < 5.0)
	c.plea = 2
	for i in 420:
		w.step({me.id: c})
		c.plea = 0
	_ok("they fall back behind the tower when told", w.champions[1].pos.y > 25.0 and w.champions[2].pos.y > 25.0 and w.pleas[0].fall_back)
	w.close()


func _practice() -> void:
	var w := World.new()
	w.start_practice("ashrunner", 3)
	for i in 60 * 20:
		w.step({w.champions[0].id: Unit.Command.new()})
	_ok("the practice yard stays quiet", w.units.size() == 4 + 4 + 2 and w.winner < 0 and w.champions[0].hp == w.champions[0].max_hp)
	_ok("with everything unlocked", w.champions[0].level == Kits.MAX_LEVEL and w.champions[0].unlocked(4))
	w._kill(w.champions[0], w.champions[1])
	for i in 150:
		w.step({w.champions[0].id: Unit.Command.new()})
	_ok("and a fallen target stands up again at its post", w.champions[1].alive and w.champions[1].pos.distance_to(w.champions[1].home) < 0.5)
	w.close()


func _parties() -> void:
	var fine := true
	var out := {}
	for k: String in Kits.ORDER:
		for i in 20:
			var p := Kits.party(k, i)
			var both: Array = Kits.sides(k, i)
			fine = fine and (both[1] as Array).size() == 3 and p[0] not in both[1] and p[1] not in both[1] and p[2] not in both[1]
			fine = fine and p.size() == 3 and p[0] == k and p[1] != p[2] and p[1] != k and p[2] != k
			out[str(p)] = true
	_ok("a party is three different champions, the pick first", fine)
	_ok("every pick meets every partner", out.size() == 6 * 5 * 4)


func _return() -> void:
	var w := _duel("oathwarden", "ruinscribe", Vector2(0, 10), Vector2(0, -30))
	var u := w.champions[0]
	u.face(u.home)
	w._kill(null, u)
	u.cooldowns[1] = 7.0
	_run(w, 8.0)
	_ok("a fallen champion comes back", u.alive)
	_ok("with abilities that kept recovering", u.cooldowns[1] <= 0.0)
	_ok("and faces the fight", u.facing().dot(-u.home.normalized()) > 0.99)


func _crack() -> void:
	var w := _duel("oathwarden", "ruinscribe", Vector2(0, 70), Vector2(0, -70))
	w.time = World.CRACK_AT
	w._kill(null, w.towers[1][0])
	_run(w, 60.0)
	_ok("stones crack late in a match", w.cores[0].hp < w.cores[0].max_hp * 0.9)
	_ok("faster for the side missing a tower", w.cores[1].hp < w.cores[0].hp)
	_run(w, 400.0)
	_ok("so somebody always wins", w.winner == 0)


func _colossus() -> void:
	var w := _duel("oathwarden", "oathwarden", Vector2(20, 0), Vector2(0, -60))
	w.colossus_at = 0.0
	_run(w, 0.1)
	_ok("the Colossus wakes in the court", w.colossus != null)
	w._kill(w.champions[0], w.colossus)
	_run(w, 0.1)
	var ours := w.units.filter(func(u: Unit) -> bool: return u.kind == Unit.Kind.COLOSSUS and u.team == 0)
	_ok("and the game knows which one marches", ours.size() == 1 and w.marching == ours[0] and w.colossus == null)
	_ok("and marches for whoever breaks it", ours.size() == 1)
	_run(w, 25.0)
	_ok("it finds its way out to the lane", absf((ours[0] as Unit).pos.x) < Field.LANE)


func _replay() -> void:
	var ends: Array = []
	for i in 2:
		var w := World.new()
		w.start([Kits.ORDER, Kits.ORDER], 42, -1)
		for k in 3000:
			w.step()
		ends.append(w.champions.map(func(u: Unit) -> Array: return [u.pos, u.hp, u.xp]))
	_ok("the same seed plays the same match", ends[0] == ends[1])


func _data() -> void:
	for key in Kits.ORDER:
		var kit := Kits.abilities(key)
		_ok(key + " has five abilities", kit.size() == 5)
		for a in kit:
			_ok(a.id + " has an icon", ResourceLoader.exists("res://assets/ui/icons/%s.svg" % a.id))
			_ok(a.id + " says what it does", a.text.length() > 10)
		_ok(key + " says how to beat it", String(Kits.CHAMPIONS[key].beat).length() > 10)
	for v: String in Kits.VOWS:
		_ok(v + " has an icon", ResourceLoader.exists("res://assets/ui/icons/%s.svg" % Kits.VOWS[v].get("icon", v)))
		_ok(v + " has a price", String(Kits.VOWS[v].price).length() > 5)
