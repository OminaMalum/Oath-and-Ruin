shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
uniform sampler2D brush : repeat_enable;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float n = texture(brush, UV * vec2(3.0, 1.5) + vec2(TIME * 0.08, -TIME * 0.12)).r;
	ALBEDO = tint.rgb * 1.6;
	ALPHA = clamp(f * (0.55 + n) * fade * tint.a, 0.0, 1.0);
}
