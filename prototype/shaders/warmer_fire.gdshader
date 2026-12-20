shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float clock = 0.0;
uniform bool soot = false;

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	if (soot) {
		float grit = texture(field, UV * 1.5).r;
		float run = texture(field, UV * vec2(3.5, 0.12)).b;
		float d = length(vec2(p.x, (p.y - 0.54) * 1.75));
		ALBEDO = vec3(0.027, 0.017, 0.013);
		ALPHA = (1.0 - smoothstep(0.22, 0.85, d + 0.52 * (grit - 0.5))) * (0.46 + run * 0.50);
	} else {
		// The mission clock stops on pause and with reduced motion.
		vec2 uv = UV * vec2(0.64, 0.28) + vec2(0.0, clock * 0.23);
		vec3 gust = texture(field, uv).rgb;
		float wisp = texture(field, 2.6 * uv + 0.19 * gust.bg).r;
		float x = p.x + (gust.g - 0.5) * p.y * 0.9;
		float edge = 0.85 - abs(x) * 1.19 - p.y * 1.07;
		float heat = edge + (wisp * 0.70 + gust.r * 0.30 - 0.5) * (0.48 + p.y);
		vec3 glow = mix(vec3(0.94, 0.065, 0.007), vec3(1.0, 0.63, 0.07), smoothstep(0.02, 0.43, heat));
		ALBEDO = mix(glow, vec3(1.0, 0.97, 0.7), smoothstep(0.44, 0.75, heat));
		ALPHA = smoothstep(-0.15, 0.21, heat) * (1.0 - smoothstep(0.76, 1.0, p.y));
	}
}
