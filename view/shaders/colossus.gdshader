shader_type spatial;
// The Colossus: dark field stone with the pact's light in its seams. The light
// spreads and quickens as it is worn down, so its health can be read off its body.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 light : source_color = vec3(0.5, 0.25, 1.0);
uniform float wound = 0.0;

void fragment() {
	vec2 uv = UV * 0.8;
	vec3 c = pow(texture(stone, uv).rgb, vec3(2.2));  // by hand, so every renderer agrees
	// The mortar is the only warm part of the painting.
	float seam = smoothstep(0.42, 0.55, (c.r - c.b) / max(c.r, 0.01));
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	float worn = texture(brush, UV * 0.6).g;
	ALBEDO = mix(vec3(0.39, 0.36, 0.33) * min(lum, 0.3) * 4.0, vec3(0.05, 0.045, 0.06), seam) * mix(0.7, 1.15, worn);
	NORMAL_MAP = texture(stone_n, uv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = 0.95;
	float beat = 0.75 + 0.25 * sin(TIME * mix(1.6, 7.0, wound) + UV.y * 5.0);
	float reach = smoothstep(0.62 - wound * 0.5, 0.85 - wound * 0.35, texture(brush, UV * 0.23 + 0.3).g + 0.12 * sin(TIME * 0.7 + UV.x * 3.0));
	// Light only escapes along the rim of each stone, as a thin bright vein.
	vec3 soft = pow(textureLod(stone, uv, 4.6).rgb, vec3(2.2));
	float edge = smoothstep(0.40, 0.58, (soft.r - soft.b) / max(soft.r, 0.01));
	float vein = smoothstep(0.15, 0.9, 1.0 - abs(2.0 * edge - 1.0));
	EMISSION = light * (vein + seam * 0.12) * mix(0.05, 1.0, reach) * beat * mix(1.2, 2.6, wound);
	RIM = 0.1;
}
