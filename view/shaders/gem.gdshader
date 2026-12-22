shader_type spatial;
render_mode cull_back;
#include "step_aside.gdshaderinc"
// Cut stone with light moving inside it. Facets facing the eye show the deep
// colour, edges catch the light. It dims up close so it never whites out the view.
uniform vec3 hue : source_color = vec3(0.25, 0.95, 0.9);
uniform float power = 1.0;
varying vec3 world;
varying vec3 facet;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facet = NORMAL;
}

vec3 scatter(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Distance to the nearest and second nearest seed, and a shade for the shard.
vec3 shards(vec3 p) {
	vec3 base = floor(p - 0.5);
	vec3 best = vec3(9.0, 9.0, 0.0);
	for (int i = 0; i < 8; i++) {
		vec3 cell = base + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		vec3 h = scatter(cell);
		float d = length(cell + 0.2 + 0.6 * h - p);
		if (d < best.x) { best = vec3(d, best.x, h.x); } else if (d < best.y) { best.y = d; }
	}
	return best;
}

void fragment() {
	if (!IN_SHADOW_PASS) { step_aside((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy); }
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float cut = 0.5 + 0.5 * sin(dot(facet, vec3(7.0, 3.0, 5.0)));
	float vein = sin(world.y * 2.6 - TIME * 1.1 + sin(world.x * 3.1 + TIME * 0.6) * 1.3 + sin(world.z * 2.7) * 1.3);
	vein = smoothstep(0.35, 1.0, vein);
	float near = mix(0.35, 1.0, smoothstep(2.5, 14.0, length(VERTEX)));
	// Up close the stone shows its shards, with light in the seams between them.
	vec3 shard = shards(world * 1.9);
	float seam = smoothstep(0.10, 0.02, shard.y - shard.x);
	cut = clamp(cut * 0.5 + shard.z * 0.75 - 0.1, 0.0, 1.0);
	ALBEDO = hue * hue * mix(0.10, 0.5, cut);
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	EMISSION = hue * hue * (0.35 + 0.45 * cut + 0.9 * vein + 0.8 * edge * edge + 0.7 * seam) * power * near;
}
