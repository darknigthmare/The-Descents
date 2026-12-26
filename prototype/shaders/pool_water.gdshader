shader_type spatial;
render_mode specular_schlick_ggx;
// A still basin seen from above. The tiled volume under the surface is traced
// in the shader, so a slab a few centimetres thick reads as deep water in
// every renderer: ripples, refraction, absorption, caustics, Fresnel, and the
// room mirrored by PoolMirror when somebody stands close enough to see it.
uniform sampler2D swell : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tiles : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mirror : source_color, repeat_disable, filter_linear;
uniform float mirrored : hint_range(0.0, 1.0) = 0.0;
uniform vec2 basin = vec2(6.3, 5.8);
uniform float bed = 1.5;
uniform float level = 1.0;
uniform float pace : hint_range(0.0, 1.0) = 1.0;
varying vec3 local;
varying vec3 eye;

void vertex() {
	local = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float net(vec2 at) {
	float t = TIME * 0.010 * pace;
	float a = texture(swell, at / 3.1 + t * vec2(1.0, 0.7)).a;
	float b = texture(swell, at.yx / 3.7 - t * vec2(0.8, 1.1)).a;
	return pow(min(a, b), 3.0) * 4.5;
}

void fragment() {
	float t = TIME * 0.012 * pace;
	vec2 wave = texture(swell, local.xz / 2.3 + vec2(t, -t * 0.6)).xy + texture(swell, local.zx / 3.9 + vec2(-t * 0.7, t)).xy - 1.0;
	vec3 up = normalize(vec3(wave.x * 0.16, 1.0, wave.y * 0.16));
	vec3 look = normalize(local - eye);
	vec3 ray = refract(look, up, 0.752);
	// First wall or bed the bent ray meets inside the box.
	vec3 edge = vec3(basin.x * 0.5, 0.0, basin.y * 0.5);
	vec3 way = ray + vec3(0.00001);
	float to_x = (sign(way.x) * edge.x - local.x) / way.x;
	float to_z = (sign(way.z) * edge.z - local.z) / way.z;
	float to_bed = bed / max(-way.y, 0.02);
	float far = max(min(min(to_x, to_z), to_bed), 0.0);
	vec3 hit = local + ray * far;
	float deep = clamp(local.y - hit.y, 0.0, bed);
	bool on_bed = to_bed <= min(to_x, to_z);
	vec2 at = on_bed ? hit.xz : (to_x < to_z ? hit.zy : hit.xy);
	vec3 ground = textureLod(tiles, at / 1.2, 1.0 + far * 0.4).rgb * vec3(0.62, 0.86, 0.88);
	// Lanes on the bed, a dark frieze at the water line.
	if (on_bed) {
		ground *= mix(1.0, 0.42, smoothstep(0.10, 0.07, abs(abs(hit.x) - basin.x * 0.22)));
	} else {
		ground *= mix(0.35, 1.0, smoothstep(0.10, 0.14, deep));
	}
	float corner = min(min(edge.x - abs(hit.x), edge.z - abs(hit.z)) + (on_bed ? 0.0 : 1.0), bed - deep + (on_bed ? 1.0 : 0.0));
	ground *= mix(0.45, 1.0, smoothstep(0.0, 0.55, corner));
	float light = 0.80 + net(hit.xz * 0.8 + hit.y * 0.35) * mix(0.25, 0.55, deep / bed);
	// Two lamps in the long walls spread through the water.
	vec3 lamps = vec3(0.45, 0.95, 1.0) * 0.55 * (exp(-1.3 * length(hit - vec3(edge.x, -0.6, 0.0))) + exp(-1.3 * length(hit - vec3(-edge.x, -0.6, 0.0))));
	vec3 clear = exp(-vec3(0.62, 0.13, 0.10) * (far + deep * 0.6));
	vec3 body = ground * (light * 0.42 + lamps * 1.6) * clear + vec3(0.004, 0.050, 0.060) * (1.0 - clear.g);
	float facing = clamp(dot(-look, up), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	vec2 uv = vec2(local.x, -local.z) / basin + 0.5 + wave * 0.035;
	vec3 room = mix(vec3(0.030, 0.050, 0.060), texture(mirror, clamp(uv, 0.002, 0.998)).rgb, mirrored);
	// Meniscus: a bright line where the water climbs the coping.
	float rim = smoothstep(0.035, 0.0, min(edge.x - abs(local.x), edge.z - abs(local.z)));
	ALBEDO = vec3(0.0);
	EMISSION = mix(body * level, room, fresnel) + vec3(0.10, 0.16, 0.16) * rim;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(up, 0.0)).xyz);
	ROUGHNESS = 0.07;
	SPECULAR = 0.5;
}
