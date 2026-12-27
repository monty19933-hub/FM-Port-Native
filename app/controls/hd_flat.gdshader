shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// As hd_canvas, for flat pieces of a page. They never use a mipmap below
// half size: smaller ones mix in the neighbouring pieces at the edges.
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec2 at = UV / TEXTURE_PIXEL_SIZE;
	float level = log2(max(max(length(dFdx(at)), length(dFdy(at))), 1.0));
	vec4 t = textureLod(TEXTURE, UV, min(level, 1.0));
	COLOR = vec4(min(t.rgb * tint.rgb * 2.0, vec3(1.0)), t.a * tint.a);
}
