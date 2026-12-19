shader_type canvas_item;
// The phone's camera viewfinder: low-light noise, slight softness and lift,
// plus a dark shoulder/hair silhouette in the corner when using the front camera.

uniform float noise_amount = 0.09;
uniform float front = 0.0;
uniform float lift = 0.035;
uniform float gain = 1.35;

float hash(vec2 p) {
	p = fract(p * vec2(443.897, 441.423));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	c = c * gain + lift;                         // auto-exposure "brightening" of dark scenes
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float n = hash(floor(UV * vec2(270.0, 480.0)) + fract(TIME * 13.0) * 50.0) - 0.5;
	c += n * noise_amount * (1.3 - lum);         // chroma-ish sensor noise in the darks
	c = mix(c, vec3(lum), 0.25);                 // phone cameras desaturate at night
	if (front > 0.5) {
		// Blurry dark shoulder and hair at the lower left: you are holding the phone up.
		float d = length((UV - vec2(-0.05, 1.08)) * vec2(1.0, 0.75));
		float s = smoothstep(0.55, 0.38, d);
		float d2 = length((UV - vec2(0.12, 0.92)) * vec2(1.6, 1.0));
		s = max(s, smoothstep(0.24, 0.1, d2) * 0.85);
		c = mix(c, vec3(0.015, 0.012, 0.012), s);
	}
	COLOR = vec4(c, 1.0);
}
