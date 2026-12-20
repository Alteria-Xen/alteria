// The arena backdrop, ported from the web version's canvas (js/fx.js): a vault with an arched
// starry window, two pillars with banners and torches, a tiled floor and a glowing rune circle.
// Embers and motes are particles on top (ui/arena.gd).
shader_type canvas_item;

uniform vec2 res = vec2(1600.0, 900.0);
uniform float dim = 0.0;  // extra darkening: 0 menu, 0.25 select, 0.3 battle

vec3 hexc(int h) { return vec3(float((h >> 16) & 255), float((h >> 8) & 255), float(h & 255)) / 255.0; }
vec3 over(vec3 col, vec3 c, float a) { return mix(col, c, clamp(a, 0.0, 1.0)); }
float hash(float n) { return fract(sin(n) * 43758.5453); }

// distance from p to the segment a-b
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}
// 1 inside the triangle a b c (any winding)
float tri(vec2 p, vec2 a, vec2 b, vec2 c) {
	float d1 = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y);
	float d2 = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y);
	float d3 = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y);
	bool neg = (d1 < 0.0) || (d2 < 0.0) || (d3 < 0.0);
	bool pos = (d1 > 0.0) || (d2 > 0.0) || (d3 > 0.0);
	return (neg && pos) ? 0.0 : 1.0;
}

vec3 pillar(vec3 col, vec2 p, float x, float w, float t, float W, float H) {
	float top = H * 0.04, bot = H * 0.70;
	// shaft with a rounded-looking horizontal gradient
	if (abs(p.x - x) < w / 2.0 && p.y > top && p.y < bot) {
		float u = (p.x - (x - w / 2.0)) / w;
		vec3 g = u < 0.45 ? mix(hexc(0x1a1530), hexc(0x3b3560), u / 0.45) : mix(hexc(0x3b3560), hexc(0x141024), (u - 0.45) / 0.55);
		col = g;
		// grooves
		for (int k = 1; k < 4; k++) {
			float gx = x - w / 2.0 + float(k) * w / 4.0;
			if (abs(p.x - gx) < 0.6 && p.y > top + H * 0.03 && p.y < bot - H * 0.03) col = mix(col, vec3(0.0), 0.25);
		}
	}
	// capital and base
	if (abs(p.x - x) < w * 0.65 && ((p.y > top && p.y < top + H * 0.03) || (p.y > bot - H * 0.03 && p.y < bot))) col = hexc(0x2a2448);
	// banner: a rectangle ending in a waving point, with a gold edge and a gold disc
	float bw = w * 0.8, bx = x - bw / 2.0, by = H * 0.10, bh = H * 0.2;
	float tip = by + bh + H * 0.035 + sin(t * 1.3 + x) * 3.0;
	float inBanner = 0.0;
	if (abs(p.x - x) < bw / 2.0 && p.y > by && p.y < by + bh) inBanner = 1.0;
	inBanner = max(inBanner, tri(p, vec2(bx, by + bh), vec2(bx + bw, by + bh), vec2(x, tip)));
	float edge = min(min(seg(p, vec2(bx, by), vec2(bx + bw, by)), min(seg(p, vec2(bx + bw, by), vec2(bx + bw, by + bh)), seg(p, vec2(bx, by), vec2(bx, by + bh)))),
		min(seg(p, vec2(bx + bw, by + bh), vec2(x, tip)), seg(p, vec2(bx, by + bh), vec2(x, tip))));
	if (inBanner > 0.5) col = hexc(0x6e1426);
	col = over(col, hexc(0xd9a441), smoothstep(1.6, 0.4, edge));
	col = over(col, hexc(0xd9a441), smoothstep(1.0, 0.0, length(p - vec2(x, by + bh * 0.45)) - bw * 0.16));
	// torch: glow, bowl, flame
	float fy = H * 0.38;
	float flick = 0.85 + 0.15 * sin(t * 9.0 + x) * sin(t * 5.3 + x * 2.0);
	float r = W * 0.16 * flick;
	float d = length(p - vec2(x, fy)) / r;
	if (d < 1.0) {
		vec4 c = d < 0.35 ? mix(vec4(1.0, 0.745, 0.353, 0.55), vec4(1.0, 0.47, 0.157, 0.18), d / 0.35) : mix(vec4(1.0, 0.47, 0.157, 0.18), vec4(1.0, 0.47, 0.157, 0.0), (d - 0.35) / 0.65);
		col = over(col, c.rgb, c.a);
	}
	if (p.y > fy + 6.0 && p.y < fy + 26.0) {
		float hw = mix(22.0, 10.0, (p.y - fy - 6.0) / 20.0);
		if (abs(p.x - x) < hw) col = hexc(0x2b2236);
	}
	vec2 q = (p - vec2(x, fy - 8.0)) / vec2(12.0 * flick, 24.0 * flick);
	float fd = length(p - vec2(x, fy - 6.0)) / (22.0 * flick);
	if (length(q) < 1.0 && fd < 1.0) {
		vec4 c = fd < 0.4 ? mix(vec4(hexc(0xfff6c8), 1.0), vec4(hexc(0xffb238), 1.0), fd / 0.4) : mix(vec4(hexc(0xffb238), 1.0), vec4(1.0, 0.31, 0.08, 0.0), (fd - 0.4) / 0.6);
		col = over(col, c.rgb, c.a);
	}
	return col;
}

void fragment() {
	float W = res.x, H = res.y;
	vec2 p = UV * res;
	float t = TIME;
	float cx = W / 2.0;
	// sky / back wall
	float v = UV.y;
	vec3 col = v < 0.45 ? mix(hexc(0x0d0b1e), hexc(0x241a4a), v / 0.45) : (v < 0.7 ? mix(hexc(0x241a4a), hexc(0x2c2058), (v - 0.45) / 0.25) : mix(hexc(0x2c2058), hexc(0x0e0c1c), (v - 0.7) / 0.3));
	// light through the arched window
	float beam = 0.75 + 0.25 * sin(t * 0.8);
	float ld = length(p - vec2(cx, H * 0.30)) / (H * 0.55);
	if (ld < 1.0) {
		vec4 c = ld < 0.3 ? mix(vec4(0.745, 0.784, 1.0, 0.38 * beam), vec4(0.47, 0.43, 1.0, 0.16 * beam), ld / 0.3) : mix(vec4(0.47, 0.43, 1.0, 0.16 * beam), vec4(0.235, 0.157, 0.55, 0.0), (ld - 0.3) / 0.7);
		col = over(col, c.rgb, c.a);
	}
	// arch outline: two posts and a parabola-shaped top
	float aw = W * 0.2;
	float s = (p.x - cx) / aw;
	float ad = 1e9;
	if (abs(s) <= 1.0) {
		float ay = H * 0.28 - H * 0.13 * (1.0 - s * s);
		float slope = 0.26 * H * s / aw;
		ad = abs(p.y - ay) / sqrt(1.0 + slope * slope);
	}
	ad = min(ad, seg(p, vec2(cx - aw, H * 0.68), vec2(cx - aw, H * 0.28)));
	ad = min(ad, seg(p, vec2(cx + aw, H * 0.68), vec2(cx + aw, H * 0.28)));
	col = over(col, vec3(0.627, 0.588, 0.9), 0.18 * smoothstep(2.0, 0.5, ad));
	// twinkling stars in the window
	for (int k = 0; k < 40; k++) {
		float fk = float(k);
		vec2 sp = vec2(cx + sin(fk * 12.9898) * W * 0.17, H * 0.16 + mod(fk * 0.618, 1.0) * H * 0.42);
		float tw = 0.4 + 0.6 * abs(sin(t * (0.6 + mod(fk, 5.0) * 0.3) + fk));
		vec2 dd = abs(p - sp - 0.8);
		if (dd.x < 0.8 && dd.y < 0.8) col = over(col, vec3(0.86, 0.88, 1.0), 0.5 * tw);
		col += vec3(0.6, 0.65, 1.0) * 0.08 * tw * exp(-length(p - sp) * 0.5);
	}
	// pillars and torches
	float pw = max(46.0, W * 0.06);
	col = pillar(col, p, W * 0.115, pw, t, W, H);
	col = pillar(col, p, W * 0.885, pw, t, W, H);
	// floor
	float fy0 = H * 0.66;
	if (p.y > fy0) {
		float f = (p.y - fy0) / (H * 0.34);
		col = mix(hexc(0x2a2350), hexc(0x120f22), f);
		// perspective tile lines
		float line = 1e9;
		for (int k = -12; k <= 12; k++) {
			float fk = float(k);
			float x = mix(cx + fk * W * 0.02, cx + fk * W * 0.12, f);
			line = min(line, abs(p.x - x) / sqrt(1.0 + pow(fk * W * 0.10 / (H * 0.34), 2.0)));
		}
		for (int k = 0; k < 7; k++) {
			line = min(line, abs(p.y - (fy0 + pow(float(k) / 7.0, 1.6) * H * 0.34)));
		}
		col = over(col, vec3(0.55, 0.51, 0.82), 0.10 * smoothstep(1.2, 0.2, line));
	}
	// rune circle on the floor
	float ry = H * 0.82, rx = W * 0.36, rv = H * 0.11;
	float pulse = 0.7 + 0.3 * sin(t * 1.7);
	vec2 rq = vec2(p.x - cx, (p.y - ry) * rx / rv);  // the circle in its own (unsquashed) space
	float rr = length(rq);
	float sq = rv / rx;  // squash, to keep line widths in screen pixels
	if (rr < rx) {
		float u = rr / rx;
		vec4 c = u < 0.6 ? mix(vec4(1.0, 0.925, 0.706, 0.22 * pulse), vec4(0.353, 0.55, 1.0, 0.06), u / 0.6) : mix(vec4(0.353, 0.55, 1.0, 0.06), vec4(0.353, 0.55, 1.0, 0.0), (u - 0.6) / 0.4);
		col = over(col, c.rgb, c.a);
	}
	float ring = min(abs(rr - rx) * sq / 2.0, abs(rr - rx * 0.86) * sq / 1.0);
	vec3 blue = vec3(0.43, 0.706, 1.0);
	col += vec3(0.306, 0.63, 1.0) * 0.35 * exp(-ring * 0.25) * pulse;
	col = over(col, blue, (0.55 + 0.35 * pulse) * smoothstep(1.4, 0.4, ring));
	// rotating ticks: short slanted strokes between 0.88 and 0.97 of the radius
	vec2 m = vec2(1.0, sq);
	float step = 3.14159265 / 12.0;
	float rot = t * 0.15;
	float ang = atan(rq.y, rq.x) - rot;
	float base = floor(ang / step) * step + rot;
	float tk = 1e9;
	for (int k = -1; k <= 0; k++) {
		float a = base + float(k) * step;
		tk = min(tk, seg(rq * m, vec2(cos(a), sin(a)) * rx * 0.88 * m, vec2(cos(a + 0.12), sin(a + 0.12)) * rx * 0.97 * m));
	}
	col = over(col, blue, (0.55 + 0.35 * pulse) * smoothstep(2.2, 0.8, tk));
	// rotating gold triangle
	float ta = -t * 0.2;
	vec2 a0 = vec2(cos(ta), sin(ta)) * rx * 0.6;
	vec2 a1 = vec2(cos(ta + 2.0944), sin(ta + 2.0944)) * rx * 0.6;
	vec2 a2 = vec2(cos(ta + 4.1888), sin(ta + 4.1888)) * rx * 0.6;
	float td = min(seg(rq * m, a0 * m, a1 * m), min(seg(rq * m, a1 * m, a2 * m), seg(rq * m, a2 * m, a0 * m)));
	col += vec3(1.0, 0.78, 0.34) * 0.25 * exp(-td * 0.3) * pulse;
	col = over(col, vec3(1.0, 0.824, 0.47), (0.35 + 0.25 * pulse) * smoothstep(1.8, 0.3, td));
	// vignette, darker on the select and battle screens so the cards stand out
	float vr = length(p - vec2(cx, H * 0.5));
	float r0 = min(W, H) * 0.3, r1 = max(W, H) * 0.75;
	col = over(col, vec3(0.0), 0.65 * clamp((vr - r0) / (r1 - r0), 0.0, 1.0));
	col = over(col, vec3(0.031, 0.031, 0.07), dim);
	COLOR = vec4(col, 1.0);
}
