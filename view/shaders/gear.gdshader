shader_type spatial;
#include "step_aside.gdshaderinc"
// Everything a figure wears. UV is the figure's own baked atlas, UV2 is in
// metres and carries the woven, tanned or brushed surface.

uniform vec3 dye : source_color = vec3(1.0);
uniform float metal = 0.0;
uniform float rough = 0.8;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tiles = 2.0;
uniform float grain = 0.8;
// red: soft shadow, green: worn edges, blue: ornament
uniform sampler2D mask : filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 inlay : source_color = vec3(0.8, 0.62, 0.32);
uniform float inlay_metal = 0.9;
uniform vec3 worn : source_color = vec3(0.9);
uniform float wear = 0.6;
uniform float rim_power = 0.35;
uniform float solid = 0.0;  // 1 on the player's own champion, which never thins out
global uniform float night;
uniform vec3 side : source_color = vec3(1.0);  // the team's light, for the edge at night

void fragment() {
	if (!IN_SHADOW_PASS && solid < 0.5) { body_aside((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy); }
	vec3 m = texture(mask, UV).rgb;
	// The figure is baked standing still; in motion no corner is ever this black.
	m.r = 0.30 + 0.70 * m.r;
	vec3 s = texture(surface, UV2 * tiles).rgb;
	vec3 c = dye * s * COLOR.rgb;
	float r = rough * mix(1.15, 0.85, s.r);
	float k = metal;
	c = mix(c, inlay * mix(0.75, 1.1, s.r), m.b);
	k = mix(k, inlay_metal, m.b);
	r = mix(r, 0.42, m.b * inlay_metal);
	float w = m.g * wear;
	c = mix(c, worn, w);
	r = mix(r, r * 0.75, w * metal);
	// Dirt stays where hands and weather do not reach.
	float deep = 1.0 - m.r;
	c *= mix(vec3(1.0), vec3(0.34, 0.29, 0.25), smoothstep(0.25, 1.0, deep));
	r = mix(r, 0.95, smoothstep(0.35, 0.9, deep) * 0.7);
	ALBEDO = c;
	METALLIC = k * mix(1.0, 0.55, smoothstep(0.3, 0.9, deep));
	SPECULAR = 0.55;
	ROUGHNESS = clamp(r, 0.08, 1.0);
	AO = m.r;
	AO_LIGHT_AFFECT = 0.35;
	vec2 n = texture(relief, UV).rg * 2.0 - 1.0;
	n += (texture(surface_n, UV2 * tiles).rg * 2.0 - 1.0) * grain * (1.0 - 0.7 * m.b);
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	RIM = rim_power;
	RIM_TINT = 0.4;
	// By night a cold edge and a little fill keep the shape apart from the dark.
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = (mix(vec3(0.55, 0.66, 0.85), side, 0.5) * edge * 0.55 + c * 0.07) * night;
}
