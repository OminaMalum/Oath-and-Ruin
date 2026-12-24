// Everything built steps aside when it stands between the eye and the champion.
// A wall, a column or an arch goes as a whole piece, never dotted or cut in half.
// What hangs or grows on a wall the eye has
// backed into goes with it.
global uniform vec4 hero;  // the champion's chest; w is 0 when nothing should open,
                           // and climbs past 1 as the eye sinks into a wall

void step_aside(vec3 at, vec3 eye) {
	vec3 to = hero.xyz - eye;
	float reach = length(to);
	vec3 way = to / max(reach, 0.01);
	float along = dot(at - eye, way);
	float side = length(at - eye - way * along);
	float wide = max(hero.w - 1.0, 0.0) * 80.0;
	float open = mix(0.35, 1.15, clamp(along / max(reach, 0.01), 0.0, 1.0)) + wide;
	if (along < reach - 0.7 && side < open * min(hero.w, 1.0)) { discard; }
}

// Stone right at the lens thins away, so a wall you back along never fills half
// the view, and the rest of it stays where it is.
void clear_lens(vec3 view_at, vec2 pixel) {
	float grain = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	if (hero.w > 0.5 && smoothstep(1.5, 2.6, length(view_at)) <= grain) { discard; }
}

// Does the line from `a` along `d` pass through the box, and under `top`?
bool _through(vec2 a, vec2 d, float middle, vec2 h, float y, float dy, float top) {
	vec2 p = (vec2(middle, 0.0) - h - a) / d;
	vec2 q = (vec2(middle, 0.0) + h - a) / d;
	vec2 lo = min(p, q);
	vec2 hi = max(p, q);
	float from = max(max(lo.x, lo.y), 0.0);
	float till = min(min(hi.x, hi.y), 1.0);
	return from < till && min(y + dy * from, y + dy * till) < top;
}

// 1 when the line from the eye to the champion runs through this whole piece.
// `box` holds half its width, half its depth, its height, and 1 plus half the
// width of the gate in it; a last number of 0 means this is no such piece.
float whole_piece(mat4 model, vec3 eye, vec4 box) {
	if (box.w < 0.5 || hero.w < 0.5) { return 0.0; }
	vec3 to = hero.xyz - eye;
	float reach = length(to);
	to *= max(reach - 0.6, 0.0) / max(reach, 0.01);
	vec3 off = eye - model[3].xyz;
	vec2 size = vec2(dot(model[0].xyz, model[0].xyz), dot(model[2].xyz, model[2].xyz));
	vec2 a = vec2(dot(off, model[0].xyz), dot(off, model[2].xyz)) / size;
	vec2 d = vec2(dot(to, model[0].xyz), dot(to, model[2].xyz)) / size + vec2(0.0001);
	float gate = box.w - 1.0;
	// Posts are stretched to height, so the box is measured as it stands.
	box.z *= length(model[1].xyz);
	// A post or a column right beside the lens is only a dark slab: it goes too.
	if (off.y < box.z && (gate > 0.1 || box.x < 1.5)) {
		vec2 mid = gate > 0.1 ? vec2((box.x + gate) * 0.5, 0.0) : vec2(0.0);
		vec2 h = (gate > 0.1 ? vec2((box.x - gate) * 0.5, box.y) : box.xy) + vec2(1.1);
		if (all(lessThan(abs(vec2(abs(a.x), a.y) - mid), h))) { return 1.0; }
	}
	// A wall is built behind its own line, not to both sides of it.
	if (gate < 0.1 && box.x > 1.5) { a.y += box.y * 0.5; box.y *= 0.5; }
	// With the lens all but touching it, a wall is a black slab over half the view.
	if (gate < 0.1 && off.y < box.z && all(lessThan(abs(a), box.xy + vec2(0.45)))) { return 1.0; }
	// Only stone that is truly in between goes. A champion with a shoulder against
	// a wall, seen from along it, must not make the wall vanish.
	if (gate < 0.1) {
		return _through(a, d, 0.0, box.xy + vec2(0.4, -0.08), off.y, to.y, box.z) ? 1.0 : 0.0;
	}
	vec2 post = vec2((box.x - gate) * 0.5 + 0.3, box.y - 0.12);
	float middle = (box.x + gate) * 0.5;
	return _through(a, d, middle, post, off.y, to.y, box.z) || _through(a, d, -middle, post, off.y, to.y, box.z) ? 1.0 : 0.0;
}
