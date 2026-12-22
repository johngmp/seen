shader_type canvas_item;
// A door viewer: a square rectilinear still (wide fov) bent into a fisheye circle, a dark vignette
// and a little colour fringing at the rim. `cover` lays something dark and soft over the glass
// outside (a hand, a face, cloth); `offset` slides it away (UV units).

uniform float src_half_fov = 59.0; // the still's half field of view, degrees
uniform float cover = 0.0;
uniform vec2 offset = vec2(0.0);
uniform float brightness = 1.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Equidistant fisheye: a point `r` out from the centre (1 = the rim) shows the direction at angle
// r * half_fov, which the rectilinear still has at tan(angle) / tan(half_fov).
vec2 lens_uv(vec2 dir, float r, float k) {
	float half_fov = radians(src_half_fov);
	float rs = tan(r * half_fov) / tan(half_fov);
	return 0.5 + dir * rs * k;
}

void fragment() {
	vec2 d = (UV - 0.5) * 2.0; // -1..1 across the square
	float r = length(d) / 0.92;
	vec3 c = vec3(0.0);
	if (r < 1.0) {
		vec2 dir = r > 0.0001 ? d / length(d) : vec2(0.0);
		float ca = 0.012 * r * r; // a touch of lateral colour at the rim
		c.r = texture(TEXTURE, lens_uv(dir, r, 0.5 + ca)).r;
		c.g = texture(TEXTURE, lens_uv(dir, r, 0.5)).g;
		c.b = texture(TEXTURE, lens_uv(dir, r, 0.5 - ca)).b;
	}
	c *= brightness;
	// Glass: slightly milky and warm, darker towards the rim.
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.15) * vec3(1.03, 1.0, 0.94);
	c *= smoothstep(1.0, 0.55, r) * 0.85 + 0.15 * smoothstep(1.0, 0.9, r);
	c += (h(UV * 512.0 + fract(TIME) * 37.0) - 0.5) * 0.025;
	// Something pressed to the outside of the lens: no shape, just near-black with a warm bleed
	// where light gets round its edge.
	if (cover > 0.0) {
		vec2 q = d - offset * 2.0;
		float n = vnoise(q * 3.0 + TIME * 0.4) * 0.5 + vnoise(q * 9.0) * 0.25;
		float body = smoothstep(1.35 + n * 0.3, 0.9 + n * 0.2, length(q * vec2(0.9, 1.05)));
		vec3 skin = vec3(0.09, 0.035, 0.025) * (0.6 + n);
		c = mix(c, skin * 0.25, body * cover);
		c += vec3(0.16, 0.05, 0.03) * cover * body * smoothstep(0.55, 1.0, r) * (0.4 + n);
	}
	// The round window of the viewer, and nothing outside it.
	float mask = smoothstep(1.0, 0.965, r);
	COLOR = vec4(max(c, vec3(0.0)) * mask, 1.0);
}
