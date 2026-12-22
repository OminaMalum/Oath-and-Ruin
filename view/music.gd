class_name Music
extends Node
## One mood plays at a time and slides into the next. The fight theme waits for a
## real fight, and keeps its place if the next one starts soon after.

const LEVEL := {"menu": -6.0, "calm": -13.0, "fight": -9.0, "victory": -5.0, "defeat": -6.0}
const LOOPS := ["menu", "calm", "fight"]
const QUIET := -50.0

var mood := ""
var _voices := {}
var _away := {}
var _muffle := AudioEffectLowPassFilter.new()
var _clear := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, "Music")
	while AudioServer.get_bus_effect_count(bus) > 0:
		AudioServer.remove_bus_effect(bus, 0)
	AudioServer.add_bus_effect(bus, _muffle)
	for name: String in LEVEL:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/music/%s.ogg" % name)
		(p.stream as AudioStreamOggVorbis).loop = name in LOOPS
		p.volume_db = QUIET
		p.bus = "Music"
		add_child(p)
		_voices[name] = p
		_away[name] = 99.0


func play(name: String) -> void:
	if name == mood:
		return
	mood = name
	if name == "":
		return
	var p: AudioStreamPlayer = _voices[name]
	if p.playing and _away[name] < 25.0:
		p.stream_paused = false
	else:
		p.stream_paused = false
		p.play()


## Under water while the player lies dead, softer behind the pause menu.
func _process(delta: float) -> void:
	var battle := get_parent().get("battle") as Battle
	var dead := battle != null and battle.world.winner < 0 and not battle.me.alive
	_clear = move_toward(_clear, 0.0 if dead else 1.0, delta * 1.5)
	_muffle.cutoff_hz = 500.0 * pow(40.0, _clear)
	var hush := -7.0 if battle and get_tree().paused else 0.0
	for name: String in _voices:
		var p: AudioStreamPlayer = _voices[name]
		var on := name == mood
		_away[name] = 0.0 if on else _away[name] + delta
		if not p.playing or p.stream_paused:
			continue
		# A fight comes in fast and leaves slowly.
		var speed := 34.0 if on else 13.0
		var level := move_toward(p.volume_db, LEVEL[name] + hush if on else QUIET, speed * delta)
		if level != p.volume_db:
			p.volume_db = level
		if not on and p.volume_db <= QUIET:
			p.stream_paused = true
