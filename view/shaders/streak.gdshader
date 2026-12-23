shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Trails and beams on crossed ribbons. UV.y runs from head (0) to tail (1).
uniform vec4 tint : source_color = vec4(1.0);
uniform float fade = 1.0;
uniform float hot = 1.0;
uniform sampler2D brush : repeat_enable;
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float w = mix(1.0, 0.15, UV.y);
	float body = 1.0 - smoothstep(0.0, w, x);
	float n = texture(brush, vec2(UV.x * 0.4, UV.y * 0.6 - TIME * 2.5)).r;
	float a = body * body * (1.0 - UV.y) * mix(0.6, 1.3, n) * smoothstep(0.0, 0.04, UV.y);
	ALBEDO = mix(tint.rgb, vec3(1.0), pow(body, 6.0) * (1.0 - UV.y) * hot * 0.45) * 1.5;
	// Light the camera stands in thins out, so a blow never blinds the player.
	ALPHA = clamp(a, 0.0, 1.0) * fade * tint.a * smoothstep(1.5, 11.0, -VERTEX.z);
}
