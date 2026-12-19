shader_type spatial;
// A rain puddle on a flat quad: an irregular wet patch, mirror-smooth in the middle,
// fading into damp at the edges. Rain ripples break up the reflections.
render_mode blend_mix, depth_draw_opaque, cull_back;

instance uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * noise(p); p *= 2.1; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float n = fbm(UV * 3.5 + seed * 17.0);
	float mask = smoothstep(0.95, 0.55, r + (n - 0.5) * 0.9);
	// Rain rings: a few expanding ripples per second.
	vec2 cell = floor(UV * 6.0);
	vec2 local = fract(UV * 6.0) - 0.5;
	float t = TIME * 1.3 + hash(cell + seed) * 10.0;
	float ring = abs(length(local) - fract(t) * 0.5);
	float ripple = (1.0 - smoothstep(0.0, 0.03, ring)) * (1.0 - fract(t));
	ALBEDO = vec3(0.015, 0.016, 0.02);
	ROUGHNESS = mix(0.35, 0.02, mask) + ripple * 0.25;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ALPHA = mask * 0.88;
	NORMAL_MAP = normalize(vec3(0.5 + local * ripple * 0.6, 1.0)) ;
	NORMAL_MAP_DEPTH = 0.6;
}
