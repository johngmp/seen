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
	float r = h21(id + floor(wnorm.xz * 7.0));
	float lit = step(1.0 - lit_fraction, r);
	// Some floors are dark in big blocks (closed offices).
	float floor_on = step(0.25, h21(vec2(id.y, 3.0 + floor(u / 40.0))));
	lit *= floor_on;
	vec3 warm = mix(vec3(1.0, 0.72, 0.42), vec3(0.75, 0.85, 1.0), step(0.6, h21(id * 1.7)));
	float flick = 0.75 + 0.25 * h21(id * 3.1);
	vec3 glass = vec3(0.012, 0.014, 0.02);
	ALBEDO = mix(facade, glass, win);
	ROUGHNESS = mix(0.9, 0.15, win);
	METALLIC = 0.0;
	EMISSION = warm * lit * win * flick * 1.1;
}
