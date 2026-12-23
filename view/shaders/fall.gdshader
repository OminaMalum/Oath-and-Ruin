shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
#include "night.gdshaderinc"
// Water that falls from the broken aqueduct: long streaks, foam at both ends.
uniform sampler2D brush : repeat_enable;
uniform vec3 deep : source_color = vec3(0.10, 0.42, 0.42);
uniform vec3 foam : source_color = vec3(0.80, 0.95, 0.92);

void fragment() {
	float v = UV.y;
	// It gathers speed, so the streaks stretch on the way down.
	float run = pow(v, 0.7) * 1.1 - TIME * 0.85;
	float a = texture(brush, vec2(UV.x * 1.6, run * 0.35)).r;
	float b = texture(brush, vec2(UV.x * 4.3 + 0.3, run * 0.7)).r;
	float n = a * 0.6 + b * 0.4;
	float edge = smoothstep(0.0, 0.16, UV.x + (n - 0.5) * 0.16) * smoothstep(0.0, 0.16, 1.0 - UV.x + (n - 0.5) * 0.16);
	float white = smoothstep(0.52, 0.80, n + smoothstep(0.75, 1.0, v) * 0.5 + (1.0 - smoothstep(0.0, 0.08, v)) * 0.3);
	vec3 c = mix(deep, foam, white);
	ALBEDO = moonlit(c);
	EMISSION = c * 0.22;
	ROUGHNESS = 0.35;
	ALPHA = edge * mix(0.62, 0.95, white) * smoothstep(0.0, 0.02, v);
}
