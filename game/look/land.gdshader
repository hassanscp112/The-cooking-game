// Everything of the place that never moves, in one paint: like scan.gdshader, but each corner says itself which three photo tiles it wears
// (UV2.x: first + 16 * second + 256 * third, the pile of tiles is assets/place/tiles.png, in the order of tools/art/place/join.py) and
// whether feet and wheels have worn it pale (UV2.y). So bark, stone, moss and mud can lie in one piece of land, which is one thing to draw.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

#include "evening.gdshaderinc"
uniform sampler2DArray tiles : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec3 worn : source_color = vec3(1.0);
uniform float ragged = 1.6;              // how far the dots of a tile bite into its neighbour
varying vec3 at;
varying flat vec4 wears;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = floor(UV2.x + 0.5);
	wears = vec4(mod(w, 16.0) + floor(INSTANCE_CUSTOM.x + 0.5), mod(floor(w / 16.0), 16.0), floor(w / 256.0), step(0.5, UV2.y));      // a pale tree among many: the tile after bark
}

void fragment() {
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));      // every face is flat, and corners can be shared
	NORMAL = dot(flat_n, NORMAL) < 0.0 ? -flat_n : flat_n;
	vec3 face = mat3(INV_VIEW_MATRIX) * NORMAL;
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	vec3 a = texture(tiles, vec3(UV, wears.x)).rgb;
	vec3 b = texture(tiles, vec3(UV, wears.y)).rgb;
	vec3 c = texture(tiles, vec3(UV, wears.z)).rgb;
	float bite = sqrt(dot(a, GREY)) - 0.38;
	vec3 col = mix(a, b, step(0.5, COLOR.g - bite * ragged * step(0.01, COLOR.g)));
	col = mix(col, c, step(0.5, COLOR.b - bite * ragged * step(0.01, COLOR.b))) * mix(vec3(1.0), worn, wears.w);
	ALBEDO = col * COLOR.r;
	vec3 left = past_people(at);
	EMISSION = col * (COLOR.r * left.x * from_sky(face) + mix(0.35, 1.0, COLOR.r) * left.y * from_sun(at, face) + mix(0.45, 1.0, COLOR.r) * (1.0 - 0.35 * COLOR.b) * left.z * from_fire(at, face, COLOR.a, 0.0));     // moss drinks the red
	FOG = air_to(at, CAMERA_POSITION_WORLD);
}
