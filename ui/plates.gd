class_name Plates
extends Control
## Everything pinned to the world: health bars, damage numbers, the crosshair.

var battle: Battle
var _numbers: Array[Dictionary] = []
var _hit_t := 0.0
var _kill_t := 0.0
var _raise := {}  ## How far each champion's plate has moved up to clear another.
var _step := 0.0
var _fan := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_step = delta
	_hit_t -= delta
	_kill_t -= delta
	for i in range(_numbers.size() - 1, -1, -1):
		_numbers[i].t += delta
		if _numbers[i].t > 0.95:
			_numbers.remove_at(i)
	queue_redraw()


func hit(d: Dictionary) -> void:
	var u: Unit = d.unit
	var by: Unit = d.by
	if by != battle.me and u != battle.me:
		return
	if by == battle.me:
		_hit_t = 0.14
	# Rapid ticks on one target add up instead of stacking into a smear.
	for n in _numbers:
		if n.id == u.id and n.mine == (by == battle.me) and n.t < (0.12 if u.is_champion() else 0.5):
			n.amount += d.amount
			return
	var v: UnitView = battle.views.get(u.id)
	if v:
		_numbers.append({"id": u.id, "at": v.chest() + Vector3(0, 0.1, 0), "amount": d.amount, "t": 0.0, "mine": by == battle.me,
			"big": u.is_champion() and (d.big or (d.ability and not d.ability.basic)), "small": not u.is_champion(), "x": _side(by == battle.me)})


## Numbers rise beside a body, never over it, and stop short of its name: yours to the right, theirs to the
## left. Close ones fan out so they do not cover each other.
func _side(right: bool) -> float:
	_fan = (_fan + 1) % 3
	return (58.0 + _fan * 26.0) * (1.0 if right else -1.0)


## Green, with a plus: health given by the player or to the player.
func heal(d: Dictionary) -> void:
	if d.by != battle.me and d.unit != battle.me:
		return
	var v: UnitView = battle.views.get(d.unit.id)
	if v:
		_numbers.append({"id": -d.unit.id, "at": v.chest() + Vector3(0, 0.9, 0), "amount": d.amount, "t": 0.0, "mine": true,
			"big": d.amount > 100.0, "x": _side(false), "heal": true})


func killed() -> void:
	_kill_t = 0.45


func _draw() -> void:
	if battle.world.winner >= 0 or not (battle.me.alive or battle.watcher):
		return
	var cam := battle.camera
	var eye := battle.views[battle.me.id] as UnitView
	var champions: Array[Dictionary] = []
	for id: int in battle.views:
		var v: UnitView = battle.views[id]
		var u := v.u
		if not u.alive:
			continue
		var top := v.position + Vector3(0, v.height + 0.35, 0)
		var far := cam.position.distance_to(top)
		if far > (62.0 if u.is_structure() else 38.0) or cam.is_position_behind(top):
			continue
		if u != battle.me and not Field.clear_line(eye.u.pos, u.pos, 0.05):
			continue
		var spot := cam.unproject_position(top)
		if u.kind == Unit.Kind.COLOSSUS and battle.boss_near():
			continue
		var k := clampf(1.25 - far / 55.0, 0.65, 1.1) * Settings.hud
		var soldier := u.kind == Unit.Kind.MINION
		if soldier and (far > 22.0 or u.hp >= u.max_hp):
			continue  # an unhurt soldier needs no bar
		if u.is_champion() and u != battle.me:
			champions.append({"u": u, "at": spot, "k": k, "far": far})
		else:
			_bar(u, spot, k)
	_champions(champions)
	for n in _numbers:
		if cam.is_position_behind(n.at):
			continue
		var k: float = n.t
		var p := cam.unproject_position(n.at) + Vector2(n.x * Settings.hud, -48.0 * (1.0 - pow(1.0 - k, 3.0)))
		var size := int((44 if n.big else (22 if n.get("small", false) else 31)) * Settings.hud * (1.0 + maxf(0.0, 0.12 - k) * 4.0))
		var c := Color(1.0, 0.93, 0.72) if n.mine else Color(1.0, 0.38, 0.26)
		if n.big and n.mine:
			c = Color(1.0, 0.78, 0.32)
		if n.has("heal"):
			c = Color(0.5, 1.0, 0.55)
		Look.text(self, Look.bold, p, ("+" if n.has("heal") else "") + str(roundi(n.amount)), size, Color(c, clampf((0.95 - k) * 4.0, 0.0, 1.0)), 1)
	if battle.me.alive:
		_way()
		_crosshair()


## Draws the champions' plates over the soldiers'. The nearest keeps its place
## and any it would cover slides up to sit above it.
func _champions(list: Array[Dictionary]) -> void:
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	var taken: Array[Rect2] = []
	var kept := {}
	var words := battle.hud.spoken_for() if battle.hud else Rect2()
	for e in list:
		var k: float = e.k
		var box := Rect2(e.at + Vector2(-100, -46) * k, Vector2(176, 52) * k)
		var free := box
		for i in taken.size():
			for t in taken:
				if free.intersects(t):
					free.position.y = t.position.y - free.size.y - 1.0
		taken.append(free)
		var id: int = e.u.id
		kept[id] = lerpf(_raise.get(id, 0.0), free.position.y - box.position.y, 1.0 - exp(-12.0 * _step))
		var at: Vector2 = e.at + Vector2(0, kept[id])
		# A name is given up before the words in front of it are, the bar never.
		var name_at := Rect2(at + Vector2(-90, -44) * k, Vector2(180, 30) * k)
		_bar(e.u, at, k, not name_at.intersects(words) and _near_enough(e.far, taken.size()))
	_raise = kept


## In a crowd only the two nearest champions are named. The rest are bars.
func _near_enough(far: float, place: int) -> bool:
	return place <= 2 or far < 9.0


func _bar(u: Unit, at: Vector2, k: float, named := true) -> void:
	var champion := u.is_champion()
	var w := (128.0 if champion else (150.0 if u.is_structure() or u.kind == Unit.Kind.COLOSSUS else 58.0)) * k
	var h := (13.0 if champion or u.is_structure() or u.kind == Unit.Kind.COLOSSUS else 6.0) * k
	var c := Look.side(u.team)
	if u == battle.me:
		return
	var shut := (u.kind == Unit.Kind.TOWER and not battle.world.tower_open(u)) or (u.kind == Unit.Kind.CORE and not battle.world.core_open(u.team))
	var r := Rect2(at - Vector2(w * 0.5, h), Vector2(w, h))
	draw_rect(r.grow(2.0), Color(0.02, 0.025, 0.03, 0.85))
	if shut:
		draw_rect(r, Color(0.45, 0.46, 0.48))
		Look.text(self, Look.bold, at + Vector2(0, -h - 9 * k), "Warded", int(20 * k), Look.DIM, 1)
		return
	var part := clampf(u.hp / u.max_hp, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(w * part, h)), c)
	draw_rect(Rect2(r.position, Vector2(w * part, h * 0.35)), Color(1, 1, 1, 0.22))
	if u.shield > 0.0:
		var s := clampf(u.shield / u.max_hp, 0.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(w * minf(part, 1.0 - s), 0), Vector2(w * s, h)), Color(1, 1, 1, 0.85))
	if u.kind == Unit.Kind.COLOSSUS:
		Look.text(self, Look.bold, at + Vector2(0, -h - 8 * k), u.label, int(22 * k), Look.IVORY, 1)
	if u.kind == Unit.Kind.TOWER and battle.world.time < World.BRACED and not battle.world.practice:
		Look.text(self, Look.bold, at + Vector2(0, -h - 9 * k), "Braced until 3:00", int(20 * k), Look.DIM, 1)
	if champion:
		var x := 200.0 / u.max_hp * w
		var at_x := x
		while at_x < w - 2.0:
			draw_line(r.position + Vector2(at_x, 0), r.position + Vector2(at_x, h * 0.6), Color(0, 0, 0, 0.55), 1.0)
			at_x += x
		var badge := r.position + Vector2(-13 * k, h * 0.5)
		draw_circle(badge, 15 * k, Look.INK)
		draw_arc(badge, 15 * k, 0, TAU, 24, c, 2.0, true)
		Look.text(self, Look.bold, badge + Vector2(0, 7 * k), str(u.level), int(20 * k), Look.IVORY, 1, false)
		if named:
			Look.text(self, Look.bold, at + Vector2(0, -h - 8 * k), u.label, int(21 * k), Look.IVORY, 1)
		if u.quarry > 0:
			for i in u.quarry:
				draw_circle(at + Vector2((i - 1) * 16, 14 * k), 5 * k, Battle.HUE.thornwright)
		elif u.inscribed_t > 0.0:
			draw_circle(at + Vector2(0, 14 * k), 6 * k, Battle.HUE.ruinscribe)


## A small mark over whatever the goal line speaks of. When that is out of sight it
## waits at the edge of the screen, on the side to turn to.
func _way() -> void:
	var goal := battle.hud.goal_at if battle.hud else Vector2.INF
	if goal == Vector2.INF:
		return
	var far := battle.me.pos.distance_to(goal)
	if far < 12.0:
		return
	var cam := battle.camera
	var at := Vector3(goal.x, 6.5, goal.y)
	var k := Settings.hud
	var room := Rect2(Vector2(110, 190) * k, size - Vector2(220, 520) * k)
	var spot := cam.unproject_position(at)
	var behind := cam.is_position_behind(at)
	if behind or not room.has_point(spot):
		var to := cam.global_transform.affine_inverse() * at
		var way := Vector2(to.x, 0.0 if absf(to.x) > 0.5 else 1.0).normalized() if behind else (spot - room.get_center()).normalized()
		var mid := room.get_center()
		var reach := minf(room.size.x * 0.5 / maxf(absf(way.x), 0.001), room.size.y * 0.5 / maxf(absf(way.y), 0.001))
		spot = mid + way * reach
		var side := way.orthogonal()
		draw_colored_polygon(PackedVector2Array([spot + way * 34 * k, spot + way * 20 * k + side * 10 * k, spot + way * 20 * k - side * 10 * k]), Look.GOLD)
	var d := 13.0 * k
	draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -d - 4), spot + Vector2(d + 2, 0), spot + Vector2(0, d + 4), spot + Vector2(-d - 2, 0)]), Look.INK)
	draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -d), spot + Vector2(d - 2, 0), spot + Vector2(0, d), spot + Vector2(-d + 2, 0)]), Look.GOLD)
	Look.text(self, Look.bold, spot + Vector2(0, 40 * k), "%d m" % roundi(far), int(21 * k), Look.IVORY, 1)


func _crosshair() -> void:
	var m := size * 0.5
	var c := Color(1, 1, 1, 0.9)
	var gap := 7.0
	if battle.me.acting and not battle.me.act_released:
		gap = 12.0
	draw_circle(m, 2.6, Color(0, 0, 0, 0.6))
	draw_circle(m, 1.8, c)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		draw_line(m + d * gap, m + d * (gap + 8.0), Color(0, 0, 0, 0.5), 4.0)
		draw_line(m + d * gap, m + d * (gap + 8.0), c, 2.0)
	var t := maxf(_hit_t / 0.14, _kill_t / 0.45)
	if t > 0.0:
		var hc := Color(1.0, 0.5, 0.25, t) if _kill_t > 0.0 else Color(1, 1, 1, t)
		var r := 12.0 + (1.0 - t) * 5.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(m + d * r, m + d * (r + 8.0), hc, 3.0, true)
