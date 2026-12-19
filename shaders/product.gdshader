shader_type spatial;
// Shop stock: one material for every box on the shelves. Each box gets its own colour from an
// instance uniform and is drawn as printed packaging: a label band, a logo block, fine print.
render_mode cull_back;

instance uniform vec4 tint : source_color = vec4(0.6, 0.2, 0.2, 1.0);
instance uniform float variant = 0.0;
instance uniform vec3 box_size = vec3(0.2, 0.25, 0.15);

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float hash(float x) { return fract(sin(x * 91.7) * 43758.5); }

void fragment() {
	// Box-local coordinates, 0..1 up the height of the face.
	vec3 q = lp / box_size + 0.5;
	float h = clamp(q.y, 0.0, 1.0);
	float across = abs(ln.x) > 0.5 ? q.z : q.x;
	across = clamp(across, 0.0, 1.0);
	vec3 base = tint.rgb;
	vec3 col = base;
	float v = variant;
	// Label band (white or a pale tint) across the middle.
	float band_lo = 0.3 + hash(v) * 0.15;
	float band_hi = band_lo + 0.25 + hash(v + 1.0) * 0.15;
	float band = step(band_lo, h) * step(h, band_hi);
	vec3 label = mix(vec3(0.92, 0.9, 0.85), base * 0.4 + 0.5, step(0.5, hash(v + 2.0)));
	col = mix(col, label, band);
	// A logo block on the band.
	float logo = band * step(0.25, across) * step(across, 0.55 + hash(v + 3.0) * 0.2)
		* step(band_lo + 0.05, h) * step(h, band_hi - 0.06);
	col = mix(col, base * 0.55, logo);
	// Fine print lines below the band.
	float print = step(0.1, h) * step(h, band_lo - 0.05) * step(0.5, fract(h * 40.0)) * step(0.15, across) * step(across, 0.8);
	col = mix(col, col * 0.6, print * 0.6);
	// A darker cap at the top.
	col = mix(col, base * 0.5, step(0.9, h) * step(0.5, hash(v + 4.0)));
	ALBEDO = col;
	ROUGHNESS = 0.45 - band * 0.15;
	SPECULAR = 0.5;
}
