shader_type spatial;
render_mode cull_disabled;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying float h;
varying vec3 root;
void vertex() {
	root = MODEL_MATRIX[3].xyz;
	h = clamp(VERTEX.y / 1.2, 0.0, 1.0);
	float w = sin(TIME * 1.6 + root.x * 0.35 + root.z * 0.3) + 0.4 * sin(TIME * 3.7 + root.x * 2.0);
	VERTEX.xz += vec2(w, w * 0.5) * 0.10 * h * h;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.8));
}
void fragment() {
	float n = texture(brush, root.xz * 0.05).r;
	vec3 tip = mix(vec3(0.40, 0.40, 0.14), vec3(0.60, 0.42, 0.14), smoothstep(0.35, 0.75, n));
	ALBEDO = mix(vec3(0.15, 0.17, 0.06), tip, h * 0.9 + 0.1);
	BACKLIGHT = ALBEDO * 0.5;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
