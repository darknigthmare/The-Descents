shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light shafts for both renderers: each pixel walks towards the sun and counts
// how much open sky it crosses. Whatever stands in the way cuts the beam.
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.0;
uniform int steps = 24;
// Height in the depth buffer: in front of everything, or only over open sky.
uniform float layer_depth = 0.9999;

void vertex() {
	POSITION = vec4(VERTEX.xy, layer_depth, 1.0);
}

void fragment() {
	vec3 sun = (VIEW_MATRIX * vec4(sun_direction, 0.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(sun, 0.0);
	vec4 here = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 ray = here.xyz / here.w;
	float near = max(dot(normalize(ray), sun), 0.0);
	float phase = pow(near, 5.0);
	if (clip.w <= 0.02 || phase < 0.01) {
		discard;
	}
	vec2 way = clip.xy / clip.w * 0.5 + 0.5 - SCREEN_UV;
	// The sea is drawn later than this depth: below the horizon there is no sky.
	mat3 to_world = mat3(INV_VIEW_MATRIX);
	float rise = (to_world * (ray / -ray.z)).y;
	float sun_rise = (to_world * (sun / -sun.z)).y;
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float open = 0.0;
	float total = 0.0;
	for (int i = 0; i < steps; i++) {
		float s = (float(i) + grain) / float(steps);
		vec2 at = SCREEN_UV + way * s;
		float weight = 0.35 + 0.65 * s;
		total += weight;
		if (at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0 && mix(rise, sun_rise, s) > 0.0) {
			open += weight * step(texture(scene_depth, at).r, 0.0000001);
		}
	}
	ALBEDO = tint * strength * phase * open / total;
}
