class_name Sounds
extends Node3D
## Plays the game's sounds: a pool of voices in the world and one for the player's
## own ears. Repeats within a breath are dropped so a wave never turns to noise.

const VOICES := 28

var _world: Array[AudioStreamPlayer3D] = []
var _flat: Array[AudioStreamPlayer] = []
var _last := {}
var _loops := {}
static var _bank := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 9.0
		p.max_distance = 55.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_polyphony = 1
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


func at(name: String, pos: Vector3, db := 0.0, pitch := 1.0, wobble := 0.06) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name, -1000)) < 45:
		return
	_last[name] = now
	var best := _world[0]
	for p in _world:
		if not p.playing:
			best = p
			break
		if p.get_playback_position() > best.get_playback_position():
			best = p
	best.stream = bank(name)
	best.volume_db = db
	best.pitch_scale = pitch * randf_range(1.0 - wobble, 1.0 + wobble)
	best.global_position = pos
	best.play()


func ear(name: String, db := 0.0, pitch := 1.0) -> void:
	for p in _flat:
		if not p.playing:
			p.stream = bank(name)
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return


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
