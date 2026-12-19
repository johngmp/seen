shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;
// Window glass with rain: running streaks and beaded drops that refract what's behind.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.55, 0.62, 0.7, 0.06);
uniform float drop_scale = 7.0;
uniform float refraction = 0.018;
uniform float wetness = 1.0;

float h11(float p) { return fract(sin(p * 127.1) * 43758.5453); }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

varying vec3 wpos;
varying vec3 wnorm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Returns (offset.xy, mask)
vec3 drops(vec2 uv, float t) {
	vec2 res = vec2(0.0);
	float mask = 0.0;
	// Static beads
	vec2 g = uv * drop_scale * 2.2;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float r = h21(id);
	vec2 c = vec2(h21(id + 3.1), h21(id + 7.7)) - 0.5;
	float d = length(f - c * 0.6);
	float size = 0.08 + 0.12 * r;
	float bead = smoothstep(size, size * 0.4, d) * step(0.45, r) * (0.6 + 0.4 * sin(t * 0.2 + r * 30.0));
	res += (f - c * 0.6) * bead;
	mask = max(mask, bead);
	// Running streaks: columns where a drop slides down leaving a trail.
	vec2 g2 = uv * vec2(drop_scale, drop_scale * 0.25);
	float col = floor(g2.x);
	float speed = 0.15 + 0.3 * h11(col);
	float y = fract(g2.y + t * speed + h11(col + 2.0) * 10.0);
	float x = fract(g2.x) - 0.5 + sin(uv.y * 30.0 + col) * 0.06;
	float head = smoothstep(0.05, 0.0, abs(x)) * smoothstep(0.06, 0.0, abs(y - 0.95));
	float trail = smoothstep(0.03, 0.0, abs(x)) * smoothstep(0.95, 0.4, y) * step(y, 0.95) * 0.5;
	float on = step(0.55, h11(col + floor(t * speed * 0.2)));
	res += vec2(x, 0.3) * (head + trail) * on;
	mask = max(mask, (head + trail) * on);
	return vec3(res, mask);
}

void fragment() {
	float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
	vec2 uv = vec2(u, -wpos.y);
	vec3 d = drops(uv, TIME) * wetness;
	vec2 suv = SCREEN_UV + d.xy * refraction * 6.0;
	vec3 behind = textureLod(screen_tex, suv, d.z * 2.5).rgb;
	// Pass what's behind through as emission (it is already lit), darkened slightly by the
	// glass and the drops; the surface itself only adds reflections and highlights.
	ALBEDO = vec3(0.0);
	EMISSION = behind * (0.9 - d.z * 0.25) + tint.rgb * tint.a * 0.05;
	ALPHA = 1.0;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	NORMAL_MAP = normalize(vec3(d.xy * 4.0 + 0.5, 1.0));
	NORMAL_MAP_DEPTH = d.z;
}
