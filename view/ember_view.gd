class_name EmberView
extends Node3D
## The ember on a flank: where it will land, its fall, and the ground to hold.

const HUE := Color(1.0, 0.62, 0.24)
const HIGH := 34.0
const FALL := 1.3

var battle: Battle
var _spot: MeshInstance3D
var _pillar: MeshInstance3D
var _fire: Node3D
var _lamp: OmniLight3D
var _tint := HUE


func _ready() -> void:
	_spot = Fx.mark(World.EMBER_REACH, HUE, 0)
	_spot.position.y = 0.07
	add_child(_spot)
	_pillar = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.10
	c.bottom_radius = 0.22
	c.height = 26.0
	c.radial_segments = 10
	c.cap_top = false
	c.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	c.material = m
	_pillar.mesh = c
	_pillar.position.y = 13.0
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pillar)
	_fire = Node3D.new()
	var core := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.26
	s.height = 0.52
	s.radial_segments = 16
	s.rings = 8
	core.mesh = s
	core.material_override = Stage.glow(HUE.lightened(0.35), 4.0)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire.add_child(core)
	_fire.add_child(Fx.flame(2.4))
	_lamp = OmniLight3D.new()
	_lamp.light_color = HUE
	_lamp.omni_range = 10.0
	_fire.add_child(_lamp)
	add_child(_fire)
	visible = false


func _process(delta: float) -> void:
	var w := battle.world
	visible = w.ember > 0
	if not visible:
		return
	position = Vector3(w.ember_spot.x, 0, w.ember_spot.y)
	var down := w.ember == 2
	var left := w.ember_at - w.time
	var want := Figure.GLOW[w.ember_team] if down and w.ember_team >= 0 and w.ember_hold > 0.0 else HUE
	_tint = _tint.lerp(want, 1.0 - exp(-8.0 * delta))
	var mark := Fx.mat(_spot)
	mark.set_shader_parameter("tint", _tint)
	mark.set_shader_parameter("fill", w.ember_hold if down else 1.0 - left / World.EMBER_WARN)
	mark.set_shader_parameter("fade", 1.0 if down else 0.55)
	var beat := 0.5 + 0.5 * sin(w.time * 4.0)
	((_pillar.mesh as CylinderMesh).material as StandardMaterial3D).albedo_color = Color(_tint, 0.20 + 0.08 * beat if down else 0.10 + 0.08 * beat)
	_fire.visible = down or left < FALL
	_fire.position.y = 1.5 + 0.12 * sin(w.time * 2.0) if down else 1.5 + HIGH * clampf(left / FALL, 0.0, 1.0)
	_lamp.light_energy = 1.6 + 0.5 * beat if down else 4.0
