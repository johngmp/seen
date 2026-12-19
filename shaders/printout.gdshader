shader_type canvas_item;
// A cheap office laser print of a photo: crushed blacks, grey, toner grain and streaks.
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	l = smoothstep(0.02, 0.7, l);
	l += (h(floor(UV * vec2(600.0, 800.0))) - 0.5) * 0.14;
	l *= 0.94 + 0.06 * step(0.985, h(vec2(floor(UV.x * 300.0), 1.0)));
	vec3 paper = vec3(0.94, 0.94, 0.92);
	COLOR = vec4(mix(vec3(0.05), paper, clamp(l * 0.9 + 0.06, 0.0, 1.0)), 1.0);
}
