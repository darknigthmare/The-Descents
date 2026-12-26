// The Web renderer has neither screen-space scattering nor back lighting. There,
// light wraps past the terminator, red the furthest, by the share of skin.
varying float flesh;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
void light() {
	float facing = dot(NORMAL, LIGHT);
	vec3 reach = vec3(0.42, 0.15, 0.09) * flesh;
	vec3 wrapped = clamp((vec3(facing) + reach) / ((1.0 + reach) * (1.0 + reach)), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * ATTENUATION * LIGHT_COLOR / PI;
	vec3 halfway = normalize(LIGHT + VIEW);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float d = a / max(pow(max(dot(NORMAL, halfway), 0.0), 2.0) * (a * a - 1.0) + 1.0, 0.0001);
	SPECULAR_LIGHT += min(d * d / PI, 8.0) * 0.012 * max(facing, 0.0) * ATTENUATION * LIGHT_COLOR;
}
#endif
