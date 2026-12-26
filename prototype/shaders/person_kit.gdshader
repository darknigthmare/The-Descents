shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Helmet, webbing, boots, bag: one surface. The vertex carries its colour, the
// UV its metal and roughness; only the headlamp is this smooth.

void fragment() {
	float rough = UV.y;
	ALBEDO = COLOR.rgb;
	METALLIC = UV.x;
	ROUGHNESS = max(rough, 0.1);
	SPECULAR = 0.4;
	EMISSION = COLOR.rgb * step(rough, 0.1) * 1.4;
}
