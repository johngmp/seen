shader_type spatial;
// The long, stretched reflection a bright light leaves on a wet road at night.
// A flat quad that always turns to run from the light towards the viewer, as a real
// reflection does. Additive, so it only ever brightens the road.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, world_vertex_coords, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.27);
uniform float strength = 0.35;
uniform float length_m = 9.0;
uniform float width_m = 0.9;
instance uniform float seed = 0.0;

varying vec2 st;

void vertex() {
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 to_cam = CAMERA_POSITION_WORLD.xz - c.xz;
	float d = max(length(to_cam), 0.001);
	vec2 dir = to_cam / d;
	vec2 perp = vec2(-dir.y, dir.x);
	// The mesh is a unit quad (x, z in -0.5..0.5). z = -0.5 sits under the light.
	float along = (UV.y) * min(length_m, d * 0.9);
	float across = (UV.x - 0.5) * width_m * (0.8 + UV.y * 0.4);
	vec2 p = c.xz + dir * along + perp * across;
	VERTEX = vec3(p.x, c.y, p.y);
	st = UV;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	float across = abs(st.x - 0.5) * 2.0;
	float core = exp(-across * across * 6.0);
	float fade = smoothstep(0.0, 0.08, st.y) * pow(1.0 - st.y, 1.6);
	// Rain breaks the reflection into shimmering bands.
	float band = 0.65 + 0.35 * hash(vec2(floor(st.y * 40.0 + TIME * 6.0), seed));
	ALBEDO = tint * strength * core * fade * band;
}
