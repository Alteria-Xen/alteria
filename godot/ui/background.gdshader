// The arena backdrop: a dark violet vault with a warm glow on the floor and slow drifting mist.
shader_type canvas_item;

uniform float intensity = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = UV;
	vec3 top = vec3(0.035, 0.03, 0.09);
	vec3 mid = vec3(0.09, 0.06, 0.18);
	vec3 col = mix(top, mid, smoothstep(0.0, 0.85, uv.y));
	// warm floor glow
	float floor_glow = exp(-pow((uv.y - 0.92) * 4.0, 2.0)) * exp(-pow((uv.x - 0.5) * 2.2, 2.0));
	col += vec3(0.55, 0.28, 0.08) * floor_glow * 0.55 * intensity;
	// side torches
	for (int s = 0; s < 2; s++) {
		float x = s == 0 ? 0.1 : 0.9;
		float flick = 0.85 + 0.15 * sin(TIME * 7.0 + float(s) * 2.0) * sin(TIME * 3.1 + float(s));
		float d = length((uv - vec2(x, 0.33)) * vec2(1.6, 1.0));
		col += vec3(1.0, 0.5, 0.15) * exp(-d * 9.0) * 0.6 * flick * intensity;
	}
	// drifting mist
	float m = fbm(uv * vec2(3.0, 2.0) + vec2(TIME * 0.02, -TIME * 0.01));
	col += vec3(0.25, 0.22, 0.5) * pow(m, 3.0) * 0.35 * intensity;
	// vignette
	float v = smoothstep(1.15, 0.35, length((uv - 0.5) * vec2(1.25, 1.0)));
	col *= mix(0.45, 1.0, v);
	COLOR = vec4(col, 1.0);
}
