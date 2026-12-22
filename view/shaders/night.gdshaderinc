// Moonlight takes the colour out of leaves and grass before it takes the shape.
global uniform float night;  // 0 by day, 1 at night

vec3 moonlit(vec3 c) {
	float grey = dot(c, vec3(0.35, 0.55, 0.10));
	return mix(c, vec3(0.62, 0.78, 0.95) * grey, 0.55 * night) * (1.0 - 0.28 * night);
}
