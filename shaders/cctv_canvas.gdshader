shader_type canvas_item;
// Full-screen CCTV view (zoomed feed): monochrome green-grey, scanlines, noise, static.
uniform float static_amount = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	uv.x += (h(vec2(floor(uv.y * 200.0), floor(TIME * 24.0))) - 0.5) * 0.003;
	vec3 c = texture(TEXTURE, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 col = vec3(0.8, 0.95, 0.86) * l * 1.3;
	col += (h(uv * 500.0 + fract(TIME) * 77.0) - 0.5) * 0.12;
	col *= 0.85 + 0.15 * sin(uv.y * 700.0 + TIME * 10.0);
	float s = h(floor(uv * vec2(320.0, 240.0)) + floor(TIME * 30.0) * 1.7);
	col = mix(col, vec3(s), static_amount);
	col *= smoothstep(0.95, 0.4, length(uv - 0.5));
	COLOR = vec4(col, 1.0);
}
