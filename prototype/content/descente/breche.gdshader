shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled;
// The breach: slow embers folding towards the middle, torn edges.
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.0);
	float r = length(p * vec2(1.0, 0.92));
	float turn = atan(p.y, p.x) + r * 2.6 - TIME * 0.12;
	vec2 q = vec2(cos(turn), sin(turn)) * r;
	float n = noise(q * 3.0 + TIME * 0.10) * 0.6 + noise(q * 8.0 - TIME * 0.2) * 0.4;
	float depth = smoothstep(0.95, 0.15, r);
	vec3 ember = mix(vec3(1.0, 0.30, 0.07), vec3(1.0, 0.75, 0.4), n * n);
	ALBEDO = mix(ember * (0.35 + n * 1.3), vec3(0.03, 0.005, 0.01), depth * 0.85);
	ALPHA = smoothstep(1.0, 0.86, r + (n - 0.5) * 0.35);
}
