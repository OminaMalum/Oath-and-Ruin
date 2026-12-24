shader_type spatial;
// Old doors out of the floor (tools/blender/doors.py). COLOR.r is painted shade,
// COLOR.g what it is made of (0 oak, 0.5 iron, 1 stone), COLOR.b the light behind the lock.
uniform vec3 hue : source_color = vec3(1.0, 0.76, 0.36);
uniform float heat = 1.0;  // 1 as it breaks the floor, 0 once it stands
uniform sampler2D metal : repeat_enable, filter_linear_mipmap;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
varying vec3 here;
void vertex() { here = VERTEX; }
void fragment() {
	vec2 flat_uv = abs(NORMAL.x) > 0.7 ? here.zy : here.xy;
	float grain = texture(brush, vec2(here.x * 2.6 + here.z, here.y * 0.22)).r;
	float fine = texture(brush, vec2(here.x * 9.0, here.y * 0.6)).r;
	float pits = texture(metal, flat_uv * 0.9).r;
	float iron = 1.0 - smoothstep(0.1, 0.3, abs(COLOR.g - 0.5));
	float stone = smoothstep(0.75, 0.9, COLOR.g);
	vec3 oak = mix(vec3(0.050, 0.034, 0.024), vec3(0.235, 0.150, 0.090), grain * 0.65 + fine * 0.45);
	vec3 plate = mix(vec3(0.085, 0.080, 0.082), vec3(0.30, 0.28, 0.27), pits);
	vec3 rock = mix(vec3(0.28, 0.26, 0.23), vec3(0.52, 0.48, 0.42), pits);
	vec3 c = mix(mix(oak, plate, iron), rock, stone) * mix(0.30, 1.55, COLOR.r);
	ALBEDO = c;
	METALLIC = iron * 0.55;
	ROUGHNESS = mix(0.85, 0.42 + 0.25 * pits, iron);
	SPECULAR = 0.4;
	// The iron comes up hot from the ground and cools from the top.
	float rise = clamp(1.3 - here.y * 0.75, 0.0, 1.0);
	float ember = heat * rise * rise * iron * (0.25 + 0.75 * pits);
	EMISSION = hue * COLOR.b * 3.2 + mix(vec3(0.9, 0.16, 0.03), hue, ember) * ember * 0.7;
}
