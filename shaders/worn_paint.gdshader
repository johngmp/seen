shader_type spatial;
// Road markings worn by traffic: patchy, cracked where the asphalt shows through, dirty, wet.
render_mode blend_mix, depth_draw_opaque;

uniform vec4 paint : source_color = vec4(0.82, 0.82, 0.78, 1.0);
uniform float wear = 0.3;

varying vec3 wpos;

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
	for (int k = 0; k < 5; k++) { v += a * noise(p); p *= 2.1; a *= 0.5; }
	return v;
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	// Broad worn patches with a crumbly edge; most of the paint is still there.
	float n = fbm(wpos.xz * 1.4) * 0.75 + fbm(wpos.xz * 11.0) * 0.25;
	// Tyre tracks wear two bands along the lane harder than the rest.
	float tracks = smoothstep(0.6, 0.0, abs(fract(wpos.z / 3.4) - 0.5) * 4.0 - 0.6);
	float keep = smoothstep(wear + tracks * 0.1, wear + tracks * 0.1 + 0.05, n);
	float grit = fbm(wpos.xz * 22.0);
	vec3 c = paint.rgb * mix(0.55, 1.0, grit) * mix(0.6, 1.0, fbm(wpos.xz * 0.8));
	ALBEDO = c * 0.6;
	ALPHA = keep * 0.92;
	ROUGHNESS = 0.32;
	SPECULAR = 0.6;
}
