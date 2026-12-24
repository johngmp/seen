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
	vec2 fw = fwidth(g);
	float far = smoothstep(0.25, 0.7, max(fw.x, fw.y));
	// Window opening, with a mullion splitting some windows in two.
	float win = step(0.16, f.x) * step(f.x, 0.88) * step(0.24, f.y) * step(f.y, 0.82) * facing;
	float split = step(0.5, h21(id.yx * 0.37 + 2.0));
	float mull = split * (1.0 - step(0.012, abs(f.x - 0.52))) + (1.0 - step(0.01, abs(f.y - 0.66))) * step(0.7, h21(id * 0.9));
	win *= 1.0 - mull * (1.0 - far);
	win = mix(win, 0.39 * facing, far);
	float r = h21(id + floor(wnorm.xz * 7.0));
	float lit = step(1.0 - lit_fraction, r);
	float floor_on = step(0.25, h21(vec2(id.y, 3.0 + floor(u / 40.0))));
	lit *= floor_on;
	lit = mix(lit, lit_fraction * 0.75, far);
	vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.75, 0.85, 1.0), step(0.6, h21(id * 1.7)));
	// Room depth: the view ray, projected onto the face, shifts where the ceiling light and the back
	// wall fall inside the window, so lit rooms look like rooms and not stickers.
	vec3 view = normalize(wpos - CAMERA_POSITION_WORLD);
	float vh = abs(wnorm.x) > 0.5 ? view.z * sign(wnorm.x) : -view.x * sign(wnorm.z);
	vec2 par = vec2(vh, view.y) / max(abs(dot(view, wnorm)), 0.2) * 0.25;
	vec2 inner = (f - vec2(0.52, 0.53)) + par;
	float ceiling_glow = exp(-dot(inner - vec2(0.0, 0.22), inner - vec2(0.0, 0.22)) * 14.0);
	float floor_dark = smoothstep(-0.05, -0.3, inner.y);
	float room = (0.35 + 0.9 * ceiling_glow) * (1.0 - 0.6 * floor_dark);
	// Blinds drawn part-way in some windows; a few rooms lit only by a television.
	float blind = step(0.55, h21(id * 2.3)) * step(f.y, 0.35 + 0.4 * h21(id * 5.7));
	float blind_lines = 0.7 + 0.3 * step(0.5, fract(f.y * 30.0));
	float flick = 0.75 + 0.25 * h21(id * 3.1);
	room = mix(room, 0.45 * blind_lines, blind * (1.0 - far));
	float tv = step(0.93, h21(id * 4.9));
	vec3 tv_col = vec3(0.45, 0.6, 1.0) * (0.55 + 0.45 * sin(TIME * (3.0 + 7.0 * h21(id)) + r * 30.0));
	warm = mix(warm, tv_col, tv);
	room = mix(room, 1.0, far);
	// Facade: slab edges between floors and piers between bays, slightly lighter than the wall.
	float band = (1.0 - step(0.07, abs(f.y - 0.06))) * (1.0 - far);
	float pier = (1.0 - step(0.05, abs(f.x - 0.02))) * step(0.5, h21(vec2(floor(u / 30.0), 9.0))) * (1.0 - far);
	vec3 face = facade * (1.0 + 0.6 * max(band, pier)) * (0.85 + 0.3 * h21(floor(vec2(u, wpos.y) / 7.0)));
	vec3 glass = vec3(0.012, 0.014, 0.02);
	ALBEDO = mix(face, glass, win);
	ROUGHNESS = mix(0.9, 0.12, win);
	METALLIC = 0.0;
	SPECULAR = mix(0.3, 0.6, win);
	EMISSION = warm * lit * win * flick * room * 1.15 * mix(1.0, 0.6, far);
}
