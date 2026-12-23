class_name Posture
extends SkeletonModifier3D
## What a clip cannot know, added on top of it: which way the legs travel while
## the chest stays on target, how far the body leans, a flinch, and the bow.
## Works in the figure's own space, where +Z is forward and +X is its left.

var legs := 0.0
var lean := Vector2.ZERO
var pitch := 0.0
## 0 bow at rest, 1 bow raised.
var bow := 0.0
## 0 string straight, 1 full draw.
var draw := 0.0
var archer := false
## How the shield is held now, so a fallen body can keep it.
var shield_pose := Quaternion.IDENTITY

var _flinch := Vector2.ZERO
var _flinch_v := Vector2.ZERO
## A heavy blow, taken in the middle of anything: it folds the whole upper body
## whatever move is playing, and springs back slower than a flinch.
var _reel := Vector2.ZERO
var _reel_v := Vector2.ZERO
var _legs := 0.0
var _shield := INF
var _lean := Vector2.ZERO
var _ids := {}
var _rest := {}


func kick(d: Vector2) -> void:
	_flinch_v += d


## `d` points the way the body is thrown: right, forward.
func reel(d: Vector2) -> void:
	_reel_v += d


func _bone(n: String) -> int:
	if not _ids.has(n):
		_ids[n] = get_skeleton().find_bone(n)
	return _ids[n]


func _turn(n: String, q: Quaternion) -> void:
	var sk := get_skeleton()
	var b := _bone(n)
	var g := sk.get_bone_global_pose(b)
	g.basis = Basis(q) * g.basis
	sk.set_bone_global_pose(b, g)


func _process_modification_with_delta(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_flinch_v += (-_flinch * 160.0 - _flinch_v * 15.0) * dt
	_flinch += _flinch_v * dt
	_flinch = _flinch.limit_length(0.5)
	_reel_v += (-_reel * 105.0 - _reel_v * 13.0) * dt
	_reel += _reel_v * dt
	_reel = _reel.limit_length(1.0)
	_legs = lerp_angle(_legs, legs, 1.0 - exp(-14.0 * dt))
	_lean = _lean.lerp(lean, 1.0 - exp(-9.0 * dt))
	if absf(_legs) > 0.01:
		_turn("pelvis", Quaternion(Vector3.UP, _legs))
		for s: String in ["spine_01", "spine_02", "spine_03"]:
			_turn(s, Quaternion(Vector3.UP, -_legs / 3.0))
	var tilt := Quaternion(Vector3.RIGHT, (_lean.y + _flinch.y) * 0.5) * Quaternion(Vector3.BACK, (_lean.x + _flinch.x) * 0.5)
	_turn("spine_01", tilt)
	_turn("spine_03", tilt * Quaternion(Vector3.RIGHT, pitch * 0.5))
	if _reel.length() > 0.02:
		var axis := Vector3(_reel.y, 0.0, _reel.x)
		var far := axis.length()
		axis /= far
		_turn("spine_01", Quaternion(axis, far * 0.35))
		_turn("spine_02", Quaternion(axis, far * 0.35) * Quaternion(Vector3.UP, _reel.x * 0.4))
		_turn("spine_03", Quaternion(axis, far * 0.35))
		# The head stays behind, then whips after.
		_turn("Head", Quaternion(axis, clampf(-_reel_v.length() * 0.04 + far * 0.6, -0.5, 0.5)))
		_turn("upperarm_l", Quaternion(Vector3.BACK, far * 0.55))
		_turn("upperarm_r", Quaternion(Vector3.BACK, -far * 0.55))
	if archer:
		_archer()
	if _bone("shield_0") >= 0:
		_hold_shield(dt)


## Turns the shield about its own face so its top stays up while the arm swings.
## In the rest pose the face looks up and the top points behind the figure.
func _hold_shield(dt: float) -> void:
	var sk := get_skeleton()
	var b := _bone("shield_0")
	var g := sk.get_bone_global_pose(sk.get_bone_parent(b)) * sk.get_bone_rest(b)
	var turned := g.basis.orthonormalized() * sk.get_bone_global_rest(b).basis.orthonormalized().inverse()
	var face := (turned * Vector3.UP).normalized()
	var up := Vector3.UP.slide(face)
	# Lying flat there is no up to find, so the last answer stands.
	if up.length() > 0.2:
		var want := (turned * Vector3.FORWARD).signed_angle_to(up, face)
		_shield = want if is_inf(_shield) else lerp_angle(_shield, want, 1.0 - exp(-20.0 * dt))
	if not is_inf(_shield):
		g.basis = Basis(face, _shield) * g.basis
	sk.set_bone_global_pose(b, g)
	shield_pose = sk.get_bone_pose_rotation(b)


func _archer() -> void:
	var sk := get_skeleton()
	var string := _bone("string_0")
	if _rest.is_empty():
		for n: String in ["hand_l", "hand_r", "string_0", "limbu_0", "limbd_0"]:
			_rest[n] = sk.get_bone_global_rest(_bone(n))
		_rest["string_local"] = sk.get_bone_rest(string)
	if bow < 0.01:
		sk.set_bone_pose_position(string, (_rest["string_local"] as Transform3D).origin)
		_bend(sk.get_bone_global_pose(_bone("hand_l")), 0.0)
		return
	# Side on to the target: left shoulder forward, eyes still down range.
	for s: String in ["spine_01", "spine_02", "spine_03"]:
		_turn(s, Quaternion(Vector3.UP, deg_to_rad(-22.0) * bow))
	_turn("neck_01", Quaternion(Vector3.UP, deg_to_rad(30.0) * bow))
	_turn("Head", Quaternion(Vector3.UP, deg_to_rad(32.0) * bow))
	var aim := Quaternion(Vector3.RIGHT, -pitch) * Vector3.BACK
	var head := sk.get_bone_global_pose(_bone("Head")).origin
	# Held out past her own shoulder, because the player only ever sees her back.
	var grip := head + Vector3(0.52, -0.10, 0) + aim * 0.46
	var chin := head + Vector3(-0.03, -0.02, 0.13)
	_reach("upperarm_l", "lowerarm_l", "hand_l", grip, Vector3(0.6, -1.0, 0.0), bow)
	# In the rest pose the arm lies along +X and the bow's limbs along Z. It
	# stands nearly upright, so the whole curve is clear of her body.
	var up := (Vector3.UP + Vector3(0.10, 0, 0)).slide(aim).normalized()
	var frame := Basis(aim, up.cross(aim).normalized() * -1.0, up).orthonormalized()
	if frame.determinant() < 0.0:
		frame = Basis(aim, up.cross(aim).normalized(), up)
	var hand := sk.get_bone_global_pose(_bone("hand_l"))
	var held := frame * (_rest["hand_l"] as Transform3D).basis
	hand.basis = Basis(hand.basis.get_rotation_quaternion().slerp(held.get_rotation_quaternion(), bow))
	sk.set_bone_global_pose(_bone("hand_l"), hand)
	_bend(hand, draw)
	# The string follows the drawing hand, the hand follows the string.
	var s_rest := (_rest["hand_l"] as Transform3D).affine_inverse() * (_rest["string_0"] as Transform3D)
	var idle := hand * s_rest
	var nock := idle.origin.lerp(chin, draw)
	idle.origin = nock
	sk.set_bone_global_pose(string, idle)
	_reach("upperarm_r", "lowerarm_r", "hand_r", nock - aim * 0.09 + Vector3(-0.02, 0, 0), Vector3(-1.0, 0.35, -0.6), bow)


## The limbs come back with the string.
func _bend(hand: Transform3D, k: float) -> void:
	var from := hand * (_rest["hand_l"] as Transform3D).affine_inverse()
	for n: String in ["limbu_0", "limbd_0"]:
		var r: Transform3D = _rest[n]
		r.basis = Basis(Vector3.UP, (-0.42 if n == "limbu_0" else 0.42) * k) * r.basis
		get_skeleton().set_bone_global_pose(_bone(n), from * r)


## Two bone reach: puts `hand` at `goal`, elbow toward `pole`.
func _reach(upper: String, lower: String, hand: String, goal: Vector3, pole: Vector3, weight: float) -> void:
	var sk := get_skeleton()
	var a := sk.get_bone_global_pose(_bone(upper))
	var b := sk.get_bone_global_pose(_bone(lower))
	var c := sk.get_bone_global_pose(_bone(hand))
	goal = c.origin.lerp(goal, weight)
	var la := a.origin.distance_to(b.origin)
	var lb := b.origin.distance_to(c.origin)
	var to := goal - a.origin
	var d := clampf(to.length(), 0.05, (la + lb) * 0.995)
	var dir := to.normalized()
	var side := pole.slide(dir).normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var elbow := a.origin + dir * x + side * sqrt(maxf(la * la - x * x, 0.0))
	a.basis = Basis(Quaternion((b.origin - a.origin).normalized(), (elbow - a.origin).normalized())) * a.basis
	sk.set_bone_global_pose(_bone(upper), a)
	b = sk.get_bone_global_pose(_bone(lower))
	c = sk.get_bone_global_pose(_bone(hand))
	b.basis = Basis(Quaternion((c.origin - b.origin).normalized(), (a.origin + dir * d - b.origin).normalized())) * b.basis
	sk.set_bone_global_pose(_bone(lower), b)
