shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The air a weapon has just cut. UV.x is age, UV.y runs from the grip to the tip.
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D brush : repeat_enable;
void fragment() {
	float age = UV.x;
	// Full width at the blade, then it closes on the line the tip drew.
	float low = mix(0.10, 0.96, pow(clamp(age, 0.0, 1.0), 0.45));
	float across = smoothstep(low, low + 0.30, UV.y);
	float streaks = texture(brush, vec2(age * 0.25, UV.y * 2.3)).r;
	float fine = texture(brush, vec2(age * 0.5 + 0.3, UV.y * 6.1)).r;
	float torn = smoothstep(0.25 + age * 0.35, 0.85, streaks * 0.7 + fine * 0.5);
	float rim = smoothstep(0.90, 0.985, UV.y) * (1.0 - smoothstep(0.985, 1.0, UV.y));
	float a = (across * torn * 0.62 + rim * 0.5) * pow(1.0 - age, 1.6) * COLOR.a;
	ALBEDO = mix(tint.rgb * tint.rgb, vec3(1.0), rim * 0.4) * (1.1 + rim * 0.7);
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
