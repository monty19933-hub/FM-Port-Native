shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Textures are premultiplied. RGB tint is halved so it can reach 255/128.
// Tint alpha selects opaque (1), average (0.5) or additive (0).
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(min(t.rgb * tint.rgb * 2.0, vec3(1.0)), t.a * tint.a);
}
