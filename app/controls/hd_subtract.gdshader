shader_type canvas_item;
render_mode unshaded, blend_sub;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(min(t.rgb * tint.rgb * 2.0, vec3(1.0)), 1.0);
}
