class_name Report
## The full story of a match: the board, who was ahead and when it turned, and what
## the player's own abilities did.

static func draw(ci: CanvasItem, mid: Vector2, w: World, me: Unit, watched := false) -> void:
	var left := mid.x - 880.0
	Hud.board(ci, Vector2(left + 560, mid.y - 90), w, me)
	_course(ci, Rect2(left, mid.y + 206, 1120, 190), w, me, watched)
	_own(ci, Rect2(left + 1144, mid.y - 370, 616, 766), w, me)


## Who was ahead, minute by minute. Ours rises above the line, theirs hangs below it.
static func _course(ci: CanvasItem, r: Rect2, w: World, me: Unit, watched: bool) -> void:
	Look.plate(ci, r, Color(0.04, 0.05, 0.06, 0.95), Look.GOLD, 16)
	var flip := 1.0 if me.team == 0 else -1.0
	var box := Rect2(r.position + Vector2(170, 34), r.size - Vector2(206, 74))
	var zero := box.get_center().y
	var ours := "We led" if not watched else "Oath led" if me.team == 0 else "Ruin led"
	var theirs := "They led" if not watched else "Ruin led" if me.team == 0 else "Oath led"
	Look.text(ci, Look.bold, Vector2(r.position.x + 28, box.position.y + 18), ours, 24, Look.side(me.team), 0, false)
	Look.text(ci, Look.bold, Vector2(r.position.x + 28, box.end.y - 2), theirs, 24, Look.side(1 - me.team), 0, false)
	var span := maxf(w.time, 60.0)
	var top := 300.0
	for v in w.leads:
		top = maxf(top, absf(v))
	var minutes := int(span / 60.0)
	for m in range(0, minutes + 1, 1 if minutes < 9 else 2):
		var x := box.position.x + box.size.x * m * 60.0 / span
		ci.draw_line(Vector2(x, box.position.y), Vector2(x, box.end.y), Color(1, 1, 1, 0.07), 2.0)
		Look.text(ci, Look.body, Vector2(x, r.end.y - 12), "%d:00" % m, 20, Look.DIM, 1, false)
	var at := func(i: int) -> Vector2:
		return Vector2(box.position.x + box.size.x * minf(i * World.LEAD_EVERY / span, 1.0), zero - w.leads[i] * flip / top * box.size.y * 0.5)
	var line := PackedVector2Array()
	for i in w.leads.size():
		line.append(at.call(i))
		if i == 0:
			continue
		var a: Vector2 = line[i - 1]
		var b: Vector2 = line[i]
		# A step that crosses the line is painted in two halves.
		var cuts := [a, b]
		if (a.y - zero) * (b.y - zero) < 0.0:
			cuts = [a, a.lerp(b, (zero - a.y) / (b.y - a.y)), b]
		for c in cuts.size() - 1:
			var p: Vector2 = cuts[c]
			var q: Vector2 = cuts[c + 1]
			if q.x - p.x < 0.05 or absf(p.y - zero) + absf(q.y - zero) < 0.5:
				continue
			var hue := Look.side(me.team if p.y + q.y < zero * 2.0 else 1 - me.team)
			var pts := PackedVector2Array([p, q])
			if absf(q.y - zero) > 0.05:
				pts.append(Vector2(q.x, zero))
			if absf(p.y - zero) > 0.05:
				pts.append(Vector2(p.x, zero))
			if pts.size() > 2:
				ci.draw_colored_polygon(pts, Color(hue, 0.42))
	ci.draw_line(Vector2(box.position.x, zero), Vector2(box.end.x, zero), Color(1, 1, 1, 0.3), 2.0)
	if line.size() > 1:
		ci.draw_polyline(line, Look.IVORY, 3.0, true)
	# The big moments stand on the side that made them.
	for s in w.story:
		if s.what == "ember":
			continue
		var x := box.position.x + box.size.x * float(s.t) / span
		var mine: bool = s.team == me.team
		var p := Vector2(x, box.position.y - 4 if mine else box.end.y + 4)
		var hue := Look.side(s.team)
		ci.draw_line(p, Vector2(x, zero), Color(hue, 0.5), 2.0)
		ci.draw_circle(p, 15, Look.INK)
		if s.what == "tower":
			ci.draw_rect(Rect2(p - Vector2(7, 8), Vector2(14, 16)), hue)
		else:
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -11), p + Vector2(10, 0), p + Vector2(0, 11), p + Vector2(-10, 0)]), Look.WILD)
			ci.draw_arc(p, 13, 0, TAU, 24, hue, 2.5, true)


## What the player's champion did, ability by ability.
static func _own(ci: CanvasItem, r: Rect2, w: World, me: Unit) -> void:
	Look.plate(ci, r, Color(0.04, 0.05, 0.06, 0.95), Look.GOLD, 16)
	var x := r.position.x + 32
	var y := r.position.y
	Look.face(ci, Rect2(x, y + 28, 92, 92), me.key, me.team, Look.GOLD, Color.WHITE, 9.0, 3.0)
	Look.text(ci, Look.title, Vector2(x + 114, y + 72), me.label, 46, Look.IVORY, 0, false)
	Look.text(ci, Look.bold, Vector2(x + 114, y + 110), "%d kills, %d deaths, %d assists" % [me.kills, me.deaths, me.assists], 25, Look.GOLD, 0, false)
	y += 166
	Look.text(ci, Look.bold, Vector2(x, y), "Damage to champions", 25, Look.IVORY, 0, false)
	Look.text(ci, Look.bold, Vector2(r.end.x - 32, y), _k(me.dealt_champions), 25, Look.IVORY, 2, false)
	y += 20
	var most := 1.0
	for id: String in me.dealt_by:
		most = maxf(most, me.dealt_by[id])
	var hue: Color = Battle.HUE[me.key]
	for a in me.kit:
		var got: float = me.dealt_by.get(a.id, 0.0)
		ci.draw_texture_rect(Look.icon(a.id), Rect2(x, y + 4, 36, 36), false, Look.IVORY if got > 0.0 else Look.DIM)
		Look.text(ci, Look.body, Vector2(x + 52, y + 22), a.title, 22, Look.IVORY if got > 0.0 else Look.DIM, 0, false)
		var bar := Rect2(x + 52, y + 30, 400, 9)
		ci.draw_rect(bar, Color(1, 1, 1, 0.08))
		ci.draw_rect(Rect2(bar.position, Vector2(400 * got / most, 9)), hue)
		Look.text(ci, Look.bold, Vector2(r.end.x - 32, y + 36), _k(got), 25, Look.IVORY if got > 0.0 else Look.DIM, 2, false)
		y += 54
	y += 22
	ci.draw_line(Vector2(x, y - 6), Vector2(r.end.x - 32, y - 6), Color(Look.GOLD, 0.3), 2.0)
	# How much of the team's work was theirs.
	var team_kills := maxi(w.score[me.team], 1)
	var lines := [
		["Part in our kills", "%d%%" % roundi(100.0 * mini(me.kills + me.assists, team_kills) / team_kills)],
		["Best run without falling", str(me.best_streak)],
		["Damage taken", _k(me.endured)],
		["Healing given", _k(me.healed)],
		["Embers taken", str(me.embers)],
	]
	for l: Array in lines:
		y += 40
		Look.text(ci, Look.body, Vector2(x, y - 6), l[0], 25, Look.IVORY, 0, false)
		Look.text(ci, Look.bold, Vector2(r.end.x - 32, y - 6), l[1], 25, Look.GOLD, 2, false)
	if me.vows:
		y += 24
		for i in me.vows.size():
			ci.draw_texture_rect(Look.icon(me.vows[i]), Rect2(x + i * 188, y, 30, 30), false, Look.GOLD)
			Look.text(ci, Look.body, Vector2(x + 36 + i * 188, y + 23), String(Kits.VOWS[me.vows[i]].title).trim_prefix("Vow of ").trim_prefix("the ").capitalize(), 20, Look.IVORY, 0, false)


static func _k(v: float) -> String:
	return "%.1fk" % (v / 1000.0) if v >= 1000.0 else str(roundi(v))
