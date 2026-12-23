shader_type spatial;
// The Colossus: great blocks of weathered stone, kept plain so its shape is what
// is read. As it is worn down the pact splits the blocks open from inside.

uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 light : source_color = vec3(0.5, 0.25, 1.0);
uniform float wound = 0.0;
varying vec3 up;

void vertex() {
	up = (MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float broad = texture(brush, UV * 0.22).g;
	float fine = texture(brush, UV * 1.1 + 0.4).g;
	// Tops are bleached by the sky, undersides are dark: every block has a lid.
	float lid = smoothstep(-0.7, 0.9, normalize(up).y);
	vec3 c = mix(vec3(0.17, 0.155, 0.165), vec3(0.47, 0.44, 0.39), lid);
	c *= mix(0.72, 1.12, broad) * mix(0.88, 1.06, fine);
	NORMAL_MAP = texture(stone_n, UV * 0.55).rgb;
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = 0.95;
	// Cracks open along the turn of the brush, few at first.
	float n = texture(brush, UV * 0.33 + 0.17).g;
	float width = mix(0.004, 0.024, wound);
	float crack = 1.0 - smoothstep(width * 0.5, width + 0.004, abs(n - 0.42));
	crack *= step(0.02, wound);
	float beat = 0.75 + 0.25 * sin(TIME * mix(1.6, 7.0, wound) + UV.y * 5.0);
	ALBEDO = mix(c, vec3(0.02), crack);
	EMISSION = light * crack * beat * mix(1.2, 2.8, wound);
	RIM = 0.15;
}
