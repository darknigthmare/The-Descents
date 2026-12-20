shader_type spatial;

// One surface across all cut slabs, in metres. Only the walking face gets inlays.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D contacts : repeat_disable, filter_linear_mipmap;
uniform vec4 brass : source_color = vec4(0.86, 0.64, 0.34, 1.0);
uniform vec4 jade : source_color = vec4(0.04, 0.33, 0.31, 1.0);
uniform vec4 limestone : source_color = vec4(0.73, 0.68, 0.58, 1.0);
uniform vec2 origin;
uniform vec2 extent;
varying vec2 uv_m;
varying float top;

void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 face = MODEL_NORMAL_MATRIX * NORMAL;
	top = step(0.5, face.y);
	uv_m = abs(face.x) > 0.5 ? pos.zy : (abs(face.z) > 0.5 ? pos.xy : pos.xz);
}

float stroke(float dist, float width, float footprint) {
	return (1.0 - smoothstep(width - footprint, width + footprint, abs(dist)))
		* min(1.0, width * 2.0 / footprint);
}

void fragment() {
	vec2 p = uv_m;
	vec3 rock = texture(stone, p / 1.8).rgb;
	NORMAL_MAP = texture(grain, p / 1.8).rgb;
	NORMAL_MAP_DEPTH = 0.12;
	ALBEDO = rock;
	ROUGHNESS = 0.47;
	if (top > 0.5) {
		float px = max(0.001, length(fwidth(p)) * 0.48);
		vec2 edge = abs(fract(p / 1.5) - 0.5);
		float seam = stroke(0.5 - max(edge.x, edge.y), 0.003, px / 1.5);
		float mottling = texture(stone, p * 0.13).r - rock.r;
		float grain_line = sin(p.x * 2.0 + p.y * 1.47 + 7.0 * mottling);
		float vein = pow(max(0.0, grain_line), 24.0) * 0.065;
		float cross = min(abs(p.y), abs(p.x + 24.0));
		float aisle = 1.0 - smoothstep(-11.9, -11.7, p.x);
		float border = stroke(cross - 1.73, 0.024, px) + stroke(cross - 1.92, 0.04, px);
		float runner = 1.0 - smoothstep(1.74, 1.91, cross);
		// Inlaid compass at the meeting of the two wide aisles.
		vec2 delta = p + vec2(24.0, 0.0);
		float radius = length(delta);
		float diamond = abs(delta.x) + abs(delta.y);
		float rose = min(diamond, max(abs(delta.x), abs(delta.y)) * 1.4142);
		float ring = stroke(radius - 1.56, 0.026, px) + stroke(rose - 1.15, 0.035, px);
		float metal = clamp((border + ring) * aisle, 0.0, 1.0);
		vec3 base = mix(rock, jade.rgb, runner * aisle * 0.75);
		float chevron = abs(fract((p.x + abs(p.y)) * 0.36) - 0.5);
		base = mix(base, limestone.rgb, aisle * (1.0 - smoothstep(0.0, 0.04, abs(cross - 1.83)))
			+ 0.23 * aisle * runner * stroke(chevron - 0.25, 0.012, px * 0.36));
		float occlusion = texture(contacts, (p - origin) / extent).r;
		ALBEDO = mix(base * (1.0 + mottling * 0.8) + vec3(vein), brass.rgb, metal)
			* (1.0 - seam * 0.46) * occlusion;
		ROUGHNESS = clamp(0.28 + 0.36 * mottling + seam * 0.45, 0.18, 0.65);
		METALLIC = 0.10 + metal * 0.58;
		SPECULAR = 0.62 * occlusion;
		EMISSION = brass.rgb * metal * 0.18;
	}
}
