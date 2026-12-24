class_name Hud
extends CanvasLayer
## The match interface. Big, still and quiet until something matters.

## The first match teaches this many things, one at a time, and waits for each.
const LESSONS := 6
const VOW_WIDE := 350.0

var battle: Battle
var plates: Plates
var map: MiniMap

var _face: Control
var _feed: Array[Dictionary] = []
var _call := {"title": "", "sub": "", "c": Color.WHITE, "t": 99.0, "for": 3.0, "loud": false}
var _calls: Array[Dictionary] = []
var _refused := PackedFloat32Array([9, 9, 9, 9, 9])
var _ready_t := PackedFloat32Array([9, 9, 9, 9, 9])
var _was_cooling := [false, false, false, false, false]
var _hurt := 0.0
## Where recent blows came from: {by, at, t, big}.
var _blows: Array[Dictionary] = []
var _aimed_t := 9.0
var _hp_slow := 1.0
var _boss_slow := 1.0
var _wound: ColorRect
var _killer := ""
var _tip := ""
var _lesson := 0
## Where the goal line points, or INF when it points nowhere.
var goal_at := Vector2.INF
var _lesson_t := 0.0


func _ready() -> void:
	_wound = ColorRect.new()
	_wound.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wound.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; uniform float hurt = 0.0; uniform float grey = 0.0; uniform sampler2D screen : hint_screen_texture, filter_linear; void fragment() { vec3 c = texture(screen, SCREEN_UV).rgb; float g = dot(c, vec3(0.3, 0.55, 0.15)); c = mix(c, vec3(g) * 0.75, grey); vec2 p = (UV - 0.5) * 2.0; float v = smoothstep(0.55, 1.5, length(p * vec2(0.95, 1.0))); c = mix(c, vec3(0.45, 0.02, 0.01), v * hurt); COLOR = vec4(c * (1.0 - v * 0.28), 1.0); }"
	_wound.material = m
	add_child(_wound)
	plates = Plates.new()
	plates.battle = battle
	add_child(plates)
	_face = Control.new()
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_paint)
	add_child(_face)
	map = MiniMap.new()
	map.battle = battle
	add_child(map)
	map.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 26)
	map.pivot_offset = map.size
	_fit()
	announce("The Pact is broken", "Push with your soldiers. Break the enemy Oathstone.", Look.IVORY, 4.5)


## Draws the whole layout larger or smaller, still pinned to the screen's edges.
func _fit() -> void:
	_face.scale = Vector2.ONE * Settings.hud
	_face.size = _face.get_viewport_rect().size / Settings.hud
	map.scale = _face.scale


func _process(delta: float) -> void:
	_fit()
	if battle.opening:
		return
	var me := battle.me
	for i in 5:
		_refused[i] += delta
		_ready_t[i] += delta
		var cooling := me.cooldowns[i] > 0.0
		if _was_cooling[i] and not cooling and i > 0:
			_ready_t[i] = 0.0
		_was_cooling[i] = cooling
	for i in range(_feed.size() - 1, -1, -1):
		_feed[i].t += delta
		if _feed[i].t > 6.5:
			_feed.remove_at(i)
	_call.t += delta
	if _call.t > _call["for"] and not _calls.is_empty():
		_call = _calls.pop_front()
	_teach(delta)
	_aimed_t += delta
	for i in range(_blows.size() - 1, -1, -1):
		_blows[i].t += delta
		if _blows[i].t > 1.1:
			_blows.remove_at(i)
	_hurt = move_toward(_hurt, 0.0, delta * 1.5)
	var part := me.hp / me.max_hp
	_hp_slow = maxf(part, move_toward(_hp_slow, part, delta * 0.45))
	var low := clampf((0.32 - part) * 2.6, 0.0, 0.6) if me.alive else 0.0
	var m := _wound.material as ShaderMaterial
	m.set_shader_parameter("hurt", maxf(_hurt, low * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006))))
	m.set_shader_parameter("grey", 0.0 if me.alive or battle.world.winner >= 0 else 0.85)
	_face.queue_redraw()


func _lesson_line() -> String:
	match _lesson:
		0:
			if Keys.pad:
				return "Move with the left stick. Look with the right stick."
			return "Move with %s %s %s %s. Look with the mouse." % [Keys.label("ahead"), Keys.label("left"), Keys.label("back"), Keys.label("right")]
		1:
			return "Hold %s to attack." % (Keys.label("slot0") if Keys.pad else "the left mouse button" if Keys.codes.slot0 == -MOUSE_BUTTON_LEFT else Keys.label("slot0"))
		2:
			return "Hold %s to aim. Let go to cast." % Keys.label("slot1")
		3:
			return "Try %s and %s the same way." % [Keys.label("slot2"), Keys.label("slot3")]
		4:
			return "Aim somewhere and press %s. Your allies will come." % Keys.label("gather")
	return "Press 1, 2 or 3 to swear a vow."


func _teach(delta: float) -> void:
	if Settings.taught or battle.autoplay or battle.world.time < 5.0:
		return
	var me := battle.me
	var done: bool = [me.pos.distance_to(me.home) > 6.0, me.cooldowns[0] > 0.0, me.cooldowns[1] > 0.0,
			me.cooldowns[2] > 0.0 or me.cooldowns[3] > 0.0, battle.world.pleas[me.team] != null, not me.vows.is_empty()][_lesson]
	# Every line stays long enough to read, even when the player is ahead of it.
	_lesson_t += delta
	if done and _lesson_t > 2.5:
		_lesson += 1
		_lesson_t = 0.0
		battle.sounds.ear("ui_click", -8.0)
		if _lesson >= LESSONS:
			_lesson = 0
			Settings.taught = true
			Settings.save_file()


## `loud` is for what changes the match. The rest is one small line.
func announce(title: String, sub := "", c := Look.IVORY, seconds := 3.0, loud := true) -> void:
	var n := {"title": title, "sub": sub, "c": c, "t": 0.0, "for": seconds, "loud": loud}
	if _call.t > _call["for"]:
		_call = n
	elif _calls.size() < 3:
		_calls.append(n)


func refuse(slot: int) -> void:
	_refused[slot] = 0.0


func on_event(what: String, d: Dictionary) -> void:
	var me := battle.me
	match what:
		"heal":
			plates.heal(d)
		"hit":
			plates.hit(d)
			if d.unit == me:
				_hurt = clampf(_hurt + float(d.amount) / me.max_hp * 2.2, 0.0, 0.8)
				if d.by:
					_blow(d.by, float(d.amount) / me.max_hp)
		"tower_lock":
			if d.target == me:
				_aimed_t = 0.0
		"kill":
			_feed.append({"by": d.by.label if d.by else (d.src.label if d.src and d.src.label else "Soldiers"), "by_team": 1 - d.unit.team, "who": d.unit.label, "team": d.unit.team, "t": 0.0,
				"me": d.by == me or d.unit == me or me in d.helpers})
			if d.unit == me:
				_killer = _feed[-1].by
				var foe: Unit = d.by if d.by else d.src
				_tip = Kits.CHAMPIONS[foe.key].beat if foe and foe.is_champion() else String(Kits.BEAT.get(foe.key if foe else "soldier", Kits.BEAT.soldier))
			if d.by == me:
				plates.killed()
				var n := me.streak
				if d.first:
					announce("First blood", "You struck down the %s" % d.unit.label, Look.GOLD)
				elif n >= 3:
					announce(["Relentless", "Unbound", "Oathbreaker"][mini(n - 3, 2)], "%d without falling" % n, Look.GOLD)
				else:
					announce("%s struck down" % d.unit.label, "", Look.IVORY, 1.8, false)
		"say":
			if d.unit.team == me.team and d.unit != me:
				_feed.append({"by": d.unit.label, "by_team": me.team, "who": {"colossus": "Come to the Colossus", "help": "Help me"}[d.what], "team": -1, "t": 1.0, "me": false})
				battle.pinged = {"at": d.at, "born": battle.world.time, "hue": Look.WILD if d.what == "colossus" else Look.PRICE}
				battle.sounds.ear("ui_hover", -4.0, 0.7)
		"answer":
			if d.unit.team == me.team:
				var words := "Not now, I am hurt"
				if d.yes:
					var p: World.Plea = battle.world.pleas[me.team]
					words = "Falling back" if p.fall_back else ("I see them" if p.target else "On my way")
				_feed.append({"by": d.unit.label, "by_team": d.unit.team, "who": words, "team": -1, "t": 2.5, "me": false})
		"tower_down":
			var ours: bool = d.unit.team == me.team
			announce("%s %s has fallen" % [_side(d.unit.team), d.unit.label.to_lower()], "The Oathstone is open" if battle.world.core_open(d.unit.team) else "", Look.side(1 - d.unit.team))
		"colossus":
			announce("The Bound Colossus wakes", "Break it in the court to the %s and it marches for you" % ("right" if me.team == 0 else "left"), Look.WILD, 4.0)
		"surge":
			if d.unit == me:
				for i in [1, 2, 3]:
					_ready_t[i] = 0.0
		"ember_soon":
			announce("An ember falls", "On the %s flank. Stand in its light to take it" % _flank(), Look.GOLD, 3.0, false)
		"ember_taken":
			if d.team == me.team:
				announce("The ember is ours", "Your blows hit harder and abilities return sooner", Look.GOLD, 2.6, false)
			else:
				announce("The enemy took the ember", "They hit harder for %d seconds" % World.EMBER_TIME, Look.PRICE, 2.6, false)
		"bound":
			announce("The Colossus marches for %s" % ("us" if d.team == me.team else "the enemy"), "Walk with it" if d.team == me.team else "Defend together", Look.side(d.team), 4.0)
		"crack":
			announce("The Oathstones are cracking", "Each lost tower makes a stone crack faster", Look.PRICE, 5.0)
		"last_hour":
			announce("The last hour", "Soldiers now break stone faster and faster", Look.PRICE, 4.0)
		"rally":
			if d.team == me.team:
				announce("Our soldiers rally", "Push while they are short", Look.GOLD, 2.4, false)
		"broken":
			if d.unit == me:
				announce("Interrupted", "", Look.PRICE, 0.9, false)
		"level":
			if d.unit == me and me.level == Kits.ULT_LEVEL:
				announce("%s awakens" % me.kit[4].title, "Press %s" % Keys.label("slot4"), Look.GOLD)
		"victory":
			_calls.clear()
			map.visible = false
			_call.t = 99.0


func _flank() -> String:
	return "right" if (battle.world.ember_spot.x > 0.0) == (battle.me.team == 0) else "left"


# --- Drawing ----------------------------------------------------------------

func _blow(by: Unit, part: float) -> void:
	for b in _blows:
		if b.by == by.id:
			b.at = by.pos
			b.t = 0.0
			b.big = minf(b.big * 0.6 + part, 0.4)
			return
	_blows.append({"by": by.id, "at": by.pos, "t": 0.0, "big": minf(part, 0.4)})


## A soft wedge at the edge of the view, on the side each blow came from, so
## nothing hangs over the fight in the middle.
func _blow_marks(s: Vector2) -> void:
	var ahead := Vector2(-sin(battle._yaw), -cos(battle._yaw))
	var mid := s / 2
	for b in _blows:
		var to: Vector2 = b.at - battle.me.pos
		var way := Vector2(to.dot(Vector2(-ahead.y, ahead.x)), -to.dot(ahead)).normalized()
		if way.y < -0.85:
			continue  # you are looking straight at them
		var k := pow(1.0 - float(b.t) / 1.1, 1.5)
		var rim := mid + way * minf(mid.x / maxf(absf(way.x), 0.001), mid.y / maxf(absf(way.y), 0.001))
		var along := way.orthogonal() * (150.0 + float(b.big) * 700.0)
		var hue := Color(1.0, 0.40, 0.20, 0.75 * k)
		var none := Color(hue, 0.0)
		_face.draw_polygon(PackedVector2Array([rim - along, rim - way * (60.0 + float(b.big) * 200.0), rim + along, rim + way * 60.0]), PackedColorArray([none, none, none, hue]))


func _paint() -> void:
	var w := battle.world
	var s := _face.size
	if w.winner >= 0:
		var won := w.winner == battle.me.team
		var k := clampf((battle._over - 1.0) * 1.2, 0.0, 1.0)
		_band(Rect2(0, s.y * 0.24 - 160, s.x, 260), 0.78 * k)
		Look.text(_face, Look.title, Vector2(s.x / 2, s.y * 0.24), ("OATH WINS" if w.winner == 0 else "RUIN WINS") if battle.watcher else ("VICTORY" if won else "DEFEAT"), 170, Color(Look.GOLD if won else Look.RUIN, k), 1, false)
		Look.text(_face, Look.body, Vector2(s.x / 2, s.y * 0.24 + 64), "%s Oathstone is broken" % _side(1 - w.winner) if battle.watcher else ("The enemy Oathstone is broken" if won else "Our Oathstone is broken"), 34, Color(Look.IVORY, k), 1)
		return
	if Settings.frames:
		Look.text(_face, Look.bold, Vector2(26, 44), "%d frames a second" % roundi(Engine.get_frames_per_second()), 24, Look.IVORY)
	_score(s)
	if not w.practice:
		_teams(s)
	_feed_lines(s)
	if battle.me.alive and (s.x > 1800.0 or not battle.boss_near()) and not Input.is_action_pressed("board"):
		_goal(s)
	_boss(s)
	_bar(s)
	if battle.me.alive:
		_blow_marks(s)
		if _aimed_t < 1.6 and not battle.watcher:
			var warn := "The tower is aiming at you"
			var r := Rect2(Vector2(s.x / 2, 286.0) - Vector2(Look.width(Look.bold, warn, 25) / 2 + 22, 0), Vector2(Look.width(Look.bold, warn, 25) + 44, 44))
			Look.plate(_face, r, Look.INK, Look.RUIN, 10, 2.0)
			Look.text(_face, Look.bold, Vector2(s.x / 2, r.position.y + 31), warn, 25, Look.IVORY, 1, false)
	_offer(s)
	_banner(s)
	if not Settings.taught and not battle.autoplay and battle.world.time >= 5.0 and battle.me.alive and (_lesson < 5 or battle.me.offers.size() > 0):
		var line := _lesson_line()
		var wide := Look.width(Look.bold, line, 30) + 60
		var r := Rect2(maxf(s.x / 2 - wide / 2, 566.0 if battle.me.offers.size() > 0 else 0.0), s.y - 262, wide, 58)
		Look.plate(_face, r, Look.INK, Look.GOLD, 10, 2.0)
		Look.text(_face, Look.bold, Vector2(r.get_center().x, r.position.y + 40), line, 30, Look.IVORY, 1, false)
	if battle.watcher and w.time < 14.0:
		var tip := battle.watcher.line()
		var wide := Look.width(Look.bold, tip, 28) + 60
		Look.plate(_face, Rect2(s.x / 2 - wide / 2, s.y - 262, wide, 58), Look.INK, Look.GOLD, 10, 2.0)
		Look.text(_face, Look.bold, Vector2(s.x / 2, s.y - 222), tip, 28, Look.IVORY, 1, false)
	if not battle.me.alive:
		_band(Rect2(s.x / 2 - 860, s.y * 0.40 - 84, 1720, 300), 0.66)
		Look.text(_face, Look.title, Vector2(s.x / 2, s.y * 0.40), "%s has fallen" % battle.me.label if battle.watcher else "You have fallen", 76, Look.IVORY, 1)
		if Kits.CHAMPIONS.has(_killer.to_lower()):
			Look.face(_face, Rect2(s.x / 2 - 730, s.y * 0.40 - 30, 190, 190), _killer.to_lower(), 1 - battle.me.team, Look.side(1 - battle.me.team), Color.WHITE, 14.0, 3.0)
		Look.text(_face, Look.body, Vector2(s.x / 2, s.y * 0.40 + 46), "Struck down by %s" % _killer if _killer else "", 28, Look.IVORY, 1)
		Look.text(_face, Look.title, Vector2(s.x / 2, s.y * 0.40 + 130), str(ceili(battle.me.respawn)), 84, Look.GOLD, 1)
		Look.text(_face, Look.bold, Vector2(s.x / 2, s.y * 0.40 + 186), "" if battle.watcher else _tip, 30, Look.IVORY, 1)
	if battle.me.recall_t > 0.0:
		var r := Rect2(s.x / 2 - 150, s.y * 0.66, 300, 12)
		_face.draw_rect(r.grow(3), Look.PANEL)
		_face.draw_rect(Rect2(r.position, Vector2(300 * (1.0 - battle.me.recall_t / 5.0), 12)), Look.OATH)
		Look.text(_face, Look.bold, Vector2(s.x / 2, s.y * 0.66 - 14), "Returning home", 26, Look.IVORY, 1)
	elif w.ember == 2 and battle.me.alive and battle.me.pos.distance_to(w.ember_spot) < World.EMBER_REACH + 0.5:
		_taking(s)
	if Input.is_action_pressed("board"):
		board(_face, Vector2(s.x / 2 + (170.0 if battle.me.offers.size() > 0 else 0.0), s.y * 0.44), battle.world, battle.me)


## How far the ember is taken, while the player stands in it.
func _taking(s: Vector2) -> void:
	var w := battle.world
	var foe := false
	for c in w.champions:
		foe = foe or (c.alive and c.team != battle.me.team and c.pos.distance_to(w.ember_spot) < World.EMBER_REACH + c.radius)
	var r := Rect2(s.x / 2 - 150, s.y * 0.735, 300, 14)
	_face.draw_rect(r.grow(3), Look.PANEL)
	if w.ember_team >= 0:
		_face.draw_rect(Rect2(r.position, Vector2(300 * clampf(w.ember_hold, 0.0, 1.0), 14)), Look.side(w.ember_team))
	Look.text(_face, Look.bold, Vector2(s.x / 2, s.y * 0.735 - 14), "Drive them off the ember" if foe else "Taking the ember", 28, Look.PRICE if foe else Look.IVORY, 1)


func _score(s: Vector2) -> void:
	var w := battle.world
	var x := s.x / 2
	var a := 0 if battle.watcher else battle.me.team
	Look.plate(_face, Rect2(x - 230, 16, 460, 66))
	Look.text(_face, Look.title, Vector2(x - 128, 66), str(w.score[a]), 52, Look.side(a), 1, false)
	Look.text(_face, Look.title, Vector2(x + 128, 66), str(w.score[1 - a]), 52, Look.side(1 - a), 1, false)
	Look.text(_face, Look.bold, Vector2(x, 60), "%d:%02d" % [int(w.time) / 60, int(w.time) % 60], 32, Look.IVORY, 1, false)
	for t in 2:
		var dir := -1.0 if t == a else 1.0
		for i in 2:
			var p := Vector2(x + dir * (184 + i * 24), 49)
			var up: bool = w.towers[t][i].alive
			_face.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(8, 0), p + Vector2(0, 12), p + Vector2(-8, 0)]), Look.side(t) if up else Color(1, 1, 1, 0.14))


## Everyone's face beside the score: who stands, how hurt, who is coming back.
func _teams(s: Vector2) -> void:
	var a := 0 if battle.watcher else battle.me.team
	var seen := [0, 0]
	for u in battle.world.champions:
		var ours := u.team == a
		var i: int = seen[u.team]
		seen[u.team] += 1
		var x := s.x / 2 + (-1.0 if ours else 1.0) * (278.0 + i * 76.0) - 32.0
		var r := Rect2(x, 16, 64, 64)
		Look.face(_face, r, u.key, u.team, Look.GOLD if u == battle.me else Color(Look.side(u.team), 0.9), Color.WHITE if u.alive else Color(0.30, 0.31, 0.34), 7.0, 3.0 if u == battle.me else 2.0)
		if u.alive:
			if ours or battle.watcher:
				var bar := Rect2(x, 84, 64, 8)
				_face.draw_rect(bar.grow(1.5), Look.INK)
				_face.draw_rect(Rect2(bar.position, Vector2(64 * clampf(u.hp / u.max_hp, 0.0, 1.0), 8)), Look.side(u.team) if u.hp > u.max_hp * 0.3 else Look.PRICE)
		else:
			Look.text(_face, Look.title, Vector2(x + 32, 63), str(ceili(u.respawn)), 40, Look.IVORY, 1)


func _feed_lines(s: Vector2) -> void:
	var y := 122.0
	for f in _feed:
		var k := clampf((6.5 - float(f.t)) * 2.0, 0.0, 1.0) * clampf(float(f.t) * 6.0, 0.0, 1.0)
		var wa := Look.width(Look.bold, f.by, 24)
		var wb := Look.width(Look.bold, f.who, 24)
		var by_key := String(f.by).to_lower()
		var who_key := String(f.who).to_lower()
		var fa := 44.0 if Kits.CHAMPIONS.has(by_key) else 0.0
		var fb := 44.0 if Kits.CHAMPIONS.has(who_key) else 0.0
		var gap := 56.0 if f.team >= 0 else 14.0
		var total := wa + wb + 36 + gap + fa + fb
		var r := Rect2(s.x - 26 - total, y - 14, total, 42)
		Look.plate(_face, r, Color(0.055, 0.07, 0.08, 0.8 * k), Color(Look.GOLD, (0.95 if f.me else 0.0) * k), 8)
		if fa > 0.0:
			Look.face(_face, Rect2(r.position + Vector2(12, 3), Vector2(36, 36)), by_key, f.by_team, Color(Look.GOLD, 0.0), Color(1, 1, 1, k), 5.0, 1.0)
		if fb > 0.0:
			Look.face(_face, Rect2(r.end - Vector2(48, 39), Vector2(36, 36)), who_key, f.team, Color(Look.GOLD, 0.0), Color(0.55, 0.55, 0.58, k), 5.0, 1.0)
		Look.text(_face, Look.bold, r.position + Vector2(18 + fa, 30), f.by, 24, Color(Look.side(f.by_team), k), 0, false)
		var m := r.position + Vector2(18 + fa + wa + 28, 21)
		for e: Vector2 in ([Vector2(1, 1), Vector2(1, -1)] if f.team >= 0 else []):
			_face.draw_line(m - e * 9, m + e * 9, Color(Look.IVORY, 0.85 * k), 3.0, true)
		Look.text(_face, Look.bold, r.position + Vector2(18 + fa + wa + gap, 30), f.who, 24, Color(Look.side(f.team) if f.team >= 0 else Look.IVORY, k), 0, false)
		y += 50


func _side(team: int) -> String:
	if battle.watcher:
		return "Oath" if team == 0 else "Ruin"
	return "Our" if team == battle.me.team else "Enemy"


## Forgets what the last champion on screen was feeling.
func followed() -> void:
	_hurt = 0.0
	for i in _ready_t.size():
		_ready_t[i] = 9.0


## A wide bar at the top while you stand near the Colossus.
func _boss(s: Vector2) -> void:
	if not battle.boss_near():
		return
	var u := battle.boss()
	var part := clampf(u.hp / u.max_hp, 0.0, 1.0)
	_boss_slow = part if part > _boss_slow else lerpf(_boss_slow, part, 0.06)
	var r := Rect2(s.x * 0.5 - 310, 112, 620, 34)
	var c := Look.side(u.team)
	Look.plate(_face, r.grow(5), Look.PANEL, Color(c, 0.7), 8)
	_face.draw_rect(Rect2(r.position, Vector2(620 * _boss_slow, 34)), Color(1, 1, 1, 0.55))
	_face.draw_rect(Rect2(r.position, Vector2(620 * part, 34)), c)
	_face.draw_rect(Rect2(r.position, Vector2(620 * part, 10)), Color(1, 1, 1, 0.2))
	for i in [1, 2, 3]:
		_face.draw_line(r.position + Vector2(155 * i, 0), r.position + Vector2(155 * i, 34), Color(0, 0, 0, 0.5), 2.0)
	Look.text(_face, Look.bold, Vector2(s.x * 0.5, r.position.y + 26), u.label, 26, Look.IVORY, 1)


## One line that always says what to do next.
func _goal(_s: Vector2) -> void:
	var w := battle.world
	var foe := 1 - battle.me.team
	var line := "Break the enemy Oathstone"
	goal_at = w.cores[foe].pos
	if w.towers[foe][0].alive:
		line = "Walk with your soldiers and break the outer tower"
		goal_at = w.towers[foe][0].pos
	elif w.towers[foe][1].alive:
		line = "Break the inner tower to open the Oathstone"
		goal_at = w.towers[foe][1].pos
	if w.time > World.CRACK_AT:
		line = "The stones are cracking.  Ours %d%%  Theirs %d%%" % [ceili(w.cores[1 - foe].hp / w.cores[1 - foe].max_hp * 100.0), ceili(w.cores[foe].hp / w.cores[foe].max_hp * 100.0)]
	elif w.marching:
		line = "The Colossus marches for %s" % ("us. Walk with it" if w.marching.team == battle.me.team else "them. Stop it")
		goal_at = w.marching.pos
	elif w.rallied(battle.me.team):
		line = "They are short a champion. Push with your soldiers now"
	elif w.colossus:
		line = "Break the Colossus and it marches for you" if battle.boss_near() else "The Bound Colossus is awake in the court"
		goal_at = w.colossus.pos
	elif w.ember == 2:
		line = "An ember burns on the %s flank. Hold the ground to take it" % _flank()
		goal_at = w.ember_spot
	if battle.me.hp < battle.me.max_hp * 0.3 and battle.me.alive:
		line = "You are badly hurt. Fall back, or press %s to return home" % Keys.label("recall")
		goal_at = battle.me.home
	if w.practice:
		line = "Practice yard. Cooldowns run four times as fast"
		goal_at = Vector2.INF
	if battle.watcher:
		line = "%s, %s" % [battle.me.label, "Oath" if battle.me.team == 0 else "Ruin"]
		goal_at = Vector2.INF
	var width := Look.width(Look.body, line, 25) + 66
	Look.plate(_face, Rect2(26, 108, width, 48), Color(0.055, 0.07, 0.08, 0.72), Color(Look.GOLD, 0.35), 8)
	var p := Vector2(50, 132)
	_face.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -9), p + Vector2(7, 0), p + Vector2(0, 9), p + Vector2(-7, 0)]), Look.GOLD)
	Look.text(_face, Look.body, Vector2(70, 141), line, 25, Look.IVORY, 0, false)


func _bar(s: Vector2) -> void:
	var me := battle.me
	var mid := s.x / 2
	var base := s.y - 30
	# Health
	var r := Rect2(mid - 250, base - 30, 500, 30)
	Look.plate(_face, r.grow(5), Look.PANEL, Color(Look.GOLD, 0.6), 8)
	var part := clampf(me.hp / me.max_hp, 0.0, 1.0)
	_face.draw_rect(Rect2(r.position, Vector2(500 * clampf(_hp_slow, 0, 1), 30)), Color(1.0, 0.85, 0.6, 0.6))
	var c := Color(0.36, 0.74, 0.42) if part > 0.32 else Color(0.90, 0.32, 0.22)
	_face.draw_rect(Rect2(r.position, Vector2(500 * part, 30)), c)
	_face.draw_rect(Rect2(r.position, Vector2(500 * part, 11)), Color(1, 1, 1, 0.16))
	if me.shield > 0.0:
		var sh := clampf(me.shield / me.max_hp, 0.0, 1.0)
		_face.draw_rect(Rect2(r.position + Vector2(500 * minf(part, 1.0 - sh), 0), Vector2(500 * sh, 30)), Color(1, 1, 1, 0.8))
	Look.text(_face, Look.bold, Vector2(mid, base - 6), "%d / %d" % [ceili(me.hp), ceili(me.max_hp)], 25, Color.WHITE, 1)
	# Level
	var lv := Vector2(mid - 312, base - 60)
	_face.draw_circle(lv, 42, Look.INK)
	_face.draw_arc(lv, 38, 0, TAU, 48, Color(1, 1, 1, 0.14), 6.0, true)
	var xp := 1.0 if me.level >= Kits.MAX_LEVEL else me.xp / Kits.xp_to_next(me.level)
	_face.draw_arc(lv, 38, -PI / 2, -PI / 2 + TAU * xp, 48, Look.GOLD, 6.0, true)
	Look.text(_face, Look.title, lv + Vector2(0, 17), str(me.level), 50, Look.IVORY, 1, false)
	if me.ember_t > 0.0:
		var e := lv - Vector2(0, 92)
		_face.draw_circle(e, 34, Look.INK)
		_face.draw_arc(e, 30, -PI / 2, -PI / 2 + TAU * me.ember_t / World.EMBER_TIME, 40, EmberView.HUE, 5.0, true)
		_face.draw_texture_rect(Look.icon("embers"), Rect2(e - Vector2(20, 20), Vector2(40, 40)), false, EmberView.HUE)
	# Abilities
	for i in 5:
		_tile(i, Rect2(mid - 250 + i * 102, base - 134, 92, 92))
	for i in me.vows.size():
		var v := Rect2(mid + 274, base - 134 + i * 47, 42, 42)
		Look.plate(_face, v, Look.PANEL, Color(Look.GOLD, 0.6), 7)
		_face.draw_texture_rect(Look.icon(me.vows[i]), v.grow(-7), false, Look.GOLD)


func _tile(i: int, r: Rect2) -> void:
	var me := battle.me
	var a := me.kit[i]
	var open := me.unlocked(i)
	var cd := me.cooldowns[i]
	var full := me.cooldown_of(i)
	var hue: Color = Battle.HUE[me.key]
	var ready := open and (cd <= 0.0 or i == 0) and me.alive
	if battle.aiming == i or (me.acting == a and not me.act_released):
		r = r.grow(3)
	var shake := sin(_refused[i] * 60.0) * 5.0 * maxf(0.0, 1.0 - _refused[i] * 4.0)
	r.position.x += shake
	Look.plate(_face, r, Color(hue.r * 0.20, hue.g * 0.20, hue.b * 0.20, 0.94) if ready else Color(0.05, 0.06, 0.07, 0.92), Color(hue, 0.95) if ready else Color(1, 1, 1, 0.2), 10, 2.5 if ready else 1.5)
	_face.draw_texture_rect(Look.icon(a.id), r.grow(-15), false, Look.IVORY if ready else Color(1, 1, 1, 0.3))
	if a != Kits.abilities(me.key)[i]:  # rewritten by a vow
		var p := r.position + Vector2(r.size.x - 13, 14)
		_face.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(7, 0), p + Vector2(0, 8), p + Vector2(-7, 0)]), Look.GOLD)
	if open and cd > 0.0 and i > 0:
		Look.sweep(_face, r.grow(-3), cd / full, Color(0, 0, 0, 0.62))
		Look.text(_face, Look.bold, r.get_center() + Vector2(0, 14), str(ceili(cd)) if cd > 1.0 else "%.1f" % maxf(cd, 0.1), 40, Look.IVORY, 1)
	if not open:
		Look.text(_face, Look.bold, r.get_center() + Vector2(0, 9), "Level %d" % Kits.ULT_LEVEL, 21, Look.IVORY, 1)
	if _ready_t[i] < 0.4:
		Look.plate(_face, r.grow(_ready_t[i] * 26), Color(hue, 0.5 * (1.0 - _ready_t[i] * 2.5)), Color(hue, 1.0 - _ready_t[i] * 2.5), 12, 3.0)
	var key: String = Keys.label("slot%d" % i)
	var kw := maxf(28.0, Look.width(Look.bold, key, 20) + 14)
	Look.plate(_face, Rect2(r.position + Vector2(r.size.x * 0.5 - kw * 0.5, -15), Vector2(kw, 26)), Look.INK, Color(Look.GOLD, 0.6), 5)
	Look.text(_face, Look.bold, r.position + Vector2(r.size.x * 0.5, 5), key, 20, Look.IVORY, 1, false)


func _offer(s: Vector2) -> void:
	var me := battle.me
	if me.offers.is_empty() or battle.autoplay:
		return
	var x := 26.0
	var y := s.y * 0.5 - 250
	Look.plate(_face, Rect2(x, y, 520, 58), Look.INK, Look.GOLD, 12)
	Look.text(_face, Look.title, Vector2(x + 24, y + 43), "Swear a great vow" if Kits.VOWS[me.offers[0]].has("great") else ("Swear one of two, and lose the other" if Kits.VOWS[me.offers[0]].has("champion") else "Swear a vow"), 42 if not Kits.VOWS[me.offers[0]].has("champion") or Kits.VOWS[me.offers[0]].has("great") else 29, Look.GOLD, 0, false)
	y += 66
	for i in me.offers.size():
		var v: Dictionary = Kits.VOWS[me.offers[i]]
		var gain := _lines(v.gain)
		var price := _lines(v.price)
		var r := Rect2(x, y, 520, 66 + (gain + price) * 27)
		y += r.size.y + 8
		# The champion's own vows wear the champion's colour.
		var own: bool = v.has("champion")
		var hue: Color = Battle.HUE[me.key] if own else Look.GOLD
		Look.plate(_face, r, Color(hue.r * 0.17, hue.g * 0.17, hue.b * 0.17, 0.96) if own else Color(0.055, 0.07, 0.08, 0.94), Color(hue, 1.0 if own else 0.7), 12, 3.0 if own else 1.5)
		_face.draw_texture_rect(Look.icon(me.offers[i]), Rect2(r.position.x + 20, r.get_center().y - 29, 58, 58), false, hue)
		Look.text(_face, Look.title, r.position + Vector2(98, 38), v.title, 30 if own else 32, Look.IVORY, 0, false)
		_face.draw_multiline_string(Look.body, r.position + Vector2(98, 70), v.gain, HORIZONTAL_ALIGNMENT_LEFT, VOW_WIDE, 22, -1, Look.IVORY)
		_face.draw_multiline_string(Look.body, r.position + Vector2(98, 70 + gain * 27), v.price, HORIZONTAL_ALIGNMENT_LEFT, VOW_WIDE, 22, -1, Look.PRICE)
		var k := Rect2(r.end.x - 58, r.get_center().y - 22, 42, 44)
		Look.plate(_face, k, Look.INK, Look.GOLD, 7)
		if Keys.pad:  # which way to press the direction pad
			var arrow := PackedVector2Array()
			for p: Vector2 in [Vector2(-11, 8), Vector2(11, 8), Vector2(0, -11)]:
				arrow.append(k.get_center() + p.rotated((i - 1) * PI / 2))
			_face.draw_colored_polygon(arrow, Look.IVORY)
		else:
			Look.text(_face, Look.bold, k.get_center() + Vector2(0, 11), str(i + 1), 30, Look.IVORY, 1, false)


func _lines(text: String) -> int:
	return roundi(Look.body.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, VOW_WIDE, 22).y / Look.body.get_height(22))


## A soft dark band that fades out to both sides, behind big words.
func _band(r: Rect2, a: float) -> void:
	var dark := Color(0.02, 0.03, 0.035, a)
	var none := Color(dark, 0.0)
	var m := r.size.x * 0.5
	for x: float in [0.0, m]:
		var near := none if x == 0.0 else dark
		var far := dark if x == 0.0 else none
		_face.draw_polygon(PackedVector2Array([r.position + Vector2(x, 0), r.position + Vector2(x + m, 0), r.position + Vector2(x + m, r.size.y), r.position + Vector2(x, r.size.y)]), PackedColorArray([near, far, far, near]))


## Where words from the game itself are up right now, in screen pixels: names in
## the world make room for them.
func spoken_for() -> Rect2:
	var k := Settings.hud
	if _aimed_t < 1.6:
		return Rect2((_face.size.x - 400.0) * 0.5 * k, 280.0 * k, 400.0 * k, 56.0 * k)
	if _call.t > _call["for"] or battle.boss_near():
		return Rect2()
	return Rect2((_face.size.x - 640.0) * 0.5 * k, 150.0 * k, 640.0 * k, 120.0 * k)


func _banner(s: Vector2) -> void:
	if _call.t > _call["for"] or not battle.me.alive or Input.is_action_pressed("board"):
		return
	var k := clampf(float(_call.t) * 5.0, 0.0, 1.0) * clampf((float(_call["for"]) - float(_call.t)) * 3.0, 0.0, 1.0)
	var top := 186.0 if battle.boss_near() else 196.0
	# Small beside the Colossus, whose head is right where the big words go.
	if not _call.loud or battle.boss_near():
		var line: String = _call.title + (".  " + _call.sub if _call.sub else "")
		var wide := Look.width(Look.bold, line, 28) + 60
		# Too long for the gap between the goal and the kills: it takes two lines.
		if wide > 800.0:
			wide = maxf(Look.width(Look.bold, _call.title, 28), Look.width(Look.body, _call.sub, 25)) + 60
			Look.plate(_face, Rect2(s.x / 2 - wide / 2, top - 30, wide, 84), Color(0.055, 0.07, 0.08, 0.8 * k), Color(_call.c, 0.5 * k), 8)
			Look.text(_face, Look.bold, Vector2(s.x / 2, top + 5), _call.title, 28, Color(_call.c, k), 1, false)
			Look.text(_face, Look.body, Vector2(s.x / 2, top + 39), _call.sub, 25, Color(Look.IVORY, k), 1, false)
			return
		Look.plate(_face, Rect2(s.x / 2 - wide / 2, top - 30, wide, 50), Color(0.055, 0.07, 0.08, 0.8 * k), Color(_call.c, 0.5 * k), 8)
		Look.text(_face, Look.bold, Vector2(s.x / 2, top + 5), line, 28, Color(_call.c, k), 1, false)
		return
	# High on the screen, clear of the fight in the middle.
	var y := top + 18.0
	_band(Rect2(s.x / 2 - 560, y - 56, 1120, 116 if _call.sub else 80), 0.66 * k)
	Look.text(_face, Look.title, Vector2(s.x / 2, y), _call.title, 52, Color(_call.c, k), 1)
	if _call.sub:
		Look.text(_face, Look.body, Vector2(s.x / 2, y + 40), _call.sub, 28, Color(Look.IVORY, k), 1)


## The scoreboard: the Tab screen and the results screen share it.
static func board(ci: CanvasItem, mid: Vector2, w: World, me: Unit) -> void:
	var r := Rect2(mid - Vector2(560, 280), Vector2(1120, 560))
	Look.plate(ci, r, Color(0.04, 0.05, 0.06, 0.95), Look.GOLD, 16)
	var heads := ["Level", "Kills", "Deaths", "Assists", "Damage", "Healing"]
	for side in 2:
		var team := me.team if side == 0 else 1 - me.team
		var y := r.position.y + 58 + side * 262
		Look.text(ci, Look.title, Vector2(r.position.x + 36, y), "Oath" if team == 0 else "Ruin", 42, Look.side(team), 0, false)
		for i in 6:
			Look.text(ci, Look.body, Vector2(r.position.x + 510 + i * 108, y - 4), heads[i], 22, Look.DIM, 1, false)
		var row := 0
		for u in w.champions:
			if u.team != team:
				continue
			var ry := y + 18 + row * 62
			ci.draw_rect(Rect2(r.position.x + 24, ry, 1072, 56), Color(Look.GOLD, 0.16) if u == me else Color(1, 1, 1, 0.045))
			Look.text(ci, Look.bold, Vector2(r.position.x + 98, ry + 38), u.label, 28, (Look.GOLD if u == me else Look.IVORY) if u.alive else Look.DIM, 0, false)
			Look.face(ci, Rect2(r.position.x + 32, ry + 3, 50, 50), u.key, u.team, Color(Look.side(u.team), 0.8), Color.WHITE if u.alive else Color(0.4, 0.41, 0.44), 6.0)
			for v in u.vows.size():
				ci.draw_texture_rect(Look.icon(u.vows[v]), Rect2(r.position.x + 346 + v * 40, ry + 12, 32, 32), false, Look.GOLD)
			var cells := [str(u.level), str(u.kills), str(u.deaths), str(u.assists), "%.1fk" % (u.dealt / 1000.0), "%.1fk" % (u.healed / 1000.0) if u.healed > 0.0 else "0"]
			for i in 6:
				Look.text(ci, Look.bold, Vector2(r.position.x + 510 + i * 108, ry + 38), cells[i], 28, Look.IVORY, 1, false)
			row += 1
