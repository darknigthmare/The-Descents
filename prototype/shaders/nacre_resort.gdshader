shader_type spatial;
render_mode cull_back;
#include "res://shaders/nacre_cloud_shadow.gdshaderinc"

uniform float sea_level_y;
uniform vec3 chart_origin = vec3(0.0);
uniform float tide_offset = 0.0;
// 0: windows, 1: plain masonry, 2: roof tiles.
uniform int cladding = 0;
varying vec3 local_m;
varying vec3 face;
varying flat vec3 span;
varying flat vec3 along;
varying flat vec3 outward;
varying flat vec3 upright;
varying float flood_height;
varying vec3 place;

void vertex() {
	span = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_m = (VERTEX + 0.5) * span;
	face = NORMAL;
	bool gable = abs(face.x) > 0.7;
	along = MODEL_MATRIX[gable ? 2 : 0].xyz / (gable ? span.z : span.x);
	outward = MODEL_MATRIX[gable ? 0 : 2].xyz / (gable ? span.x : span.z) * sign(gable ? face.x : face.z);
	upright = MODEL_MATRIX[1].xyz / span.y;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - chart_origin;
	flood_height = place.y - sea_level_y - tide_offset;
}

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(14.1, 57.7))) * 4521.0);
}

// Distance inside a centred opening, in metres.
float inside(vec2 at, vec2 half_size) {
	vec2 gap = half_size - abs(at);
	return min(gap.x, gap.y);
}

void fragment() {
	bool gable = abs(face.x) > 0.7;
	float level_face = step(0.6, abs(face.y));
	float u = gable ? local_m.z : local_m.x;
	vec2 texel = vec2(fwidth(u), fwidth(local_m.y));
	float pixel = max(texel.x, texel.y);
	vec3 stains = texture(weather_field, vec2(place.x + place.z, place.y * 0.16) * 0.021).rgb;
	vec3 grit = texture(weather_field, (level_face > 0.5 ? place.xz : vec2(u, local_m.y)) * 0.31).rgb;
	float tide = 1.0 - smoothstep(0.7, 3.5, flood_height);
	// Lime wash: broad weathering, a fine grain and dirt drawn down by the rain.
	vec3 wall = COLOR.rgb * (0.80 + 0.26 * stains.g + 0.16 * (grit.b - 0.5));
	wall = mix(wall, wall * vec3(0.60, 0.57, 0.50), 0.55 * smoothstep(0.50, 0.85, stains.r));
	float glass = 0.0;
	float shade = 1.0;
	float gloss = 0.78;
	vec3 glazing = vec3(0.0);
	if (cladding == 1) {
		// Dressed stone on the large pieces only: joinery and railings stay plain.
		float large = step(2.4, min(span.y, max(span.x, span.z))) * (1.0 - level_face);
		float course = local_m.y / 0.46;
		float block = u / 0.98 + 0.5 * mod(floor(course), 2.0);
		vec2 joint = vec2(0.5 - abs(fract(block) - 0.5), 0.5 - abs(fract(course) - 0.5)) * vec2(0.98, 0.46);
		float mortar = 1.0 - smoothstep(0.012, 0.035 + pixel, min(joint.x, joint.y));
		float fade = 1.0 - smoothstep(0.06, 0.30, pixel);
		wall *= 1.0 - large * fade * (0.15 * mortar + 0.13 * (hash(vec2(floor(block), floor(course))) - 0.5));
	} else if (cladding == 2) {
		// Rows follow the slope; the two end walls stay plain.
		bool pediment = abs(face.z) > 0.7;
		float fall = local_m.y * length(vec2(1.0, span.x * 0.5 / span.y));
		float row = fall / 0.42;
		float roll = abs(sin((local_m.z / 0.30) * 3.14159));
		float fade = 1.0 - smoothstep(0.05, 0.22, pixel);
		wall *= mix(0.86, (0.55 + 0.45 * roll) * (0.72 + 0.36 * fract(row)) * (0.86 + 0.28 * hash(vec2(floor(row), floor(local_m.z / 0.30)))), pediment ? 0.0 : fade);
		gloss = 0.62;
	} else {
		// A whole number of bays, and storeys counted from the cornice down.
		float wide = gable ? span.z : span.x;
		float bays = max(1.0, round(wide / 3.05));
		vec2 cell = vec2(wide / bays, 3.10);
		float drop = span.y - local_m.y;
		vec2 id = vec2(floor(u / cell.x), floor(drop / cell.y));
		vec2 at = vec2((fract(u / cell.x) - 0.5) * cell.x, (0.5 - fract(drop / cell.y)) * cell.y);
		float walls = (1.0 - level_face) * step(id.y + 1.0, span.y / cell.y + 0.02);
		vec2 opening = vec2(cell.x * 0.34, 0.98);
		float seed = hash(id + floor(vec2(dot(outward.xz, vec2(7.0, 13.0)), span.x)));
		float lod = smoothstep(0.10, 0.34, max(texel.x / cell.x, texel.y / cell.y));
		float soft = max(pixel, 0.004);
		float hole = smoothstep(-soft, soft, inside(at, opening)) * walls;
		// The window stands back in the wall: its reveals open up as the view turns.
		vec3 view = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
		vec2 slide = vec2(dot(view, along), dot(view, upright)) / max(-dot(view, outward), 0.12) * 0.30;
		vec2 back = at + slide;
		float pane = smoothstep(-soft, soft, inside(back, opening - 0.07));
		float bars = smoothstep(0.035 - soft, 0.035 + soft, min(abs(back.x), abs(back.y - 0.38)));
		glass = hole * pane * bars;
		vec3 frame = mix(vec3(0.72, 0.70, 0.62), vec3(0.10, 0.23, 0.21), step(0.5, hash(vec2(span.x, span.z)))) * 0.8;
		float leaf = pane * (1.0 - bars);
		// Curtains, blinds and dark rooms behind the panes.
		float drawn = step(0.45, seed) * step(opening.y * (1.6 * (1.0 - seed) - 0.6), back.y);
		glazing = mix(vec3(0.020, 0.050, 0.062), vec3(0.11, 0.19, 0.20), seed * 0.7);
		glazing = mix(glazing, vec3(0.38, 0.34, 0.27), drawn * 0.55);
		vec3 reveal = wall * (0.50 + 0.20 * step(0.0, back.y));
		vec3 near = mix(wall, mix(reveal, frame, leaf), hole);
		// Projecting sill, lintel and the string course at each floor.
		float sill = step(abs(at.x), opening.x + 0.16) * smoothstep(0.09 + soft, 0.09 - soft, abs(at.y + opening.y + 0.10)) * walls;
		float below = step(abs(at.x), opening.x + 0.16) * smoothstep(0.34, 0.0, -(at.y + opening.y + 0.19)) * step(at.y, -opening.y - 0.19) * walls;
		float band = smoothstep(0.10 + soft, 0.10 - soft, abs(at.y - cell.y * 0.5 + 0.10)) * walls;
		near *= 1.0 + 0.20 * sill + 0.12 * band - 0.26 * below;
		float under = smoothstep(0.42, 0.20, cell.y * 0.5 - at.y) * (1.0 - band) * walls;
		near *= 1.0 - 0.20 * under;
		// Average the grid before it becomes smaller than a pixel.
		glass = mix(glass, 0.42 * walls, lod);
		glazing = mix(glazing, vec3(0.075, 0.135, 0.145), lod);
		wall = mix(near, wall * 0.94, lod);
		shade = mix(1.0, 0.72 + 0.28 * smoothstep(-0.02, 0.45, inside(back, opening)), hole * (1.0 - lod));
	}
	ALBEDO = mix(wall * (1.0 - 0.34 * tide), glazing, glass) * shade;
	ALBEDO *= (1.0 - 0.20 * wetness * (1.0 - glass)) * cloud_light(place + chart_origin);
	ROUGHNESS = mix(gloss - max(0.17 * tide, 0.34 * wetness), 0.16, glass);
	METALLIC = 0.12 * glass;
	SPECULAR = mix(0.35, 0.6, glass);
}
