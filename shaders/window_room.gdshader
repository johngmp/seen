shader_type spatial;
// A lit (or dark) room seen through a window, faked with interior mapping: the view ray is traced
// into a box behind the glass, so walls, floor and ceiling shift with parallax as you walk past.
// Curtains or blinds hang in front, the glass reflects the street, and a few rooms flicker with a
// television. Put it on a thin box whose +Z face is the glass; size is the box's x and y.

instance uniform float seed = 0.0;
instance uniform float lit = 0.0;      // 0 dark, 1 lamp-lit, 2 television only
uniform vec2 size = vec2(2.4, 2.2);
uniform float depth = 1.4;              // room depth, in window widths
uniform float energy = 1.0;

varying vec3 opos;
varying vec3 ocam;

float h(float n) { return fract(sin(n * 91.345 + seed * 47.13) * 43758.5453); }

void vertex() {
	opos = VERTEX;
	ocam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 o = vec3(opos.x / size.x + 0.5, opos.y / size.y + 0.5, 0.0);
	vec3 d = normalize(opos - ocam);
	d = vec3(d.x / size.x, d.y / size.y, d.z / size.x);
	d.z = min(d.z, -1e-3);
	float tx = d.x > 0.0 ? (1.0 - o.x) / d.x : -o.x / d.x;
	float ty = d.y > 0.0 ? (1.0 - o.y) / d.y : -o.y / d.y;
	float tz = -depth / d.z;
	float t = min(tx, min(ty, tz));
	vec3 p = o + d * t;
	// Surfaces: back wall, side walls, floor, ceiling.
	vec3 wall = mix(vec3(0.75, 0.66, 0.55), vec3(0.62, 0.68, 0.72), step(0.6, h(1.0)));
	wall = mix(wall, vec3(0.45, 0.32, 0.26), step(0.85, h(2.0)));
	vec3 col;
	if (t == tz) {
		col = wall;
		// a picture or a shelf, and a sofa against the back wall
		vec2 b = p.xy;
		float pic = step(abs(b.x - (0.3 + h(3.0) * 0.4)), 0.09) * step(abs(b.y - 0.62), 0.08);
		col = mix(col, vec3(0.2, 0.17, 0.15), pic * step(0.4, h(4.0)));
		float sofa = step(abs(b.x - 0.5), 0.3 + h(5.0) * 0.1) * step(b.y, 0.2);
		col = mix(col, vec3(0.16, 0.14, 0.13) * (0.7 + h(6.0)), sofa);
	} else if (t == ty) {
		col = d.y < 0.0 ? mix(vec3(0.32, 0.22, 0.15), vec3(0.4, 0.38, 0.36), step(0.5, h(7.0))) : vec3(0.82, 0.8, 0.76);
	} else {
		col = wall * 0.85;
		float shelf = step(abs(-p.z - depth * 0.5), 0.25) * step(p.y, 0.55) * step(0.5, h(8.0));
		col = mix(col, vec3(0.22, 0.16, 0.12), shelf);
	}
	// The lamp: a warm pool around a point near the ceiling, falling off into the corners.
	vec3 lamp = vec3(0.3 + h(9.0) * 0.4, 0.9, -depth * (0.35 + h(10.0) * 0.3));
	float fall = 1.0 / (1.0 + 7.0 * dot(p - lamp, p - lamp));
	vec3 warm = mix(vec3(1.0, 0.74, 0.46), vec3(1.0, 0.88, 0.72), h(11.0));
	vec3 light = warm * (0.12 + 1.1 * fall);
	float tv_flick = 0.55 + 0.45 * sin(TIME * (2.5 + 6.0 * h(12.0))) * sin(TIME * 1.7 + h(13.0) * 9.0);
	vec3 tv = vec3(0.35, 0.5, 1.0) * (0.15 + 0.5 * (1.0 / (1.0 + 10.0 * dot(p.xz - vec2(0.5, -depth * 0.2), p.xz - vec2(0.5, -depth * 0.2))))) * tv_flick;
	vec3 room = col * (lit > 1.5 ? tv : (lit > 0.5 ? light : vec3(0.004, 0.005, 0.007)));
	// Someone lives here: now and then a figure crosses the room, between the lamp and the window.
	float who = 0.0;
	float px = 9.0;
	if (lit > 0.5 && lit < 1.5 && h(20.0) < 0.35) {
		float phase = fract(TIME / 40.0 + h(21.0));
		float dir = h(22.0) < 0.5 ? 1.0 : -1.0;
		px = 0.5 + dir * (phase * 10.0 - 0.8); // ~6 s to cross, then gone for the rest of the cycle
		float zs = -depth * 0.55;
		float ts = zs / d.z;
		if (ts < t) {
			vec2 q = (o + d * ts).xy;
			float bob = abs(sin(TIME * 5.5)) * 0.008;
			vec2 bq = (q - vec2(px, 0.42 + bob)) / vec2(0.085, 0.3);
			float body = 1.0 - smoothstep(0.85, 1.0, length(bq));
			float head = 1.0 - smoothstep(0.04, 0.05, length(q - vec2(px, 0.79 + bob)));
			who = max(body, head);
			room = mix(room, room * 0.08, who);
		}
	}
	// Curtains at the sides (lit from behind they glow) or half-drawn blinds.
	vec2 g = vec2(opos.x / size.x + 0.5, opos.y / size.y + 0.5);
	// The figure's shadow on the blind or curtain, soft and larger (it is further from the lamp).
	float shade = 0.0;
	if (px < 5.0) {
		vec2 sq = (g - vec2(px, 0.45)) / vec2(0.13, 0.38);
		shade = (1.0 - smoothstep(0.6, 1.1, length(sq))) + (1.0 - smoothstep(0.03, 0.09, length(g - vec2(px, 0.86))));
		shade = clamp(shade, 0.0, 1.0) * 0.7;
	}
	float kind = h(14.0);
	vec3 drape_col = mix(vec3(0.85, 0.75, 0.6), vec3(0.55, 0.2, 0.15), step(0.7, h(15.0)));
	if (kind < 0.5) {
		float l = 0.12 + h(16.0) * 0.2;
		float r = 0.88 - h(17.0) * 0.2;
		float curtain = step(g.x, l) + step(r, g.x);
		float folds = 0.75 + 0.25 * sin(g.x * 90.0 + h(18.0) * 6.0);
		vec3 c = drape_col * folds * (lit > 0.5 ? warm * 0.55 : vec3(0.006)) * (1.0 - shade);
		room = mix(room, c, clamp(curtain, 0.0, 1.0));
	} else if (kind < 0.8) {
		float drawn = 0.3 + h(19.0) * 0.6;
		float blind = step(1.0 - drawn, g.y) * (0.6 + 0.4 * step(0.5, fract(g.y * 26.0)));
		vec3 c = vec3(0.8, 0.78, 0.72) * (lit > 0.5 ? warm * 0.5 : vec3(0.006)) * (1.0 - shade);
		room = mix(room, c, blind);
	}
	ALBEDO = vec3(0.01, 0.011, 0.014);
	EMISSION = room * energy;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.55;
}
