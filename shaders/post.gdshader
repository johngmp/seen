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
uniform float barrel = 0.02;     // a real lens bows straight lines very slightly at the edges
uniform float lens_dirt = 0.35;  // smudges on the lens that light up round bright lamps

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// A fixed pattern of greasy smears and a few specks, denser toward the edges.
float dirt(vec2 uv) {
	float n = vnoise(uv * 3.0) * 0.55 + vnoise(uv * 7.0 + 3.1) * 0.3 + vnoise(uv * 19.0 + 7.7) * 0.15;
	float smear = smoothstep(0.55, 0.85, n);
	float specks = smoothstep(0.93, 0.99, vnoise(uv * 60.0 + 1.3));
	return (smear + specks * 0.6) * (0.5 + length(uv - 0.5));
}

void fragment() {
	vec2 c0 = SCREEN_UV - 0.5;
	float r0 = dot(c0, c0);
	vec2 c = c0 * (1.0 + barrel * r0 * 4.0) / (1.0 + barrel * 2.0); // corners map to corners
	vec2 uv = c + 0.5;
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

	// Lens dirt: only where a bright light is near does the grease on the glass show.
	vec3 glow = textureLod(screen_tex, uv, 5.5).rgb;
	float bright = max(dot(glow, vec3(0.333)) - 0.35, 0.0);
	col += glow * bright * dirt(SCREEN_UV) * lens_dirt;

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
