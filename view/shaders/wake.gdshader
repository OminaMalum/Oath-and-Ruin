shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The sheet of light a dash leaves behind. UV.x runs from the body (0) to the
// start of the dash (1), UV.y from the feet to the head.
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
uniform sampler2D brush : repeat_enable;
void fragment() {
	float lines = texture(brush, vec2(UV.x * 0.5 - TIME * 1.5, UV.y * 1.3)).r;
	float fine = texture(brush, vec2(UV.x * 0.8 - TIME * 2.5, UV.y * 3.7)).r;
	float across = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
	float a = smoothstep(0.35 + UV.x * 0.5, 0.95, lines * 0.7 + fine * 0.5 + 0.15) * across * (1.0 - UV.x) * 0.5;
	ALBEDO = mix(tint.rgb * tint.rgb, tint.rgb, smoothstep(0.4, 1.0, a)) * 1.1;
	ALPHA = clamp(a * fade * tint.a, 0.0, 1.0);
}
