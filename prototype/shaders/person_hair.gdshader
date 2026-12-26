shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;
// Hair, brows and lashes: photographed strands, cut out by their alpha.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 dye : source_color = vec3(0.1);
uniform float light = 0.2;

void fragment() {
	vec4 seen = texture(picture, UV);
	float strand = dot(seen.rgb, vec3(0.2126, 0.7152, 0.0722)) / light;
	ALBEDO = dye * mix(1.0, strand, 0.9);
	ALPHA = smoothstep(0.08, 0.75, seen.a);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	ANISOTROPY = 0.6;
	RIM = 0.15;
	RIM_TINT = 1.0;
}
