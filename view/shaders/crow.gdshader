shader_type spatial;
render_mode cull_disabled;
// A crow drawn as a bent sheet: it circles a point, beats its wings, then glides.
// INSTANCE_CUSTOM: angle, radius, height, speed.
varying float dark;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float t = TIME * (0.10 + c.w * 0.07) + c.x * TAU;
	float r = 7.0 + c.y * 15.0;
	float beat = TIME * (9.0 + c.w * 4.0) + c.x * 40.0;
	float glide = smoothstep(-0.2, 0.5, sin(TIME * 0.7 + c.x * 30.0));
	vec3 v = VERTEX * 1.5;
	v.y += abs(VERTEX.x) * 1.5 * mix(sin(beat) * 0.75, 0.22, glide);
	vec3 ahead = vec3(-sin(t), 0.0, cos(t));
	vec3 side = vec3(cos(t), 0.35, sin(t));
	vec3 at = vec3(cos(t) * r, c.z * 9.0 + sin(t * 3.0 + c.x * 9.0) * 1.2, sin(t) * r);
	VERTEX = at + side * v.x + ahead * v.z + vec3(0.0, v.y, 0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
	dark = 1.0 - abs(v.x) * 0.3;
}

void fragment() {
	ALBEDO = vec3(0.035, 0.035, 0.05) * dark;
	ROUGHNESS = 0.7;
}
