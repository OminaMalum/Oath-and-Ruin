shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "step_aside.gdshaderinc"
#include "night.gdshaderinc"
// Foliage cards. The texture only gives the cut-out; colour comes from the
// season and the light, so one tree mesh makes a whole autumn.
uniform sampler2D cut : source_color, filter_linear_mipmap;
uniform vec3 low : source_color = vec3(0.45, 0.12, 0.04);
uniform vec3 high : source_color = vec3(0.95, 0.52, 0.12);
uniform float use_texture = 0.0;
uniform float sway = 0.12;
uniform float tall = 7.0;
uniform float ball = 0.75;  // how far a crown is lit as one round mass; ivy on a wall is not
varying float h;
varying float r;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	r = fract(sin(dot(root.xz, vec2(12.98, 78.23))) * 43758.5);
	h = clamp(VERTEX.y / tall, 0.0, 1.0);
	float w = sin(TIME * 1.1 + at.x * 0.25 + at.z * 0.2) + 0.5 * sin(TIME * 2.7 + at.x * 1.3 + at.y);
	VERTEX += vec3(w, 0.25 * sin(TIME * 2.1 + at.z), w * 0.6) * sway * h * h;
	NORMAL = normalize(mix(NORMAL, normalize(vec3(VERTEX.x, VERTEX.y - tall * 0.45, VERTEX.z)), ball));
}
void fragment() {
	if (!IN_SHADOW_PASS) {
		if (hero.w > 0.5 && -VERTEX.z < 3.6) { discard; }
		step_aside((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	}
	vec4 t = texture(cut, UV);
	vec3 c = mix(low, high, clamp(h * 0.9 + (r - 0.5) * 0.7 + (NORMAL.y) * 0.1, 0.0, 1.0));
	ALBEDO = moonlit(mix(c, t.rgb, use_texture)) * (1.0 - 0.35 * night);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	BACKLIGHT = ALBEDO * 0.55;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
