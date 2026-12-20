// Card foil and tilt: the card is drawn as a slightly tilted plane in perspective (following the
// mouse), with a light sheen that slides with the tilt, a rainbow holo sheen on the bright parts
// of the art and a few twinkling glints.
shader_type canvas_item;

uniform vec2 tilt = vec2(0.0);    // -1..1 each way
uniform float foil = 1.0;         // overall strength of the holo effect
uniform float hover = 0.0;        // 0..1, stronger shine while the mouse is on the card
uniform float aspect = 0.706;     // card width / height
uniform float inset = 0.045;      // room left around the card for the tilt
uniform vec4 status_col = vec4(0.0);
// element aura (ui/element_aura.gd): inner edge glows, a bottom glow, and the drawn effects
uniform vec4 g1_col = vec4(0.0);
uniform vec2 g1 = vec2(6.0, 40.0);   // spread, blur (card-maker px)
uniform vec4 g2_col = vec4(0.0);
uniform vec2 g2 = vec2(2.0, 12.0);
uniform vec4 bot_col = vec4(0.0);
uniform float bot_h = 80.0;
uniform int glow_anim = 0;          // 0 pulse, 1 flicker, 2 hue cycle
uniform float glow_period = 3.0;
uniform sampler2D overlay : filter_linear;
uniform float overlay_on = 0.0;
uniform float overlay_add = 1.0;    // 1: the effects add light; 0: they cover (dark smoke)  // a status effect glowing from the card's edges (alpha = strength)

vec3 hue_rot(vec3 c, float a) {
	const vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}
float inset_glow(float d, vec2 sb) {
	return d < sb.x ? 1.0 : pow(clamp(1.0 - (d - sb.x) / sb.y, 0.0, 1.0), 2.0);
}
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
		// element aura: inner edge glows (card-maker inset box-shadows), then the drawn effects
		if (g1_col.a > 0.0) {
			float d = min(min(uv.x, 1.0 - uv.x) * 724.0, min(uv.y, 1.0 - uv.y) * 1024.0);
			float ph = fract(TIME / glow_period);
			float A = 0.55 + 0.45 * (0.5 - 0.5 * cos(ph * 6.2832));
			float hr = 0.0;
			if (glow_anim == 1) {
				float k5 = ph * 5.0;
				int i = int(floor(k5));
				float v0 = i == 0 ? 0.8 : i == 1 ? 1.0 : i == 2 ? 0.6 : i == 3 ? 0.95 : 0.7;
				float v1 = i == 0 ? 1.0 : i == 1 ? 0.6 : i == 2 ? 0.95 : i == 3 ? 0.7 : 0.8;
				A = mix(v0, v1, fract(k5));
			} else if (glow_anim == 2) {
				A = 1.0;
				hr = ph * 6.2832;
			}
			c.rgb = mix(c.rgb, hue_rot(g1_col.rgb, hr), g1_col.a * inset_glow(d, g1) * A);
			if (g2_col.a > 0.0) c.rgb = mix(c.rgb, hue_rot(g2_col.rgb, hr), g2_col.a * inset_glow(d, g2) * A);
			if (bot_col.a > 0.0) c.rgb = mix(c.rgb, bot_col.rgb, bot_col.a * pow(clamp(1.0 - (1.0 - uv.y) * 1024.0 / bot_h, 0.0, 1.0), 1.5) * A);
		}
		if (overlay_on > 0.5) {
			vec4 ov = texture(overlay, uv);
			c.rgb = overlay_add > 0.5 ? c.rgb + ov.rgb : c.rgb * (1.0 - ov.a) + ov.rgb;
		}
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
