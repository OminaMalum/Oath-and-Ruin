extends SceneTree
## Turns the poses in tools/moves.gd into animation clips, one library per
## champion (assets/figures/<name>.moves.res):
##   godot --headless --path . -s tools/smith.gd -- [champion ...]
##
## A move is a list of keys. Each key has a time and any of these channels; a
## channel only moves between the keys that name it, so hips can lead and hands
## can drag. Space is the body's own: +Z ahead, +X to its LEFT, metres.
##   hips   offset of the pelvis            turn   whole body about the up axis
##   yaw    hips only, degrees              tip    pelvis pitch, degrees forward
##   bend / twist / side   the spine, degrees (forward, to the left, to the right)
##   r, l   where the hands are, before the hips' offset is added
##   rd, ld which way the thing in the hand points (the thumb's side)
##   re, le where the elbows point          fr, fl the ankles; y above the floor
##   yr, yl foot yaw                        look   1 the head stays on the target
##   edge   which way the edge of a great blade faces; left out, it leads the cut
##   tumble the whole body head over heels, degrees
##   two    left hand on the weapon, this far along it from the right (0 = free)

const FPS := 30.0
const Moves := preload("res://tools/moves.gd")
const GAITS := {"Walk": "Walk_Loop", "Run": "Jog_Fwd_Loop", "Sprint": "Sprint_Loop"}
const REST := {
	"hips": Vector3(0, -0.06, 0), "turn": 0.0, "yaw": 0.0, "tip": 0.0, "bend": 4.0, "twist": 0.0, "side": 0.0,
	"r": Vector3(-0.30, 1.05, 0.25), "l": Vector3(0.30, 1.05, 0.25), "rd": Vector3(0, 0.6, 0.8), "ld": Vector3(0, 0.6, 0.8),
	"re": Vector3(-0.7, -1.0, -0.5), "le": Vector3(0.7, -1.0, -0.5),
	"fr": Vector3(-0.17, 0, -0.08), "fl": Vector3(0.17, 0, 0.08), "yr": -18.0, "yl": 18.0, "look": 1.0, "two": 0.0, "edge": Vector3.ZERO, "tumble": 0.0,
}

var sk: Skeleton3D
var size := 1.0
var tall := 1.0


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	for name: String in Moves.ALL:
		if only.is_empty() or name in only:
			_champion(name)
	quit()


func _champion(name: String) -> void:
	var fig: Node = (load("res://assets/figures/%s.glb" % name) as PackedScene).instantiate()
	sk = fig.find_children("*", "Skeleton3D")[0]
	size = _rest("pelvis").origin.y / 0.958
	var lib := AnimationLibrary.new()
	var stock: AnimationLibrary = load("res://assets/figures/%s.clips.res" % name)
	var stance: Dictionary = Moves.ALL[name].stance
	for move: String in Moves.ALL[name]:
		if move == "stance":
			continue
		if move == "gaits":
			for g: String in GAITS:
				lib.add_animation(g, _gait(stock.get_animation(GAITS[g]), Moves.ALL[name].gaits, stock.get_animation("Sword_Idle"), 1.0 if g != "Sprint" else 1.6))
			continue
		var d: Dictionary = Moves.ALL[name][move]
		lib.add_animation(move, _clip(d, stance, stock.get_animation(d.get("grip", "Sword_Idle"))))
	for move: String in Moves.SHARED:
		if not lib.has_animation(move):
			lib.add_animation(move, _clip(Moves.SHARED[move], stance, stock.get_animation("Sword_Idle")))
	ResourceSaver.save(lib, "res://assets/figures/%s.moves.res" % name, ResourceSaver.FLAG_COMPRESS)
	print("SMITHED ", name, " ", lib.get_animation_list())
	fig.free()


func _clip(d: Dictionary, stance: Dictionary, grip: Animation) -> Animation:
	var keys: Array = d.keys
	var long: float = keys[-1].t
	var loop: bool = d.get("loop", false)
	var tracks := {}
	for c: String in REST:
		var list := []
		for k: Dictionary in keys:
			if k.has(c):
				list.append([k.t, k[c]])
			elif c == "tumble" and k.has("home") and not list.is_empty():
				list.append([k.t, roundf(list[-1][1] / 360.0) * 360.0])
			elif k.has("home"):
				list.append([k.t, stance.get(c, REST[c]) + (roundf(k.home / 360.0) * 360.0 if c == "turn" else REST[c] * 0.0)])
		if list.is_empty() or float(list[0][0]) > 0.0:
			list.push_front([0.0, stance.get(c, REST[c])])
		tracks[c] = list
	var out := Animation.new()
	out.length = long
	out.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var rot := {}
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if grip.find_track("Skeleton3D:" + n, Animation.TYPE_ROTATION_3D) >= 0:
			rot[b] = out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(rot[b], "Skeleton3D:" + n)
	var pos := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos, "Skeleton3D:pelvis")
	var rests: Vector3 = stance.get("edge", Vector3.UP)
	var told := false
	for k: Dictionary in keys:
		told = told or k.has("edge")
	if told:
		tracks.edge = tracks.edge.filter(func(e: Array) -> bool: return (e[1] as Vector3) != Vector3.ZERO)
	var swing := []
	for f in int(ceilf(long * FPS)) + 1:
		var t := minf(f / FPS, long)
		var v := {}
		for c: String in tracks:
			v[c] = _at(tracks[c], t)
		_pose(v, grip)
		if _b("blade_0") >= 0:
			swing.append([t, _g("hand_r").basis.orthonormalized() * _rest("hand_r").basis.orthonormalized().inverse(), _g("hand_r").origin, v.edge])
		for b: int in rot:
			out.rotation_track_insert_key(rot[b], t, sk.get_bone_pose_rotation(b).normalized())
		out.position_track_insert_key(pos, t, sk.get_bone_pose_position(_b("pelvis")))
	if not swing.is_empty():
		_edge(out, swing, told, rests)
	out.optimize(0.008, 0.008, 3)
	return out


## Turns a great blade in the grip so its edge leads the cut, never its flat.
func _edge(out: Animation, swing: Array, told: bool, rests: Vector3) -> void:
	var n := swing.size()
	var want: Array[float] = []
	var sure: Array[float] = []
	for i in n:
		var turned: Basis = swing[i][1]
		var way: Vector3 = swing[i][3]
		var w := 1.0
		if not told:
			var a: Array = swing[maxi(i - 1, 0)]
			var b: Array = swing[mini(i + 1, n - 1)]
			var tip := func(s: Array) -> Vector3: return s[2] + (s[1] as Basis) * Vector3.BACK * 1.3
			way = (tip.call(b) - tip.call(a)) / maxf(float(b[0]) - float(a[0]), 0.001)
			w = smoothstep(4.0, 10.0, way.length())
		want.append(_roll(turned, way))
		sure.append(w)
	var home := _roll(swing[-1][1], rests)
	var angle: Array[float] = []
	var now := home
	for i in n:
		if sure[i] > 0.9:
			now = want[i]
			break
	for i in n:
		now += sure[i] * _half(want[i] - now)
		angle.append(now)
	# Both edges are alike, so the clip is shifted by half turns to end as the stance holds it.
	var last := 0
	for i in n:
		if sure[i] > 0.4:
			last = i
	var end := home + PI * roundf((angle[-1] - home) / PI)
	var track := out.add_track(Animation.TYPE_ROTATION_3D)
	out.track_set_path(track, "Skeleton3D:blade_0")
	var rest := sk.get_bone_rest(_b("blade_0")).basis.orthonormalized()
	var axis := (_rest("blade_0").basis.orthonormalized().inverse() * Vector3.BACK).normalized()
	for i in n:
		var k := smoothstep(0.0, 1.0, float(i - last) / maxf(n - 1 - last, 1.0)) if i > last and not told else 0.0
		var roll := lerpf(angle[i], end, k) - (end - home)
		out.rotation_track_insert_key(track, swing[i][0], (rest * Basis(axis, roll)).get_rotation_quaternion())


func _roll(turned: Basis, way: Vector3) -> float:
	var held := turned.inverse() * way
	held.z = 0.0
	return Vector3.UP.signed_angle_to(held, Vector3.BACK) if held.length() > 0.01 else 0.0


func _half(a: float) -> float:
	return a - PI * roundf(a / PI)


## A stock gait with the arms and back given to the weapon.
func _gait(from: Animation, d: Dictionary, grip: Animation, push: float) -> Animation:
	var out := Animation.new()
	out.length = from.length
	out.loop_mode = Animation.LOOP_LINEAR
	var rot := {}
	for b in sk.get_bone_count():
		var tr := from.find_track("Skeleton3D:" + sk.get_bone_name(b), Animation.TYPE_ROTATION_3D)
		if tr >= 0:
			rot[b] = [out.add_track(Animation.TYPE_ROTATION_3D), tr]
			out.track_set_path(rot[b][0], "Skeleton3D:" + sk.get_bone_name(b))
	var pos := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos, "Skeleton3D:pelvis")
	var hip := from.find_track("Skeleton3D:pelvis", Animation.TYPE_POSITION_3D)
	var swing := []
	for f in int(ceilf(from.length * FPS)) + 1:
		var t := minf(f / FPS, from.length)
		for b in sk.get_bone_count():
			sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin)
			sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion())
			if rot.has(b):
				var n := sk.get_bone_name(b)
				var held := (n.ends_with("_r") and d.has("r")) or (n.ends_with("_l") and d.has("l"))
				var g := grip.find_track("Skeleton3D:" + n, Animation.TYPE_ROTATION_3D)
				sk.set_bone_pose_rotation(b, grip.rotation_track_interpolate(g, 0.0) if held and n.contains("_0") and g >= 0 else from.rotation_track_interpolate(rot[b][1], t))
		var feet := {}
		sk.set_bone_pose_position(_b("pelvis"), from.position_track_interpolate(hip, t))
		for s: String in ["l", "r"]:
			feet[s] = _g("foot_" + s)
		var low := _world(sk.get_bone_parent(_b("pelvis"))).basis.inverse() * Vector3(0, -float(d.get("drop", 0.0)) * size, 0)
		sk.set_bone_pose_position(_b("pelvis"), sk.get_bone_pose_position(_b("pelvis")) + low)
		for s: String in ["l", "r"]:
			_limb("thigh_" + s, "calf_" + s, "foot_" + s, feet[s].origin, Vector3(0, 0.1, 1.0))
			_face("foot_" + s, feet[s].basis)
		for s: String in ["spine_01", "spine_02", "spine_03"]:
			_spin(s, Quaternion(Vector3.UP, deg_to_rad(d.get("twist", 0.0) / 3.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(d.get("bend", 0.0) * push / 3.0)))
		_spin("neck_01", Quaternion(Vector3.UP, deg_to_rad(-d.get("twist", 0.0) * 0.5)) * Quaternion(Vector3.RIGHT, deg_to_rad(-d.get("bend", 0.0) * push * 0.4)))
		_spin("Head", Quaternion(Vector3.UP, deg_to_rad(-d.get("twist", 0.0) * 0.5)) * Quaternion(Vector3.RIGHT, deg_to_rad(-d.get("bend", 0.0) * push * 0.5)))
		# The hands ride on the chest, but only take half of its rocking.
		var chest := _g("spine_03")
		var still := _rest("spine_03")
		var rock := Quaternion.IDENTITY.slerp((chest.basis * still.basis.inverse()).orthonormalized().get_rotation_quaternion(), 0.5)
		for s: String in ["r", "l"]:
			if d.has(s):
				_arm(s, chest.origin + rock * (d[s] * size - still.origin), d.get("re" if s == "r" else "le", REST["re" if s == "r" else "le"]), (rock * (d["rd" if s == "r" else "ld"] as Vector3)).normalized())
		if _b("blade_0") >= 0:
			swing.append([t, _g("hand_r").basis.orthonormalized() * _rest("hand_r").basis.orthonormalized().inverse(), _g("hand_r").origin, d.edge])
		for b: int in rot:
			out.rotation_track_insert_key(rot[b][0], t, sk.get_bone_pose_rotation(b).normalized())
		out.position_track_insert_key(pos, t, sk.get_bone_pose_position(_b("pelvis")))
	if not swing.is_empty():
		_edge(out, swing, true, d.edge)
	out.optimize(0.008, 0.008, 3)
	return out


## A smooth curve that never overshoots a key, so a held pose holds.
func _at(list: Array, t: float) -> Variant:
	var i := 0
	while i < list.size() - 1 and float(list[i + 1][0]) <= t:
		i += 1
	if i >= list.size() - 1:
		return list[-1][1]
	var h := float(list[i + 1][0]) - float(list[i][0])
	var x := (t - float(list[i][0])) / h
	if list[i][1] is Vector3:
		var o := Vector3.ZERO
		for axis in 3:
			o[axis] = _hermite(list, i, h, x, func(j: int) -> float: return list[j][1][axis])
		return o
	return _hermite(list, i, h, x, func(j: int) -> float: return list[j][1])


func _hermite(list: Array, i: int, h: float, x: float, get_at: Callable) -> float:
	var a: float = get_at.call(i)
	var b: float = get_at.call(i + 1)
	var m := [0.0, 0.0]
	for e in 2:
		var j := i + e
		if j > 0 and j < list.size() - 1:
			var d0: float = (get_at.call(j) - get_at.call(j - 1)) / (float(list[j][0]) - float(list[j - 1][0]))
			var d1: float = (get_at.call(j + 1) - get_at.call(j)) / (float(list[j + 1][0]) - float(list[j][0]))
			m[e] = 2.0 * d0 * d1 / (d0 + d1) if d0 * d1 > 0.0 else 0.0
	var x2 := x * x
	var x3 := x2 * x
	return (2 * x3 - 3 * x2 + 1) * a + (x3 - 2 * x2 + x) * h * m[0] + (-2 * x3 + 3 * x2) * b + (x3 - x2) * h * m[1]


# --- One pose ---------------------------------------------------------------

func _b(n: String) -> int:
	return sk.find_bone(n)


func _rest(n: String) -> Transform3D:
	return sk.get_bone_global_rest(_b(n))


## Worked out here because a skeleton outside the scene does not keep its poses up to date.
func _g(n: String) -> Transform3D:
	return _world(_b(n))


func _world(b: int) -> Transform3D:
	var at := Transform3D.IDENTITY
	while b >= 0:
		at = sk.get_bone_pose(b) * at
		b = sk.get_bone_parent(b)
	return at


## Sets the turn of a bone in the body's space and leaves its joint where it is.
func _face(n: String, basis: Basis) -> void:
	var b := _b(n)
	var p := sk.get_bone_parent(b)
	var parent := _world(p).basis if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(b, (parent.orthonormalized().inverse() * basis.orthonormalized()).get_rotation_quaternion())


func _spin(n: String, q: Quaternion) -> void:
	_face(n, Basis(q) * _g(n).basis)


func _pose(v: Dictionary, grip: Animation) -> void:
	for b in sk.get_bone_count():
		sk.set_bone_pose_position(b, sk.get_bone_rest(b).origin)
		var tr := grip.find_track("Skeleton3D:" + sk.get_bone_name(b), Animation.TYPE_ROTATION_3D)
		var n := sk.get_bone_name(b)
		var finger := n.contains("_0") and (n.ends_with("_l") or n.ends_with("_r"))
		sk.set_bone_pose_rotation(b, grip.rotation_track_interpolate(tr, 0.0) if finger and tr >= 0 else sk.get_bone_rest(b).basis.get_rotation_quaternion())
	var spin := Quaternion(Vector3.UP, deg_to_rad(v.turn))
	var heading := spin * Quaternion(Vector3.UP, deg_to_rad(v.yaw))
	var hips: Vector3 = spin * (v.hips * size)
	var pelvis := _b("pelvis")
	var root := _world(sk.get_bone_parent(pelvis))
	sk.set_bone_pose_position(pelvis, root.affine_inverse() * (_rest("pelvis").origin + hips))
	_face("pelvis", Basis(heading * Quaternion(Vector3.RIGHT, deg_to_rad(v.tip))) * _rest("pelvis").basis)
	for s: String in ["spine_01", "spine_02", "spine_03"]:
		var bow := heading * Quaternion(Vector3.UP, deg_to_rad(v.twist)) 
		var lean := Quaternion(bow * Vector3.RIGHT, deg_to_rad(v.bend / 3.0)) * Quaternion(bow * Vector3.BACK, deg_to_rad(v.side / 3.0))
		_spin(s, lean * Quaternion(Vector3.UP, deg_to_rad(v.twist / 3.0)))
	var gaze := Basis(spin * Quaternion(Vector3.RIGHT, deg_to_rad(4.0))) * _rest("Head").basis
	for part: Array in [["neck_01", 0.45], ["Head", 0.95]]:
		var now := _g(part[0]).basis.orthonormalized().get_rotation_quaternion()
		var straight := now
		if part[0] == "Head":
			straight = gaze.orthonormalized().get_rotation_quaternion()
		else:
			straight = (Basis(spin) * _rest("neck_01").basis).orthonormalized().get_rotation_quaternion()
		_face(part[0], Basis(now.slerp(straight, part[1] * v.look)))
	var r: Vector3 = spin * (v.r * size) + hips
	var l: Vector3 = spin * (v.l * size) + hips
	var rd: Vector3 = (spin * (v.rd as Vector3)).normalized()
	if absf(v.two) > 0.01:
		l = l.lerp(r + rd * v.two, clampf(absf(v.two) * 8.0, 0.0, 1.0))
	_arm("r", r, spin * (v.re as Vector3), rd)
	if absf(v.two) > 0.01:
		# The wrist may not have reached; the left hand goes where the shaft really is.
		l = _g("hand_r").origin + rd * v.two * size
	_arm("l", l, spin * (v.le as Vector3), rd if absf(v.two) > 0.01 else (spin * (v.ld as Vector3)).normalized())
	for s: String in ["l", "r"]:
		var foot: Vector3 = v["f" + s]
		var ankle := _rest("foot_" + s).origin.y
		var goal := spin * (Vector3(foot.x, 0, foot.z) * size) + Vector3(0, ankle + foot.y * size, 0)
		var toe := spin * Quaternion(Vector3.UP, deg_to_rad(v["y" + s]))
		_limb("thigh_" + s, "calf_" + s, "foot_" + s, goal, toe * Vector3(0, 0.1, 1.0))
		# A lifted heel points the toes down.
		_face("foot_" + s, Basis(toe * Quaternion(Vector3.RIGHT, clampf(foot.y * 2.2, 0.0, 0.9))) * _rest("foot_" + s).basis)
	if absf(v.tumble) > 0.01:
		_spin("pelvis", Quaternion(spin * Vector3.RIGHT, deg_to_rad(v.tumble)))


func _arm(s: String, goal: Vector3, pole: Vector3, thing: Vector3) -> void:
	# The collar bone gives a little toward a hand that reaches.
	var shoulder := _g("upperarm_" + s).origin
	var out := _g("upperarm_" + s).basis.y.normalized()
	var way := (goal - shoulder).normalized()
	var give := Quaternion(out, way) if out.dot(way) > -0.98 else Quaternion.IDENTITY
	_spin("clavicle_" + s, Quaternion.IDENTITY.slerp(give, 0.16))
	_limb("upperarm_" + s, "lowerarm_" + s, "hand_" + s, goal, pole)
	# The hand: what it holds points along `thing`, the wrist stays near the forearm.
	var fore := (_g("hand_" + s).origin - _g("lowerarm_" + s).origin).normalized()
	var along := fore.slide(thing)
	along = along.normalized() if along.length() > 0.05 else pole.slide(thing).normalized()
	var side := -1.0 if s == "r" else 1.0
	var from := Basis(Vector3(side, 0, 0), Vector3.BACK.cross(Vector3(side, 0, 0)), Vector3.BACK)
	var to := Basis(along, thing.cross(along), thing)
	_face("hand_" + s, to * from.inverse() * _rest("hand_" + s).basis)


func _limb(upper: String, lower: String, end: String, goal: Vector3, pole: Vector3) -> void:
	var a := _g(upper).origin
	var b := _g(lower).origin
	var c := _g(end).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var to := goal - a
	var d := clampf(to.length(), absf(la - lb) + 0.08, (la + lb) * 0.992)
	var dir := to.normalized()
	var side := pole.slide(dir)
	side = side.normalized() if side.length() > 0.01 else Vector3.FORWARD.slide(dir).normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var joint := a + dir * x + side * sqrt(maxf(la * la - x * x, 0.0))
	_spin(upper, Quaternion((b - a).normalized(), (joint - a).normalized()))
	b = _g(lower).origin
	c = _g(end).origin
	_spin(lower, Quaternion((c - b).normalized(), (a + dir * d - b).normalized()))
