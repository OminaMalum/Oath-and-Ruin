shader_type spatial;
render_mode cull_disabled;
#include "step_aside.gdshaderinc"
// Hanging cloth with the broken seal of the Pact, cut to a swallowtail.
uniform vec3 dye : source_color = vec3(0.03, 0.27, 0.30);
uniform vec3 thread : source_color = vec3(0.80, 0.60, 0.26);
uniform sampler2D brush : repeat_enable;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = 1.0 - UV.y;
	float w = sin(TIME * 1.7 + UV.y * 5.0 + at.x + at.z) * 0.6 + sin(TIME * 2.9 + UV.x * 4.0 + at.z) * 0.3;
	VERTEX.z += w * 0.16 * UV.y;
	NORMAL = normalize(NORMAL + vec3(0.0, cos(TIME * 1.7 + UV.y * 5.0 + at.x + at.z) * 0.35 * UV.y, 0.0));
}
void fragment() {
	if (!IN_SHADOW_PASS) { step_aside((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD, FRAGCOORD.xy); }
	vec2 p = (UV - vec2(0.5, 0.36)) * vec2(1.0, 3.0);
	float ring = abs(length(p) - 0.30) - 0.028;
	float gap = atan(p.x, -p.y);
	if (abs(gap - 0.55) < 0.32) { ring = 1.0; }
	float dia = abs(p.x) * 1.9 + abs(p.y) - 0.21;
	float hem = min(min(UV.x, 1.0 - UV.x) - 0.045, 1.0);
	float line = abs(hem - 0.03) - 0.012;
	float gold = 1.0 - smoothstep(0.0, 0.015, min(min(ring, dia), line));
	if (UV.y > 0.86 + 0.12 * abs(UV.x - 0.5) * 2.0) { discard; }
	float n = texture(brush, UV * vec2(1.0, 2.0)).r;
	vec3 c = mix(dye * mix(0.75, 1.15, n) * mix(1.1, 0.75, UV.y), thread, gold);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.5, gold);
	METALLIC = gold * 0.5;
	BACKLIGHT = dye * 0.4;
}
