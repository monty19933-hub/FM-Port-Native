shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// UV holds a position in the 320x240 picture instead of a texture coordinate.
uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;
varying vec4 tint;
varying vec2 at;
void vertex() {
	tint = COLOR;
	vec4 p = SCREEN_MATRIX * CANVAS_MATRIX * MODEL_MATRIX * vec4(UV, 0.0, 1.0);
	at = p.xy / p.w * 0.5 + 0.5;
}
void fragment() {
	COLOR = vec4(min(texture(picture, at).rgb * tint.rgb * 2.0, vec3(1.0)), tint.a);
}
