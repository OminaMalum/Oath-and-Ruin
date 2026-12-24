shader_type spatial;
#include "step_aside.gdshaderinc"
#include "night.gdshaderinc"
// Carved and laid stone. UVs are already in metres (see tools/blender/stage_kit.py).
// COLOR.r is painted shade, COLOR.g is how much moss likes this spot.
uniform sampler2D albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.78, 0.77, 0.76);
uniform float grey = 0.55;
uniform vec3 moss : source_color = vec3(0.32, 0.36, 0.12);
uniform float moss_amount = 1.0;
varying vec3 world;
varying vec3 wn;
varying flat float gone;
varying flat float solid;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	solid = INSTANCE_CUSTOM.w;
	gone = whole_piece(MODEL_MATRIX, CAMERA_POSITION_WORLD, INSTANCE_CUSTOM);
}
void fragment() {
	if (!IN_SHADOW_PASS) {
		if (gone > 0.5) { discard; }
		clear_lens(VERTEX, FRAGCOORD.xy);
		if (solid < 0.5) { step_aside(world, CAMERA_POSITION_WORLD); }
	}
	vec3 c = texture(albedo, UV).rgb;
	c = mix(c, vec3(dot(c, vec3(0.4, 0.45, 0.15))), grey) * tint;
	float big = texture(brush, world.xz * 0.043 + world.y * 0.06).r;
	float small = texture(brush, world.zx * 0.21 + world.y * 0.17).r;
	c *= mix(0.72, 1.18, big) * mix(0.9, 1.08, small);
	c *= mix(0.35, 1.32, COLOR.r);
	float m = smoothstep(0.32, 0.62, COLOR.g * 0.9 + (small - 0.5) * 0.45 + max(wn.y, 0.0) * 0.12) * moss_amount;
	ALBEDO = mix(c, moss * mix(0.55, 1.2, small), m * 0.85);
	// The moon must not turn pale walls into the brightest thing in a fight.
	ALBEDO *= 1.0 - 0.30 * night;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = mix(0.82, 1.0, m);
	SPECULAR = 0.3;
}
