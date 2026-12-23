class_name Sounds
extends Node3D
## Plays the game's sounds: a pool of voices in the world and one for the player's
## own ears. Repeats within a breath are dropped so a wave never turns to noise.
##
## World sounds are short, so each gets its loudness and direction once, as it
## starts. Engine 3D players rewrite their routing every tick instead, and the
## mixing thread can crash reading it when the machine is busy (4.7.2).

const VOICES := 28
## A sound is at full strength this near, and gone at FAR.
const NEAR := 9.0
const FAR := 55.0
## One bus for each direction, hard left to hard right.
const PANS: Array[float] = [-0.75, -0.4, 0.0, 0.4, 0.75]

var _world: Array[AudioStreamPlayer] = []
var _flat: Array[AudioStreamPlayer] = []
var _last := {}
var _takes := {}
var _loops := {}
static var _bank := {}
static var _count := {}


func _ready() -> void:
	# A teamfight stacks many sounds at once: hold the peak just under full scale.
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in PANS.size():
		if AudioServer.get_bus_index("Side%d" % i) < 0:
			var bus := AudioServer.bus_count
			AudioServer.add_bus(bus)
			AudioServer.set_bus_name(bus, "Side%d" % i)
			var pan := AudioEffectPanner.new()
			pan.pan = PANS[i]
			AudioServer.add_bus_effect(bus, pan)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_world.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_flat.append(p)


static func bank(name: String) -> AudioStream:
	if not _bank.has(name):
		_bank[name] = load("res://assets/sounds/%s.wav" % name)
	return _bank[name]


## Reads every sound these champions can make, so the first blow of a match does not wait on the disk.
static func warm(keys: Array) -> void:
	var names := ["swing", "hit_bolt", "hit_melee", "stun", "shield", "dash", "heal", "stone_hit_", "blow_light_", "blow_heavy_", "colossus_step_", "death_champion", "death_minion", "chain_pull", "clause", "seam", "tower_fall"]
	for key: String in keys:
		names.append(key + "_hit_")
		for a in Kits.abilities(key):
			for table: Dictionary in [Cues.BEGIN, Cues.SWING, Cues.RELEASE, Cues.LAND, Cues.HIT]:
				for id: String in [a.id, a.id + "_big"]:
					if table.has(id):
						names.append(table[id][0])
	for name: String in names:
		if not name.ends_with("_"):
			bank(name)
			continue
		var n := 0
		while ResourceLoader.exists("res://assets/sounds/%s%d.wav" % [name, n]):
			bank("%s%d" % [name, n])
			n += 1
		_count[name] = n


## One of a sound's takes, never the one heard last.
func _take(name: String) -> AudioStream:
	if not name.ends_with("_"):
		return bank(name)
	if not _count.has(name):
		_count[name] = 0
		while ResourceLoader.exists("res://assets/sounds/%s%d.wav" % [name, _count[name]]):
			_count[name] += 1
	_takes[name] = (int(_takes.get(name, 0)) + randi_range(1, _count[name] - 1)) % int(_count[name])
	return bank("%s%d" % [name, _takes[name]])


## A line from Cues: name, loudness, and perhaps a pitch.
func cue(line: Array, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if line:
		at(line[0], pos, float(line[1]) + db, pitch * (float(line[2]) if line.size() > 2 else 1.0), 0.03)


func at(name: String, pos: Vector3, db := 0.0, pitch := 1.0, wobble := 0.06) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -1000)) < 45:
		return
	var cam := get_viewport().get_camera_3d()
	var to := cam.global_transform.affine_inverse() * pos if cam else Vector3.ZERO
	var far := to.length()
	if far >= FAR:
		return
	_last[name] = now
	var best := _world[0]
	for p in _world:
		if not p.playing:
			best = p
			break
		if p.get_playback_position() > best.get_playback_position():
			best = p
	best.stream = _take(name)
	best.volume_db = db + linear_to_db(minf(NEAR / maxf(far, 0.1), 1.2) * (1.0 - far / FAR))
	best.bus = "Side%d" % clampi(roundi(to.x / maxf(far, 4.0) * 2.0) + 2, 0, 4)
	best.pitch_scale = pitch * randf_range(1.0 - wobble, 1.0 + wobble)
	best.play()


func ear(name: String, db := 0.0, pitch := 1.0) -> void:
	for p in _flat:
		if not p.playing:
			p.stream = _take(name)
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return


func level(name: String, db: float) -> void:
	if _loops.has(name):
		_loops[name].volume_db = db


func loop(name: String, db := 0.0) -> void:
	if _loops.has(name):
		return
	var s: AudioStreamWAV = bank(name).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play()
	_loops[name] = p


func stop(name: String) -> void:
	if _loops.has(name):
		_loops[name].queue_free()
		_loops.erase(name)
