// The web version's big menu button (.gbtn): a gold (or blue) gradient plate with a dark edge,
// a pale outer ring, gems on both ends, a drop shadow and a glow on hover.
shader_type canvas_item;

uniform vec2 size = vec2(480.0, 100.0);  // the whole rect, margin included
uniform float margin = 20.0;
uniform float hover = 0.0;
uniform float blue = 0.0;
uniform float off = 0.0;
uniform float gems = 1.0;  // small buttons leave the gems out  // disabled: a dim glass plate instead

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec3 grad4(float t, vec3 a, vec3 b, vec3 c, vec3 d, float s1, float s2) {
	if (t < s1) return mix(a, b, t / s1);
	if (t < s2) return mix(b, c, (t - s1) / (s2 - s1));
	return mix(c, d, (t - s2) / (1.0 - s2));
}
vec4 blend(vec4 dst, vec3 c, float a) {
	a = clamp(a, 0.0, 1.0);
	float oa = a + dst.a * (1.0 - a);
	vec3 oc = oa > 0.0 ? (c * a + dst.rgb * dst.a * (1.0 - a)) / oa : vec3(0.0);
	return vec4(oc, oa);
}

void fragment() {
	vec2 p = UV * size;
	vec2 c = size / 2.0;
	vec2 hb = c - margin;  // half size of the plate
	float d = rbox(p - c, hb, 14.0);
	vec4 o = vec4(0.0);
	if (off > 0.5) {
		o = blend(o, vec3(0.09, 0.08, 0.17), 0.6 * step(d, 0.0));
		o = blend(o, vec3(1.0), 0.12 * smoothstep(1.0, 0.0, abs(d + 0.5)));
		COLOR = o;
	} else {
		// drop shadow and hover glow
		float sd = rbox(p - c - vec2(0.0, 6.0), hb, 14.0);
		o = blend(o, vec3(0.0), 0.55 * exp(-max(sd, 0.0) / 7.0) * step(0.0, d));
		vec3 gcol = mix(vec3(1.0, 0.745, 0.314), vec3(0.43, 0.63, 1.0), blue);
		o = blend(o, gcol, hover * 0.65 * exp(-max(d, 0.0) / 9.0) * step(0.0, d));
		// outer pale ring (2px outside the edge)
		vec3 ring = mix(mix(vec3(0.965, 0.824, 0.478), vec3(1.0, 0.89, 0.6), hover), mix(vec3(0.72, 0.784, 1.0), vec3(0.816, 0.863, 1.0), hover), blue);
		o = blend(o, ring, smoothstep(0.8, 0.0, abs(d - 1.0) - 1.0));
		if (d < 0.0) {
			float t = (p.y - (c.y - hb.y)) / (2.0 * hb.y);
			vec3 g0 = grad4(t, vec3(1.0, 0.914, 0.651), vec3(0.965, 0.773, 0.314), vec3(0.875, 0.604, 0.165), vec3(0.722, 0.435, 0.086), 0.42, 0.58);
			vec3 g1 = grad4(t, vec3(1.0, 0.953, 0.769), vec3(1.0, 0.831, 0.388), vec3(0.925, 0.671, 0.22), vec3(0.769, 0.486, 0.118), 0.42, 0.58);
			vec3 b0 = grad4(t, vec3(0.902, 0.925, 1.0), vec3(0.624, 0.714, 1.0), vec3(0.361, 0.471, 0.839), vec3(0.192, 0.267, 0.604), 0.45, 0.6);
			vec3 b1 = grad4(t, vec3(0.949, 0.961, 1.0), vec3(0.702, 0.776, 1.0), vec3(0.42, 0.525, 0.886), vec3(0.227, 0.314, 0.659), 0.45, 0.6);
			vec3 body = mix(mix(g0, g1, hover), mix(b0, b1, hover), blue);
			o = blend(o, body, 1.0);
			// inner highlight at the top, inner shade at the bottom
			float top = p.y - (c.y - hb.y);
			float bot = (c.y + hb.y) - p.y;
			o = blend(o, vec3(1.0), 0.7 * smoothstep(5.0, 3.0, top) * step(-3.0, d + 3.0));
			o = blend(o, vec3(0.0), 0.25 * smoothstep(6.0, 3.0, bot));
			// gems
			for (int k = 0; k < 2 && gems > 0.5; k++) {
				vec2 gc = vec2(k == 0 ? c.x - hb.x + 25.0 : c.x + hb.x - 25.0, c.y);
				float r = length(p - gc);
				vec3 ringc = mix(vec3(0.541, 0.333, 0.071), vec3(0.165, 0.239, 0.541), blue);
				o = blend(o, mix(vec3(1.0, 0.24, 0.24), vec3(0.31, 0.63, 1.0), blue), 0.6 * exp(-max(r - 12.0, 0.0) / 4.0) * step(9.0, r));
				o = blend(o, ringc, smoothstep(12.5, 11.5, r));
				if (r < 9.5) {
					float u = length(p - (gc + vec2(-2.7, -3.6))) / 12.0;
					vec3 ga = mix(vec3(1.0, 0.702, 0.659), vec3(0.831, 0.945, 1.0), blue);
					vec3 gb = mix(vec3(0.816, 0.09, 0.18), vec3(0.169, 0.561, 0.91), blue);
					vec3 gc2 = mix(vec3(0.369, 0.016, 0.063), vec3(0.039, 0.184, 0.431), blue);
					vec3 gem = u < 0.55 ? mix(ga, gb, u / 0.55) : mix(gb, gc2, clamp((u - 0.55) / 0.45, 0.0, 1.0));
					o = blend(o, gem, smoothstep(9.5, 8.5, r));
				}
			}
		}
		// dark edge (3px)
		vec3 edge = mix(vec3(0.427, 0.255, 0.051), vec3(0.114, 0.165, 0.4), blue);
		o = blend(o, edge, smoothstep(0.8, 0.0, abs(d + 1.5) - 1.5));
		COLOR = o;
	}
}
