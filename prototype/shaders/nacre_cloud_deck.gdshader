shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D weather_field : filter_linear_mipmap, repeat_enable;
uniform vec4 underside : source_color = vec4(0.115, 0.17, 0.22, 1.0);
uniform vec4 rim : source_color = vec4(0.54, 0.59, 0.61, 1.0);
uniform float front = 0.0;
uniform float geometry_front = 0.0;
uniform vec2 drift = vec2(0.0);
varying vec2 local_xz;
varying float shelf;
varying float leading_edge;

void vertex() {
	local_xz = VERTEX.xz;
	vec2 offshore = vec2(-0.91, 0.415);
	float along_front = dot(local_xz,vec2(offshore.y,-offshore.x));
	float across_front = dot(local_xz,offshore);
	float meander = sin(along_front * 0.004) * 43.0 + sin(along_front * 0.011) * 11.0;
	float distance_to_edge = across_front - mix(690.0,-155.0,geometry_front) + meander;
	float strip = distance_to_edge / 147.0;
	shelf = exp(-strip * strip);
	float lip = (distance_to_edge + 111.0) / 61.0;
	leading_edge = exp(-lip * lip);
	VERTEX.y -= shelf * (12.0 + geometry_front * 25.0);
}

void fragment() {
	vec2 location = local_xz * vec2(0.00073, 0.00114) + drift;
	float base = texture(weather_field, location).r;
	float filaments = texture(weather_field, location * vec2(2.07, 3.13) + vec2(0.28, 0.31)).r;
	float density = 0.7 * base + 0.3 * filaments;
	float cover = smoothstep(0.46 - front * 0.14, 0.77 - front * 0.12, density);
	cover = max(cover, shelf * (0.36 + front * 0.52));
	float sunward = smoothstep(-720.0, 70.0, -local_xz.x + local_xz.y * 0.54);
	float backlight = (1.0 - cover) * (0.2 + 0.8 * sunward);
	float horizon_fade = 1.0 - smoothstep(530.0, 1350.0, length(local_xz));
	float illumination = 0.19 + backlight * 0.57 + 0.12 * filaments;
	illumination += leading_edge * 0.20 - shelf * front * 0.08;
	ALBEDO = mix(underside.rgb, rim.rgb, clamp(illumination,0.0,1.0));
	ALPHA = cover * horizon_fade * mix(0.47, 0.84, front);
}
