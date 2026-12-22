shader_type spatial;
#include "step_aside.gdshaderinc"
#include "night.gdshaderinc"
// The whole floor in one surface: worn paving down the lane, turf and earth in
// the flanks, leaves blown into the corners. mask: R paved, G near a wall, B court.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slab : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D slab_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 extent = vec2(46.0, 84.0);
uniform vec3 grass_dark : source_color = vec3(0.17, 0.20, 0.08);
uniform vec3 grass_light : source_color = vec3(0.36, 0.34, 0.14);
varying vec3 world;
varying vec3 wn;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}
vec4 leaves(vec2 q, float many) {
	vec2 id = floor(q);
	vec3 h = fract(sin(vec3(dot(id, vec2(127.1, 311.7)), dot(id, vec2(269.5, 183.3)), dot(id, vec2(419.2, 371.9)))) * 43758.5453);
	vec2 f = fract(q) - 0.5 - (h.xy - 0.5) * 0.45;
	float a = h.z * 6.283;
	f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
	// A pointed leaf: two arcs meeting.
	float d = abs(f.y) - 0.17 * (1.0 - f.x * f.x * 11.0);
	float w = fwidth(d) + 0.01;
	float on = (1.0 - smoothstep(-w, w, d)) * step(h.x * 0.6 + h.y * 0.4, many);
	vec3 c = mix(vec3(0.33, 0.19, 0.07), vec3(0.58, 0.43, 0.15), h.z);
	return vec4(c * (0.8 + 0.4 * step(0.0, f.y)), on * (1.0 - smoothstep(0.25, 0.8, w)) * 0.95);
}
void fragment() {
	if (world.y > 0.25 && !IN_SHADOW_PASS) { step_aside((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy); }
	vec2 p = world.xz;
	vec2 q = p / (extent * 2.0) + 0.5;
	vec4 m = texture(mask, q);
	if (abs(p.x) > extent.x || abs(p.y) > extent.y) { m = vec4(0.0); }
	float big = texture(brush, p * 0.021).r;
	float mid = texture(brush, p * 0.09 + 0.3).r;
	float fine = texture(brush, p * 0.37).r;
	vec3 st = texture(stone, p / 4.2).rgb;
	vec3 sl = texture(slab, p.yx / 4.6).rgb;
	float court = smoothstep(0.35, 0.65, m.b + (fine - 0.5) * 0.3);
	float seam = dot(mix(st, sl, court), vec3(0.33));
	vec3 pave = mix(mix(vec3(dot(st, vec3(0.33))), st, 0.35) * vec3(1.02, 1.0, 1.02), mix(vec3(dot(sl, vec3(0.33))), sl, 0.3) * vec3(1.12, 1.09, 1.08), court);
	pave *= mix(0.72, 1.18, big) * mix(0.88, 1.08, fine);
	vec3 dirt = texture(earth, p / 5.0).rgb * vec3(0.50, 0.38, 0.27) * mix(0.75, 1.15, mid);
	vec3 turf = mix(grass_dark, grass_light, clamp(mid * 0.75 + big * 0.4 - 0.1, 0.0, 1.0)) * mix(0.8, 1.15, fine);
	vec3 wild = mix(dirt, turf, smoothstep(0.30, 0.52, mid * 0.6 + big * 0.55));
	// Stones sink into the earth where the paving is worn, joints first.
	float worn = m.r + (seam - 0.42) * 0.9 + (big - 0.5) * 0.55 - m.g * 0.35;
	float k = smoothstep(0.42, 0.56, worn);
	vec3 c = mix(wild, pave, k);
	// Moss creeps out of the joints.
	float creep = smoothstep(0.50, 0.70, mid * 0.5 + big * 0.5 + m.g * 0.25) * (1.0 - smoothstep(0.30, 0.52, seam)) * k;
	c = mix(c, turf * 0.9, creep * 0.85);
	c *= 1.0 - m.g * 0.42;
	// Fallen leaves gather by the walls and in drifts across the turf.
	float gust = texture(brush, p.yx * 0.05 + 0.6).r;
	float many = smoothstep(0.38, 0.72, gust * 0.6 + mid * 0.3 + m.g * 0.25) * mix(0.75, 0.30, k) + m.g * m.g * 0.35;
	for (int i = 0; i < 3; i++) {
		vec4 l = leaves(p * (4.2 + float(i) * 0.9) + float(i) * 17.3, many);
		c = mix(c, l.rgb * mix(0.75, 1.1, fine), l.a * smoothstep(0.55, 0.85, wn.y));  // none on a steep bank
	}
	ALBEDO = mix(moonlit(c), c, k * 0.7);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), mix(texture(stone_n, p / 4.2).rgb, texture(slab_n, p.yx / 4.6).rgb, court), k);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = mix(0.95, 0.72, k * (1.0 - fine * 0.4));
	SPECULAR = 0.3;
}
