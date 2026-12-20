// Card foil and tilt: the card is drawn as a slightly tilted plane in perspective (following the
// mouse), with a light sheen that slides with the tilt, a rainbow holo sheen on the bright parts
// of the art and a few twinkling glints.
shader_type canvas_item;

uniform vec2 tilt = vec2(0.0);    // -1..1 each way
uniform float foil = 1.0;         // overall strength of the holo effect
uniform float hover = 0.0;        // 0..1, stronger shine while the mouse is on the card
uniform float aspect = 0.706;     // card width / height
uniform float inset = 0.045;      // room left around the card for the tilt
uniform vec4 status_col = vec4(0.0);  // a status effect glowing from the card's edges (alpha = strength)

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

varying vec4 vcol;  // the node's modulate (COLOR in fragment() already holds the texture)
void vertex() { vcol = COLOR; }

void fragment() {
	// screen point in card units (half height = 1)
	vec2 s = (UV * 2.0 - 1.0) * vec2(aspect, 1.0);
	float ry = tilt.x * 0.22, rx = -tilt.y * 0.22;
	mat3 Ry = mat3(vec3(cos(ry), 0.0, -sin(ry)), vec3(0.0, 1.0, 0.0), vec3(sin(ry), 0.0, cos(ry)));
	mat3 Rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(rx), sin(rx)), vec3(0.0, -sin(rx), cos(rx)));
	mat3 R = Ry * Rx;
	vec3 n = R * vec3(0.0, 0.0, 1.0);
	vec3 u = R * vec3(1.0, 0.0, 0.0);
	vec3 v = R * vec3(0.0, 1.0, 0.0);
	float D = 4.0;
	vec3 o = vec3(0.0, 0.0, -D);
	vec3 d = vec3(s, D);
	float t = -dot(o, n) / dot(d, n);
	vec3 hit = o + t * d;
	vec2 cc = vec2(dot(hit, u), dot(hit, v)) / (1.0 - inset);
	vec2 uv = (cc / vec2(aspect, 1.0)) * 0.5 + 0.5;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 c = texture(TEXTURE, uv);
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		// rainbow holo, strongest on light areas, shifting with the tilt
		float h = fract(uv.x * 0.9 + uv.y * 0.7 + tilt.x * 0.45 - tilt.y * 0.35 + TIME * 0.02);
		float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		float amt = foil * (0.06 + 0.12 * hover) * smoothstep(0.2, 0.7, lum) * smoothstep(0.08, 0.35, sat);
		c.rgb = mix(c.rgb, c.rgb * (0.55 + hue(h) * 0.9), amt * 2.0);
		// a soft diagonal sheen that slides as the card tilts
		float band = (uv.x + uv.y) - 1.0 + tilt.x * 0.9 + tilt.y * 0.9;
		c.rgb += vec3(1.0, 0.97, 0.9) * exp(-band * band * 9.0) * foil * (0.06 + 0.16 * hover);
		// glints
		vec2 cell = floor(uv * vec2(70.0, 100.0));
		float r = hash(cell);
		if (r > 0.992) {
			float tw = pow(max(0.0, sin(TIME * (1.5 + r * 3.0) + r * 40.0 + tilt.x * 6.0)), 12.0);
			vec2 f = fract(uv * vec2(70.0, 100.0)) - 0.5;
			c.rgb += vec3(1.0) * tw * smoothstep(0.5, 0.0, length(f)) * foil * (0.5 + hover) * smoothstep(0.3, 0.7, lum);
		}
		// the side tilted away is a touch darker
		c.rgb *= 1.0 - 0.12 * clamp(dot(cc, vec2(tilt.x, -tilt.y)), -1.0, 1.0);
		// status glow from the edges, flickering (burn, poison, frost...)
		if (status_col.a > 0.0) {
			vec2 e = abs(cc) / vec2(aspect, 1.0);
			float edge = smoothstep(0.55, 1.0, max(e.x, e.y));
			float n = hash(floor(uv * vec2(18.0, 26.0)) + floor(TIME * 6.0));
			float fl = 0.65 + 0.35 * sin(TIME * 5.0 + uv.y * 9.0) + 0.2 * n;
			c.rgb = mix(c.rgb, status_col.rgb, status_col.a * (0.10 + 0.55 * edge * fl));
		}
		// slightly rounded corners
		vec2 q = abs(uv - 0.5) * vec2(aspect, 1.0) - (vec2(aspect, 1.0) * 0.5 - 0.025);
		float corner = length(max(q, 0.0)) - 0.025;
		c.a *= smoothstep(0.004, -0.002, corner);
		COLOR = c * vcol;
	}
}
