shader_type spatial;
// An aircraft warning light: a slow red blink, each one on its own beat.
render_mode unshaded;
instance uniform float seed = 0.0;
void fragment() {
	float on = smoothstep(0.0, 0.08, fract(TIME * 0.45 + seed)) * smoothstep(0.45, 0.3, fract(TIME * 0.45 + seed));
	ALBEDO = vec3(1.0, 0.08, 0.04) * (0.08 + 6.0 * on);
}
