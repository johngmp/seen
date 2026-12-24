shader_type canvas_item;
// Raindrops on the eye/lens while out in the rain: a few drops land, refract the scene behind them
// (upside down, slightly blurred), slide a little and dry. `amount` fades the whole effect.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 offset = vec2(0.0);
	float mask = 0.0;
	float rim = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		float cells = 6.0 + float(layer) * 5.0;
		vec2 g = vec2(uv.x * aspect, uv.y) * cells;
		vec2 id = floor(g) + float(layer) * 31.0;
		vec2 f = fract(g);
		float h = hash(id);
		float t = fract(TIME * (0.07 + 0.05 * hash(id + 4.4)) + h);
		vec2 c = vec2(hash(id + 1.3), hash(id + 2.9)) * 0.6 + 0.2;
		c.y += t * t * 0.25;
		float rad = mix(0.07, 0.2, hash(id + 5.1)) * (1.0 - t * 0.35);
		vec2 dd = f - c;
		dd.y *= 1.2;
		float r = length(dd) / rad;
		float present = step(hash(id + 9.7), 0.3) * smoothstep(1.0, 0.75, t) * smoothstep(0.0, 0.02, t);
		float m = smoothstep(1.0, 0.82, r) * present;
		offset -= dd * (1.0 - r * r) * m * 1.6 / cells;
		mask = max(mask, m);
		rim = max(rim, smoothstep(0.7, 0.95, r) * m);
	}
	vec2 o = offset * vec2(1.0 / aspect, 1.0);
	vec3 col = textureLod(screen_tex, uv + o, 1.5 * mask).rgb;
	col = col * (1.0 - rim * 0.35) + vec3(0.06) * smoothstep(0.3, 0.0, length(o * 40.0 - vec2(0.2, 0.3))) * mask;
	COLOR = vec4(col, mask * amount);
}
