// One cloud map for the sky volume and for the shadows it casts on the island.
// Metres, in world coordinates. No shader clock: callers pass the weather pose.
const float CLOUD_BASE = 330.0;
const float CLOUD_TOP = 1050.0;

float cloud_front_distance(vec2 xz, float approach) {
	vec2 offshore = vec2(-0.91, 0.415);
	float along = dot(xz, vec2(offshore.y, -offshore.x));
	float meander = sin(along * 0.0011) * 210.0 + sin(along * 0.0043) * 46.0;
	return dot(xz, offshore) - mix(2900.0, -1900.0, approach) + meander;
}

// Coverage from 0 to 1. A fair-weather sky has no approaching storm bank.
float cloud_cover(sampler2D field, vec2 xz, vec2 drift, float approach, bool fair) {
	vec2 uv = xz * vec2(0.00017, 0.00023) + drift;
	// Smooth mips: this map is extruded through the slab, so its grain would show
	// as vertical streaks. The 3D noise carries the small shapes.
	float broad = textureLod(field, uv, 3.0).r;
	float billow = textureLod(field, uv * vec2(2.3, 2.7) + vec2(0.28, 0.31), 4.0).g;
	float amount = 0.68 * broad + 0.32 * billow;
	if (fair) {
		return smoothstep(0.50, 0.68, amount);
	}
	float scattered = smoothstep(0.42, 0.66, amount);
	float bank = smoothstep(-350.0, 700.0, cloud_front_distance(xz, approach));
	return max(scattered * 0.86, bank * smoothstep(0.20, 0.52, amount));
}
