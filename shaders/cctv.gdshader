shader_type spatial;
render_mode unshaded;
// A CCTV monitor: grey-green low-res feed, scanlines, noise, slight roll; or pure static.

uniform sampler2D feed : filter_linear, source_color;
uniform float static_amount = 0.0;
uniform float seed = 0.0;
uniform float brightness = 1.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	uv.x += (h(vec2(floor(uv.y * 120.0), floor(t * 20.0))) - 0.5) * 0.004;
	vec3 c = texture(feed, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 tint = vec3(0.82, 0.95, 0.88) * l * 1.25 * brightness;
	float n = h(uv * 300.0 + fract(t) * 91.0);
	tint += (n - 0.5) * 0.09;
	tint *= 0.86 + 0.14 * sin(uv.y * 480.0 + t * 8.0);
	float stat = h(floor(uv * vec2(160.0, 120.0)) + floor(t * 30.0) * 1.37);
	vec3 col = mix(tint, vec3(stat * 0.85), static_amount);
	float vig = smoothstep(0.9, 0.35, length(uv - 0.5));
	ALBEDO = col * vig;
}
