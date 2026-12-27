// The traveler's clothes: a painted picture with big dots. Vertex colour: how dark (r, the inside of cloth and the void of the hood),
// which of the two cloths it is (g: 0 neither, 0.5 hood and cloak, 1 tunic; under 0.25: neither, and it lies under other cloth, see UNDER), how much of the face's light falls on it (b),
// and how much it glows by itself (1 - a: a lantern's windows, and the cloth its light falls on).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

uniform sampler2D paint : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 cloak : source_color = vec3(1.0);
uniform vec3 tunic : source_color = vec3(1.0);
uniform vec3 lamp = vec3(1.9, 1.05, 0.38);
instance uniform vec3 face_light = vec3(0.0);

const float UNDER = 0.4;                      // metres: a cook's tunic counts as so much (times g) further away than it is, so it never comes through the cape and the cloak
const float POND = -0.5;                      // how high its water stands: pond.level in camp.json

// The pond's mirror looks from under the water (world/mirror.gd). Legs that wade would stand before its eye, so there they end at the surface
void vertex() {
	if (CAMERA_POSITION_WORLD.y < POND) {
		vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
		w.y = max(w.y, POND);
		VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
	}
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * at;
	if (COLOR.g > 0.0 && COLOR.g < 0.25) {
		vec4 back = PROJECTION_MATRIX * vec4(at.xy, at.z - UNDER * COLOR.g, 1.0);
		POSITION.z = back.z / back.w * POSITION.w;
	}
}

void fragment() {
	vec3 c = texture(paint, UV).rgb;
	c *= COLOR.g < 0.25 ? vec3(1.0) : (COLOR.g < 0.75 ? cloak : tunic);
	c *= FRONT_FACING ? 1.0 : 0.34;          // cloth is one layer thick: this is its inside
	ALBEDO = c * COLOR.r;
	EMISSION = c * COLOR.b * face_light + c * (1.0 - COLOR.a) * lamp;
}
