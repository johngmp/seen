shader_type spatial;
// Distant office/apartment towers at night: a dark facade with a grid of windows, some lit.
// Window layout comes from world position so every building differs without textures.

uniform vec2 cell = vec2(3.2, 3.6);       // window spacing (m): horizontal, vertical
uniform float lit_fraction = 0.22;
uniform vec3 facade = vec3(0.025, 0.027, 0.032);
uniform float seed = 0.0;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Horizontal coordinate along the face.
	float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
	vec2 g = vec2(u, wpos.y) / cell;
	vec2 id = floor(g);
	vec2 f = fract(g);
	float facing = abs(wnorm.y) < 0.5 ? 1.0 : 0.0;
	float win = step(0.18, f.x) * step(f.x, 0.86) * step(0.22, f.y) * step(f.y, 0.8) * facing;
	// Far away, a window is smaller than a pixel and the grid shimmers. Fade to the average
	// look of a facade as the cells shrink on screen.
	vec2 fw = fwidth(g);
	float far = smoothstep(0.25, 0.7, max(fw.x, fw.y));
	win = mix(win, 0.39 * facing, far);
	float r = h21(id + floor(wnorm.xz * 7.0));
	float lit = step(1.0 - lit_fraction, r);
	// Some floors are dark in big blocks (closed offices).
	float floor_on = step(0.25, h21(vec2(id.y, 3.0 + floor(u / 40.0))));
	lit *= floor_on;
	lit = mix(lit, lit_fraction * 0.75, far);
	vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.75, 0.85, 1.0), step(0.6, h21(id * 1.7)));
	float flick = 0.75 + 0.25 * h21(id * 3.1);
	// Blinds drawn part-way in some windows; a few rooms lit only by a television.
	float blind = step(0.55, h21(id * 2.3)) * step(f.y, 0.35 + 0.4 * h21(id * 5.7));
	flick *= mix(1.0, 0.35, blind * (1.0 - far));
	float tv = step(0.93, h21(id * 4.9));
	vec3 tv_col = vec3(0.45, 0.6, 1.0) * (0.55 + 0.45 * sin(TIME * (3.0 + 7.0 * h21(id)) + r * 30.0));
	warm = mix(warm, tv_col, tv);
	vec3 glass = vec3(0.012, 0.014, 0.02);
	ALBEDO = mix(facade, glass, win);
	ROUGHNESS = mix(0.9, 0.15, win);
	METALLIC = 0.0;
	EMISSION = warm * lit * win * flick * 1.1 * mix(1.0, 0.6, far);
}
