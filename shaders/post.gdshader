shader_type canvas_item;
// Full-screen post-processing: film grain, vignette, chromatic aberration,
// plus "fear" effects driven by the game (hurt blur at the edges, desaturation).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.045;
uniform float vignette = 0.42;
uniform float aberration = 0.0018;
uniform float hurt = 0.0;        // 0..1, red-free "tunnel vision" when hurt or caught
uniform float desaturate = 0.08;
uniform float fear = 0.0;        // 0..1, pulses the vignette slightly with tension
uniform float time_scale = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c);

	// Chromatic aberration grows toward the edges and with hurt.
	float ab = aberration * (1.0 + hurt * 3.0) * r * 2.0;
	vec3 col;
	col.r = textureLod(screen_tex, uv + c * ab, 0.0).r;
	col.g = textureLod(screen_tex, uv, 0.0).g;
	col.b = textureLod(screen_tex, uv - c * ab, 0.0).b;

	// Edge blur when hurt: sample a blurrier mip toward the edges.
	if (hurt > 0.01) {
		float edge = smoothstep(0.25, 0.7, r) * hurt;
		vec3 blur = textureLod(screen_tex, uv, 3.5).rgb;
		col = mix(col, blur, edge);
	}

	// Slight desaturation for a grounded, photographic look.
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(col, vec3(lum), clamp(desaturate + hurt * 0.4, 0.0, 1.0));

	// Vignette (pulses a little with fear).
	float pulse = 1.0 + fear * 0.15 * sin(TIME * 5.0);
	float v = smoothstep(0.85, 0.2, r * (1.0 + vignette * pulse * 0.6 + hurt * 0.5));
	col *= mix(1.0, v, clamp(vignette + hurt * 0.4, 0.0, 1.0));

	// Film grain, stronger in the darks.
	float n = hash(uv * vec2(1920.0, 1080.0) + fract(TIME * time_scale * 37.0) * 100.0) - 0.5;
	col += n * grain * (1.2 - lum);

	COLOR = vec4(col, 1.0);
}
