shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// The Answerer (E02): someone's picture played back over nothing. It comes in
// bands, tears sideways when it speaks, and has neither inside nor face.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec3 dye : source_color = vec3(1.0);
uniform float light = 1.0;
// 0 the picture as it is, 1 only its light and dark, tinted (cloth: where the vertex is red).
uniform float tinted = 0.0;
uniform float painted = 0.0;
uniform float cut_out = 0.0;
uniform float blank = 0.0;
uniform float absent = 0.0;
uniform float here = 1.0;
uniform float voice = 0.0;
uniform float tall = 1.7;
varying vec3 at;

float chance(float n) {
	return fract(sin(n * 91.7) * 4375.5);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
	// Whole slices slip out of line, more of them while it calls.
	float slice = floor(at.y * 15.0) + floor(TIME * 9.0) * 7.0;
	float slip = step(1.0 - 0.05 - 0.22 * voice, chance(slice)) * (chance(slice + 3.0) - 0.5);
	VERTEX.x += slip * (0.06 + 0.16 * voice);
}

void fragment() {
	float up = at.y / tall;
	// The voice was recorded, never the face: from the collar up the features run together.
	vec4 seen = blank > 0.5 && up > 0.84 ? textureLod(picture, UV, 5.0) : texture(picture, UV);
	if (absent > 0.5) discard;
	if (cut_out > 0.5 && seen.a < 0.4) discard;
	// Bands missing: few at the shoulders, most at the feet, all of them when it leaves.
	float band = chance(floor(at.y * 46.0) + floor(TIME * 3.0 + chance(floor(at.y * 46.0)) * 5.0));
	float gap = mix(0.62, 0.05, smoothstep(0.0, 0.62, up)) + 0.18 * voice;
	if (band < gap * step(0.35, fract(at.y * 46.0)) || band > here) discard;
	float level = dot(seen.rgb, vec3(0.3, 0.6, 0.1)) / light;
	vec3 body = mix(painted > 0.5 ? seen.rgb : seen.rgb * dye, dye * min(level, 1.9), tinted * mix(1.0, COLOR.r, painted));
	// Old recordings lose their colour first.
	ALBEDO = mix(vec3(dot(body, vec3(0.3, 0.6, 0.1))), body, 0.45) * 0.8;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	float edge = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float sweep = smoothstep(0.96, 1.0, fract(at.y * 0.55 - TIME * 0.31));
	EMISSION = vec3(0.35, 0.75, 0.72) * (pow(edge, 3.0) * (0.10 + 0.35 * voice) + sweep * 0.22);
	if (!FRONT_FACING) {
		// Seen through its gaps: a shell, and the hum that fills it.
		ALBEDO = vec3(0.004);
		EMISSION = vec3(0.10, 0.34, 0.33) * (0.10 + 0.5 * voice) * (0.6 + 0.4 * sin(at.y * 160.0 + TIME * 20.0));
	}
}
