shader_type canvas_item;
render_mode unshaded;

// Reconstruct at the destination resolution, keeping the PSX raster intact.
// Work on premultiplied samples so transparent edges don't acquire black halos.
vec4 premultiply(vec4 c) {
	return vec4(c.rgb * c.a, c.a);
}

float difference(vec4 a, vec4 b) {
	return dot(abs(a - b), vec4(0.28, 0.54, 0.18, 0.5));
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 coord = UV / px - 0.5;
	vec2 origin = (floor(coord) + 0.5) * px;
	vec2 lo = 0.5 * px;
	vec2 hi = vec2(1.0) - lo;
	vec4 a = premultiply(texture(TEXTURE, clamp(origin, lo, hi)));
	vec4 b = premultiply(texture(TEXTURE, clamp(origin + vec2(px.x, 0.0), lo, hi)));
	vec4 c = premultiply(texture(TEXTURE, clamp(origin + vec2(0.0, px.y), lo, hi)));
	vec4 d = premultiply(texture(TEXTURE, clamp(origin + px, lo, hi)));
	// Bias interpolation toward the continuous diagonal. The correction
	// vanishes at cell boundaries, so neighboring cells meet seamlessly.
	float ad = difference(a, d);
	float bc = difference(b, c);
	float edge = smoothstep(0.06, 0.52, max(ad, bc));
	vec2 f = fract(coord);
	f = mix(f, smoothstep(vec2(0.10), vec2(0.90), f), 0.68 * edge);
	vec4 color = mix(mix(a,b,f.x), mix(c,d,f.x), f.y);
	float slope = clamp((bc - ad) / (0.05 + bc + ad), -1.0, 1.0);
	float weight = min(min(f.x,1.0-f.x),min(f.y,1.0-f.y));
	vec4 diagonal = slope > 0.0 ? a + d : b + c;
	color = mix(color, 0.5 * diagonal, 1.45 * weight * abs(slope) * edge);
	COLOR = vec4(color.rgb / max(color.a, 0.0001), color.a);
}
