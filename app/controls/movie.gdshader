shader_type canvas_item;
// Brightness and color differences to red, green and blue, with the whole
// numbers of the console's movie decoder.
uniform sampler2D light : filter_linear, repeat_disable;
uniform sampler2D tones : filter_linear, repeat_disable;
// Smooth leaves out the pixels, for Modern and Remastered.
uniform bool smooth_look = false;

void fragment() {
	if (smooth_look) {
		float y = texture(light, UV).r*255.0;
		vec2 c = texture(tones, UV).rg*255.0-128.0;
		COLOR = vec4(clamp(vec3(y+1.402*c.y, y-0.3437*c.x-0.7143*c.y, y+1.772*c.x)/255.0, 0.0, 1.0), 1.0);
	} else {
		ivec2 at = ivec2(UV*vec2(320.0, 240.0));
		int y = int(round(texelFetch(light, at, 0).r*255.0))-128;
		ivec2 c = ivec2(round(texelFetch(tones, at/2, 0).rg*255.0))-128;
		int r = y+((359*c.y+128) >> 8);
		int g = y+((((-88*c.x) & ~31)+((-183*c.y) & ~7)+128) >> 8);
		int b = y+((454*c.x+128) >> 8);
		COLOR = vec4(vec3(clamp(ivec3(r, g, b), ivec3(-128), ivec3(127))+128)/255.0, 1.0);
	}
}
