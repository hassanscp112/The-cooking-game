// A crust on food that has a shape and a paint of its own: a whole fish, a shrimp, a dumpling. It lies over that like a shell. See cooking/crusts.gd
shader_type spatial;
render_mode cull_back, diffuse_burley;
#include "res://cooking/browning.gdshaderinc"
#include "res://cooking/crust.gdshaderinc"

uniform float brown = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * (0.0005 + 0.0012 * breaded.a * (0.6 + 0.4 * breaded_as.x));
}

void fragment() {
	vec3 bump;
	float gleams;
	vec4 c = crust_look(at, brown, bump, gleams);
	if (c.a < 0.45) {
		discard;
	}
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(bump, 0.0)).xyz);
	ALBEDO = c.rgb;
	ROUGHNESS = mix(0.85, 0.38, gleams);
	SPECULAR = 0.5 * gleams;
}
