shader_type spatial;
// Shards and thorns from the ground: flat cut faces, dark root, bright tip.
uniform vec3 hue : source_color = vec3(0.4, 0.2, 0.7);
uniform float glow = 0.0;
varying float up;

void vertex() {
	up = VERTEX.y + 0.5;
}

void fragment() {
	// Thins out by the lens, so a thicket never hides the one standing in it.
	float dot4 = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	if (smoothstep(2.5, 6.0, -VERTEX.z) < dot4) { discard; }
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = face * sign(dot(face, VIEW));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = hue * mix(0.25, 1.15, up);
	ROUGHNESS = mix(0.85, 0.25, glow);
	EMISSION = hue * glow * (smoothstep(0.35, 1.0, up) * 1.4 + rim * 0.9);
}
