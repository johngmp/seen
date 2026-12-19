shader_type spatial;
// Suspended office ceiling: 0.6 x 1.2 m acoustic tiles in a thin metal T-bar grid.
uniform sampler2D speckle : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D speckle_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tile = vec2(1.2, 0.6);
uniform float bar = 0.024;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	vec2 f = fract(p / tile) * tile;
	vec2 dist = min(f, tile - f);
	float grid = 1.0 - step(bar * 0.5, min(dist.x, dist.y));
	vec3 sp = texture(speckle, p * 2.2).rgb;
	float l = dot(sp, vec3(0.333));
	vec3 tilec = vec3(0.8, 0.8, 0.79) * (0.85 + 0.3 * l);
	// slight dirt toward tile edges
	float edge = smoothstep(0.0, 0.08, min(dist.x, dist.y));
	tilec *= mix(0.9, 1.0, edge);
	ALBEDO = mix(tilec, vec3(0.72, 0.72, 0.73), grid);
	ROUGHNESS = mix(0.95, 0.35, grid);
	METALLIC = grid * 0.6;
	NORMAL_MAP = mix(texture(speckle_normal, p * 2.2).rgb, vec3(0.5, 0.5, 1.0), 0.4 + grid * 0.6);
}
