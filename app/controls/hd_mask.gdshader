shader_type canvas_item;
render_mode unshaded, blend_sub;
// Only the shape of the texture darkens what is behind it.
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).aaa * tint.rgb * 2.0, 1.0);
}
