shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A kernmantle sheath: sixteen strands plaited over and under, two of them teal.
uniform float paid_out = 0.0;
varying vec3 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float around = atan(place.z, place.x) / TAU * 8.0;
	float along = (place.y + paid_out) * 62.0;
	vec2 plait = vec2(around + along, around - along);
	vec2 cell = floor(plait);
	vec2 at = fract(plait) - 0.5;
	// Which family passes over in this crossing.
	float over = mod(cell.x + cell.y, 2.0);
	float across = over > 0.5 ? at.x : at.y;
	float down = over > 0.5 ? at.y : at.x;
	float round_ = 1.0 - 4.0 * across * across;
	float marked = step(mod(over > 0.5 ? cell.x : cell.y, 8.0), 0.5);
	float fibre = 0.92 + 0.08 * sin((down * 3.0 + across * 14.0) * 6.0);
	// The far plait melts into its mean colour instead of shimmering.
	float near = 1.0 - smoothstep(0.35, 0.9, fwidth(along));
	vec3 yarn = mix(vec3(0.62, 0.27, 0.085), vec3(0.05, 0.24, 0.24), marked * near);
	ALBEDO = yarn * mix(0.8, (0.62 + 0.38 * round_) * fibre, near);
	AO = mix(1.0, 0.65 + 0.35 * round_, near);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
