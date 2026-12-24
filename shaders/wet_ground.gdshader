shader_type spatial;
// Asphalt or paving in the rain: darkened by water, glossy, with puddles collecting in the low
// spots (mirror-smooth, flattened normals) and rain ripples breaking every surface up.
// Textures are mapped from world XZ so slabs line up.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale = 0.22;
uniform vec4 tint : source_color = vec4(1.0);
uniform float wetness = 0.85;
uniform float puddle_amount = 0.3;
uniform float ripple_strength = 1.0;
uniform float seed = 0.0;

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
	for (int k = 0; k < 4; k++) { v += a * noise(p); p *= 2.07; a *= 0.5; }
	return v;
}

// Expanding rings from raindrops: two offset grids of drops, each landing at its own time.
vec2 ripples(vec2 p, float t) {
	vec2 acc = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p + float(k) * vec2(0.37, 0.71);
		vec2 c = floor(q);
		vec2 f = fract(q) - 0.5;
		float h = hash(c + float(k) * 13.1 + seed);
		vec2 off = vec2(hash(c + 1.7), hash(c + 3.1)) - 0.5;
		vec2 d = f - off * 0.6;
		float ph = fract(t * 1.3 + h);
		float r = length(d);
		float ring = r - ph * 0.42;
		float w = exp(-ring * ring * 1400.0) * (1.0 - ph) * (1.0 - ph);
		acc += d / (r + 1e-4) * w;
	}
	return acc;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * scale;
	vec3 alb = texture(albedo_tex, uv).rgb * tint.rgb;
	vec3 arm = texture(arm_tex, uv).rgb;
	vec3 nrm = texture(normal_tex, uv).rgb;
	// Water gathers where the surface is low (the texture's occlusion) and in broad dips.
	float n = fbm(wpos.xz * 0.28 + seed * 3.0);
	float low = (1.0 - arm.r) * 0.35;
	float puddle = smoothstep(1.0 - puddle_amount - 0.04, 1.0 - puddle_amount + 0.04, n + low);
	// Damp streaks between puddles: water lies thicker in some places than others.
	float damp = clamp(wetness * (0.75 + 0.5 * fbm(wpos.xz * 1.3 + 7.0)), 0.0, 1.0);
	alb *= mix(1.0, 0.42, damp);
	alb = mix(alb, vec3(0.012, 0.013, 0.016), puddle * 0.85);
	float rough = mix(arm.g, arm.g * 0.32, damp);
	rough = mix(rough, 0.02, puddle);
	vec2 rip = ripples(wpos.xz * 2.4, TIME) * ripple_strength;
	nrm = mix(nrm, vec3(0.5, 0.5, 1.0), puddle * 0.92);
	nrm.xy += rip * mix(0.12, 0.45, puddle);
	ALBEDO = alb;
	ROUGHNESS = clamp(rough + length(rip) * 0.15, 0.02, 1.0);
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.75, max(puddle, damp * 0.6));
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = 1.0;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.3;
}
