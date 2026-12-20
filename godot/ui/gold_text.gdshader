// Gold gradient lettering for titles (the web logo's background-clip:text gradient).
// The text's own colour must be white; outline and shadow keep their colours.
shader_type canvas_item;

uniform float y0 = 0.0;   // local y where the gradient starts (top of the letters)
uniform float y1 = 100.0; // and ends
uniform float shine = 0.0; // a sweep of light across the letters, 0..1 (off when < 0)
varying vec2 local;
varying vec4 vcol;  // the glyph colour (COLOR in fragment() already includes the texture)

void vertex() { local = VERTEX; vcol = COLOR; }

void fragment() {
	vec4 c = COLOR;
	bool face = vcol.r > 0.95 && vcol.g > 0.95 && vcol.b > 0.95;
	if (face) {
		float t = clamp((local.y - y0) / (y1 - y0), 0.0, 1.0);
		vec3 g;
		if (t < 0.38) g = mix(vec3(1.0, 0.969, 0.839), vec3(1.0, 0.831, 0.361), t / 0.38);
		else if (t < 0.62) g = mix(vec3(1.0, 0.831, 0.361), vec3(0.878, 0.541, 0.118), (t - 0.38) / 0.24);
		else g = mix(vec3(0.878, 0.541, 0.118), vec3(0.541, 0.247, 0.039), (t - 0.62) / 0.38);
		float s = shine >= 0.0 ? exp(-pow((local.x - local.y * 0.5 - shine) / 30.0, 2.0)) : 0.0;
		c.rgb = g + vec3(0.6) * s;
	}
	COLOR = c;
}
