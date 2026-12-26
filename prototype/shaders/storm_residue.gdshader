shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

// This pass follows the existing walls, floor openings and steps exactly.
// The chart is continuous across neighbouring slabs, shifted on each storey.
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec3 chart;
varying vec3 axis;

void vertex() {
	chart = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
	// Clear of the surface it stains, or the two fight in stripes at a distance.
	VERTEX += NORMAL * 0.0025;
}

void fragment() {
	float level = floor((chart.y + 0.1) / 6.0);
	float height = chart.y - level * 6.0;
	bool wall = axis.y < 0.6;
	vec2 uv = wall ? vec2(axis.x > axis.z ? chart.z : chart.x, chart.y) : chart.xz;
	uv += vec2(3.13, 1.72) * level;
	vec3 pattern = texture(field, uv * 0.095).rgb;
	vec3 detail = texture(field, uv * 0.62 + pattern.rg * 0.073).rgb;
	float grit = texture(field, uv * 2.7).g;
	float patches = pattern.r * 0.58 + detail.b * 0.31 + grit * 0.11;
	float dark = smoothstep(0.45, 0.69, patches);
	float rust = smoothstep(0.48, 0.61, pattern.g * 0.66 + detail.r * 0.34);
	if (wall) {
		// Rust follows vertical runs from failed ceiling fittings. Two widths,
		// each wandering a little, so that no rhythm shows along the wall.
		float drift = (texture(field, vec2(uv.x * 0.21, uv.y * 0.11)).g - 0.5) * 0.35;
		float flow = texture(field, vec2(uv.x * 0.83 + drift, uv.y * 0.021)).r;
		flow = mix(flow, texture(field, vec2(uv.x * 2.9 + drift * 2.0, uv.y * 0.043 + 0.37)).b, 0.42);
		flow *= 0.62 + 0.66 * texture(field, vec2(uv.x * 0.13, 0.29)).r;
		float source = smoothstep(0.38, 0.73, pattern.b * 0.44 + flow * 0.56);
		float edge = 1.0 - smoothstep(0.0, 1.25, min(height, 5.4 - height));
		dark = max(dark * 0.68, source * (0.50 + 0.60 * edge) + edge * 0.24);
		rust = max(rust * 0.5, source);
	} else {
		// Small clean islands inside the wet edge keep the original grain.
		dark *= 0.72 + 0.28 * detail.r;
	}
	// Skin torn off in places, with a sharp lip, and cracks running from it.
	float torn = pattern.g * 0.62 + detail.g * 0.30 + grit * 0.08;
	float bare = smoothstep(0.590, 0.602, torn);
	float lip = smoothstep(0.578, 0.592, torn) * (1.0 - smoothstep(0.600, 0.616, torn));
	if (wall) {
		float line = texture(field, uv * 0.047 + detail.rg * 0.011).b;
		float crack = (1.0 - smoothstep(0.0006, 0.0006 + max(0.0016, fwidth(line)), abs(line - 0.5))) * smoothstep(0.50, 0.58, pattern.r);
		dark = max(max(dark, bare * (0.34 + grit * 0.26)), max(lip * 0.72, crack * 0.85));
	}
	ALBEDO = mix(vec3(0.008, 0.015, 0.017), vec3(0.085, 0.039, 0.019), rust);
	ALPHA = clamp(0.06 + dark * 0.76, 0.0, 0.82);
	if (OUTPUT_IS_SRGB) {
		// Blended after encoding there: the same veil lets as much light through.
		ALPHA = 1.0 - pow(1.0 - ALPHA, 1.0 / 2.2);
	}
}
